// 黑盒测试：只检查对外公开的函数。

///|
/// "2d6" 应该被读成 2 个骰子、每个 6 面。
test "读懂 2d6" {
  assert_eq(@diceexpr.parse_ndm("2d6"), Some((2, 6)))
}

///|
/// 缺数字、不是数字、或者是 0，都应该读不懂。
test "写法不对时读不懂" {
  assert_eq(@diceexpr.parse_ndm("2d"), None)
  assert_eq(@diceexpr.parse_ndm("d6"), None)
  assert_eq(@diceexpr.parse_ndm("abc"), None)
  assert_eq(@diceexpr.parse_ndm("0d6"), None)
  assert_eq(@diceexpr.parse_ndm("2d0"), None)
}

///|
/// 2d6 掷 30 次，每次总和都应该在 2 到 12 之间。
/// 写法不对时应该返回 None。
test "掷骰结果在合理范围" {
  for _ in 0..<30 {
    match @diceexpr.roll_ndm("2d6") {
      Some(total) => assert_true(total >= 2 && total <= 12)
      None => fail("2d6 应该能掷出来")
    }
  }
  assert_eq(@diceexpr.roll_ndm("abc"), None)
}