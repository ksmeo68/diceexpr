///|
/// 命令行入口。在终端里输入一个骰子表达式，程序掷骰并打印过程。
/// 例如：moon run cmd/main -- 2d6+3
fn main {
  let args = @env.args()
  // args[0] 是程序自己的名字，真正输入的表达式从第 2 个开始
  if args.length() < 2 {
    println(
      "用法：请在命令后面写一个骰子表达式，例如 2d6+3",
    )
    return
  }
  let expr = args[1]
  match @lib.explain(expr) {
    Some(text) => println(text)
    None => println("看不懂这个表达式：" + expr)
  }
}
