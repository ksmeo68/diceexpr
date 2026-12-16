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
      print_distribution(args[i])
    }
    return
  }
  for i in 1..<args.length() {
    print_roll(args[i])
  }
}

///|
fn print_usage() -> Unit {
  println("用法：")
  println("  moon run cmd/main -- 2d6+3")
  println("  moon run cmd/main -- 2d6 4d6kh3")
  println("  moon run cmd/main -- dist 2d6")
  println("支持 2d6、2d6+3、2d6-1、4d6kh3、4d6kl1。")
}

///|
fn print_roll(expr : String) -> Unit {
  match @lib.explain(expr) {
    Some(text) => println(text)
    None => println("看不懂这个表达式：" + expr)
  }
}

///|
fn print_distribution(expr : String) -> Unit {
  match @lib.distribution(expr) {
    None => println("看不懂这个表达式：" + expr)
    Some(rows) => {
      let mut total = 0
      for row in rows {
        let (_sum, ways) = row
        total = total + ways
      }
      println(
        expr +
        " 的概率分布，一共 " +
        total.to_string() +
        " 种掷法：",
      )
      for row in rows {
        let (sum, ways) = row
        println(
          "  总和 " + sum.to_string() + "：" + ways.to_string() + " 种",
        )
      }
    }
  }
}
