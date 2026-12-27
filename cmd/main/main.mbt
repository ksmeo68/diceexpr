///|
/// 命令行入口。在终端里输入骰子表达式，程序掷骰并打印过程。
/// 例如：moon run cmd/main -- 2d6+3
/// 一次可以写多个表达式。
/// 在最前面写 dist，就改为打印概率分布，例如：moon run cmd/main -- dist 2d6
async fn main {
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
  let first = args[1].trim().to_owned().to_lower()
  if first == "interactive" || first == "i" {
    run_interactive()
    return
  }
  if first == "sim" {
    run_sim(args[2:].to_owned())
    return
  }
  for i in 1..<args.length() {
    print_roll(normalize(args[i]))
  }
}

///|
/// 批量模拟。parts 是 sim 后面的内容，第一个是模拟次数，后面是表达式。
/// 表达式被空格拆开时，再拼回一个表达式，例如 sim 1000 (4d6kh3 + 2) * 2。
fn run_sim(parts : Array[String]) -> Unit {
  if parts.length() < 2 {
    println(
      "用法：sim 后面要写模拟次数和骰子表达式，例如 sim 1000 2d6，或者 sim 1000 2d6:>=7",
    )
    return
  }
  let times = match @lib.parse_sim_times(parts[0]) {
    Some(n) => n
    None => {
      println("模拟次数要写成数字，例如 sim 1000 2d6：" + parts[0])
      return
    }
  }
  let expr = parts[1:].join(" ")
  match @lib.simulate(times, expr) {
    Ok(text) => println(text)
    Err(BadTimes) =>
      println("模拟次数至少是 1，例如 sim 1000 2d6：" + parts[0])
    Err(TooManyTimes) =>
      println(
        "模拟次数最多是 " +
        @lib.sim_max_times.to_string() +
        "，例如 sim 1000 2d6：" +
        parts[0],
      )
    Err(BadExpr) => println("看不懂这个表达式：" + expr)
    Err(Overflow) =>
      println("计算结果超出了能表示的范围，算不出：" + expr)
    Err(BadCondition) =>
      println(
        "看不懂冒号后面的条件，条件要写成 >=、>、<=、<、= 或 == 加一个数字，例如 sim 1000 2d6:>=7：" +
        expr,
      )
  }
}

///|
/// 处理交互模式里的一行。返回 false 表示要退出。
fn handle_interactive_line(line : String) -> Bool {
  if @lib.is_quit_command(line) {
    return false
  }
  let parts = @lib.split_interactive_line(line)
  if parts.length() == 0 {
    return true
  }
  let first = parts[0].to_lower()
  if first == "--help" || first == "-h" || first == "help" {
    print_usage()
  } else if first == "dist" {
    if parts.length() < 2 {
      println("用法：dist 后面要写骰子表达式，例如 dist 2d6")
    }
    for i in 1..<parts.length() {
      print_distribution(normalize(parts[i]))
    }
  } else if first == "stats" {
    if parts.length() < 2 {
      println(
        "用法：stats 后面要写骰子表达式，例如 stats 2d6，或者 stats 2d6:>=7",
      )
    }
    for i in 1..<parts.length() {
      print_stats(normalize(parts[i]))
    }
  } else if first == "sim" {
    run_sim(parts[1:].to_owned())
  } else if first == "interactive" || first == "i" {
    println("已经在交互模式里了")
  } else {
    // 其余情况把整行当作一个表达式，这样 (4d6kh3 + 2) * 2 这种带空格的写法也能用
    print_roll(normalize(line))
  }
  true
}

///|
/// 把一行的字节转成文字，并去掉 Windows 换行留下的 \r。
fn decode_line(bytes : Array[Byte]) -> String {
  let mut end = bytes.length()
  if end > 0 && bytes[end - 1] == b'\r' {
    end = end - 1
  }
  @utf8.decode_lossy(Bytes::from_array(bytes[:end]))
}

///|
/// 交互模式：一行一行读入内容，每行按普通命令行的方式计算。
/// 输入 quit、exit 或 q 退出，输入结束时也会退出。
async fn run_interactive() -> Unit {
  println(
    "进入交互模式。每行写一个骰子表达式，也可以写 dist、stats 或 sim 开头的命令。输入 quit 退出。",
  )
  let mut pending : Array[Byte] = []
  let mut done = false
  while !done {
    stdout.write(b"> ") catch {
      _ => ()
    }
    let mut line : String? = None
    let mut ended = false
    // 一直读到换行为止
    while line is None && !ended {
      let chunk = stdin.read() catch { _ => None }
      match chunk {
        None => {
          ended = true
          if pending.length() > 0 {
            line = Some(decode_line(pending))
            pending = []
          }
        }
        Some(bytes) =>
          for b in bytes {
            if line is None {
              if b == b'\n' {
                line = Some(decode_line(pending))
                pending = []
              } else {
                pending.push(b)
              }
            } else {
              // 一次读到多行时，剩下的留给下一次
              pending.push(b)
            }
          }
      }
    }
    match line {
      None => done = true
      Some(text) => if !handle_interactive_line(text) { done = true }
    }
    // 一次读到的内容里已经有完整的行时，先处理这些行
    while !done && line_break_index(pending) >= 0 {
      let at = line_break_index(pending)
      let text = decode_line(pending[:at].to_owned())
      pending = pending[at + 1:].to_owned()
      stdout.write(b"> ") catch {
        _ => ()
      }
      if !handle_interactive_line(text) {
        done = true
      }
    }
  }
  println("已退出交互模式")
}

///|
/// 找出字节里第一个换行的位置，没有时返回 -1。
fn line_break_index(bytes : Array[Byte]) -> Int32 {
  for i in 0..<bytes.length() {
    if bytes[i] == b'\n' {
      return i
    }
  }
  -1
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
      if @lib.distribution_reroll_explode(expr) is TooBig {
        println("这个表达式太大，算不出统计：" + input)
      } else if @lib.distribution_mixed(expr) is MixTooBig {
        println("这个表达式太大，算不出统计：" + input)
      } else if @lib.distribution_mixed(expr) is MixOverflow {
        println(
          "计算结果超出了能表示的范围，算不出：" + input,
        )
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
    "重掷和爆骰也可以放进混合运算，例如 \"(4d6r1 + 2) * 2\"，带 ! 的表达式请用引号括起来。",
  )
  println(
    "重掷和爆骰可以用 dist 看概率分布，也可以用 stats 看统计，例如 dist 4d6r1、\"dist 3d6!\"、\"stats 4d6r1:>=12\"。放进混合运算的重掷和爆骰也可以用 dist 和 stats。",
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
  println(
    "批量模拟：sim 1000 2d6 把 2d6 掷 1000 次，显示模拟的平均值、最小值、最大值和最常见的结果。次数最多 100000。",
  )
  println(
    "批量模拟也可以在表达式后面用冒号写条件，看模拟结果满足条件的比例，例如 \"sim 1000 4d6r1:>=12\"。重掷和爆骰也能模拟。",
  )
  println(
    "交互模式：moon run cmd/main -- interactive 进入后，每行写一个表达式或 dist、stats、sim 命令，输入 quit 退出。",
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
      match @lib.eval_expr_checked(expr) {
        (Some(value), _) => println(expr + " = " + value.to_string())
        (None, true) =>
          println(
            "计算结果超出了能表示的范围，算不出：" + expr,
          )
        (None, false) => println("看不懂这个表达式：" + expr)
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
            None =>
              match @lib.format_reroll_explode_distribution(expr) {
                Some(text) => println(text)
                None =>
                  match @lib.format_mixed_distribution(expr) {
                    Some(text) => println(text)
                    None => print_distribution_rest(expr)
                  }
              }
          }
      }
  }
}

///|
fn print_distribution_rest(expr : String) -> Unit {
  if @lib.is_advantage(expr) {
    println("骰子太多，算不出优势或劣势的概率分布：" + expr)
  } else if @lib.reroll_explode_dist_output_too_big(expr) {
    println("这个表达式太大，算不出概率分布：" + expr)
  } else if @lib.parse_success(expr) is Some(_) {
    println("这个表达式的掷法太多，算不出概率分布：" + expr)
  } else {
    match @lib.distribution_mixed(expr) {
      MixTooBig =>
        println("这个表达式太大，算不出概率分布：" + expr)
      MixOverflow =>
        println("计算结果超出了能表示的范围，算不出：" + expr)
      _ => println("看不懂这个表达式：" + expr)
    }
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
