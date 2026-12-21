///|
/// 命令行入口。在终端里输入骰子表达式，程序掷骰并打印过程。
/// 例如：moon run cmd/main -- 2d6+3
/// 一次可以写多个表达式。
/// 在最前面写 dist，就改为打印概率分布，例如：moon run cmd/main -- dist 2d6
fn main {
  let args = @env.args()
  // args[0] 是程序自己的名字，真正输入的内容从第 2 个开始
  if args.length() < 2 ||
    args[1] == "--help" ||
    args[1] == "-h" ||
    args[1] == "help" {
    print_usage()
    return
  }
  if args[1] == "dist" {
    if args.length() < 3 {
      println("用法：dist 后面要写骰子表达式，例如 dist 2d6")
      return
    }
    for i in 2..<args.length() {
      print_distribution(normalize(args[i]))
    }
    return
  }
  if args[1] == "stats" {
    if args.length() < 3 {
      println(
        "用法：stats 后面要写骰子表达式，例如 stats 2d6，或者 stats 2d6:>=7",
      )
      return
    }
    for i in 2..<args.length() {
      print_stats(normalize(args[i]))
    }
    return
  }
  for i in 1..<args.length() {
    print_roll(normalize(args[i]))
  }
}

///|
/// 打印一个表达式的统计。带冒号时，还打印结果满足冒号后面条件的概率。
fn print_stats(input : String) -> Unit {
  match @lib.format_stats(input) {
    Some(text) => println(text)
    None => {
      // 看不懂时，按冒号前面的表达式判断原因
      let expr = match input.split_once(":") {
        Some((left, _)) => left.to_owned()
        None => input
      }
      if @lib.is_reroll_explode(expr) {
        println("重掷和爆骰暂时不支持统计：" + input)
      } else {
        println(
          "看不懂这个统计表达式，或者算不出它的概率分布：" +
          input,
        )
      }
    }
  }
}

///|
fn print_usage() -> Unit {
  println("用法：")
  println("  moon run cmd/main -- 2d6+3")
  println("  moon run cmd/main -- 2d6 4d6kh3")
  println("  moon run cmd/main -- dist 2d6")
  println("  moon run cmd/main -- stats 2d6")
  println("  moon run cmd/main -- \"stats 2d6:>=7\"")
  println("  moon run cmd/main -- \"(4d6kh3 + 2) * 2 - 1d4\"")
  println("支持 2d6、2d6+3、2d6-1、4d6kh3、4d6kl1。")
  println(
    "成功计数：6d6>=4 数出点数大于等于 4 的骰子有几个，也支持 >、<、<=、= 和 ==。",
  )
  println(
    "成功计数可以和 kh、kl 一起用（只数留下的骰子），也可以放进混合运算，例如 \"(6d6>=4) * 2\"，或者用 dist 6d6>=4 看分布。",
  )
  println(
    "重掷：4d6r1 把掷出 1 的骰子重新掷一次，新点数就算还是 1 也照用。ro 和 r 一样，例如 4d6ro1。",
  )
  println(
    "rr 表示一直重掷，直到不再满足条件，例如 4d6rr1。重掷条件也可以写比较符号，例如 4d6r<3、4d6rr<=2、4d6r>5。",
  )
  println(
    "爆骰：3d6! 掷出最大点数时再掷一次，把新点数加上去，新点数又是最大点数时继续爆。",
  )
  println(
    "爆骰也可以写条件，例如 3d6!>=5、3d6!1（掷出 1 时爆骰）。每个骰子最多重掷 100 次、最多爆骰 100 次。",
  )
  println(
    "重掷和爆骰可以和 kh、kl、成功计数一起用，顺序是先重掷，再爆骰，再保留，最后数成功，例如 4d6r1kh3、3d6!kh2、4d6r1>=4。",
  )
  println(
    "重掷和爆骰也可以放进混合运算，例如 \"(4d6r1 + 2) * 2\"，但暂时不能用 dist 看它们的概率分布。带 ! 的表达式请用引号括起来。",
  )
  println(
    "优势和劣势：d20adv 掷两次 d20 取较高的一次，d20dis 掷两次 d20 取较低的一次。骰子个数可以不写，也可以带修正值，例如 1d20adv、2d6dis、d20adv+5。",
  )
  println(
    "优势和劣势也可以放进混合运算，例如 \"(d20adv + 2) * 2\"，还可以用 dist d20adv 看概率分布。",
  )
  println(
    "统计：stats 2d6 显示平均值、最小值、最大值和最常见的结果。在表达式后面用冒号写条件，可以看胜率，例如 \"stats 2d6:>=7\"、\"stats d20adv:>=15\"。",
  )
  println(
    "也支持括号和加减乘除混合运算，表达式里有空格时请用引号括起来。",
  )
}

///|
fn print_roll(expr : String) -> Unit {
  match @lib.explain_advantage(expr) {
    Some(text) => println(text)
    None => print_roll_reroll(expr)
  }
}

///|
fn print_roll_reroll(expr : String) -> Unit {
  match @lib.explain_reroll_explode(expr) {
    Some(text) => println(text)
    None => print_roll_success(expr)
  }
}

///|
fn print_roll_success(expr : String) -> Unit {
  match @lib.explain_success(expr) {
    Some(text) => println(text)
    None => print_roll_plain(expr)
  }
}

///|
fn print_roll_plain(expr : String) -> Unit {
  match @lib.explain(expr) {
    Some(text) => println(text)
    None =>
      // 旧写法读不懂时，再按括号和加减乘除的混合运算来算
      match @lib.eval_expr(expr) {
        Some(value) => println(expr + " = " + value.to_string())
        None => println("看不懂这个表达式：" + expr)
      }
  }
}

///|
fn print_distribution(expr : String) -> Unit {
  match @lib.format_success_distribution(expr) {
    Some(text) => println(text)
    None =>
      match @lib.format_distribution(expr) {
        Some(text) => println(text)
        None =>
          match @lib.format_advantage_distribution(expr) {
            Some(text) => println(text)
            None => print_distribution_rest(expr)
          }
      }
  }
}

///|
fn print_distribution_rest(expr : String) -> Unit {
  if @lib.is_advantage(expr) {
    println("骰子太多，算不出优势或劣势的概率分布：" + expr)
  } else if @lib.is_reroll_explode(expr) {
    println("重掷和爆骰暂时不支持概率分布：" + expr)
  } else if @lib.parse_success(expr) is Some(_) {
    println("这个表达式的掷法太多，算不出概率分布：" + expr)
  } else {
    println("看不懂这个表达式：" + expr)
  }
}

///|
/// 去掉表达式前后的空格，并把大写的 D 换成小写的 d。
/// 这样 " 2D6 " 也能按 "2d6" 来处理。
/// 大写的 ADV 和 DIS 也会换成小写，比如 "D20 ADV" 会变成 "d20 adv"。
fn normalize(expr : String) -> String {
  expr
  .trim()
  .to_owned()
  .replace_all(old="D", new="d")
  .replace_all(old="R", new="r")
  .replace_all(old="O", new="o")
  .replace_all(old="A", new="a")
  .replace_all(old="V", new="v")
  .replace_all(old="I", new="i")
  .replace_all(old="S", new="s")
}
