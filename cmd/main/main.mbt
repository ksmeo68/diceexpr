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
  for i in 1..<args.length() {
    print_roll(normalize(args[i]))
  }
}

///|
fn print_usage() -> Unit {
  println("用法：")
  println("  moon run cmd/main -- 2d6+3")
  println("  moon run cmd/main -- 2d6 4d6kh3")
  println("  moon run cmd/main -- dist 2d6")
  println("  moon run cmd/main -- \"(4d6kh3 + 2) * 2 - 1d4\"")
  println("支持 2d6、2d6+3、2d6-1、4d6kh3、4d6kl1。")
  println(
    "成功计数：6d6>=4 数出点数大于等于 4 的骰子有几个，也支持 >、<、<=、= 和 ==。",
  )
  println(
    "成功计数可以和 kh、kl 一起用（只数留下的骰子），也可以放进混合运算，例如 \"(6d6>=4) * 2\"，或者用 dist 6d6>=4 看分布。",
  )
  println(
    "也支持括号和加减乘除混合运算，表达式里有空格时请用引号括起来。",
  )
}

///|
fn print_roll(expr : String) -> Unit {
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
          if @lib.parse_success(expr) is Some(_) {
            println(
              "这个表达式的掷法太多，算不出概率分布：" + expr,
            )
          } else {
            println("看不懂这个表达式：" + expr)
          }
      }
  }
}

///|
/// 去掉表达式前后的空格，并把大写的 D 换成小写的 d。
/// 这样 " 2D6 " 也能按 "2d6" 来处理。
fn normalize(expr : String) -> String {
  expr.trim().to_owned().replace_all(old="D", new="d")
}
