///|
fn main {
  // 桌游走格子，只需要两个骰子的点数总和
  match @dice.roll_ndm("2d6") {
    Some(steps) => println("桌游移动，向前走 \{steps} 格")
    None => println("无法解析移动骰子")
  }

  // 跑团做技能检定，加上 5 点加成后达到 15 就算通过
  match @dice.roll_ndm_mod("1d20+5") {
    Some(score) => {
      let result = if score >= 15 { "通过" } else { "未通过" }
      println("技能检定，最终点数 \{score}，\{result}")
    }
    None => println("无法解析检定骰子")
  }

  // 生成角色属性时，显示四个骰子中哪些被保留
  match @dice.explain("4d6kh3") {
    Some(detail) => println("角色属性，" + detail)
    None => println("无法解析属性骰子")
  }
}
