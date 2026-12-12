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

///|
/// 加减写法应该被读成个数、面数和修正值。
/// 没有加减时，修正值是 0。
test "读懂加减修正" {
  assert_eq(@diceexpr.parse_ndm_mod("2d6+3"), Some((2, 6, 3)))
  assert_eq(@diceexpr.parse_ndm_mod("2d6-1"), Some((2, 6, -1)))
  assert_eq(@diceexpr.parse_ndm_mod("2d6"), Some((2, 6, 0)))
}

///|
/// 加减后面缺数字，或者不是数字，都应该读不懂。
test "加减写法不对时读不懂" {
  assert_eq(@diceexpr.parse_ndm_mod("2d6+"), None)
  assert_eq(@diceexpr.parse_ndm_mod("2d6-"), None)
  assert_eq(@diceexpr.parse_ndm_mod("2d6+x"), None)
}

///|
/// 2d6+3 掷 30 次，结果应该在 5 到 15 之间。
/// 2d6-1 掷 30 次，结果应该在 1 到 11 之间。
test "带修正的掷骰结果在合理范围" {
  for _ in 0..<30 {
    match @diceexpr.roll_ndm_mod("2d6+3") {
      Some(total) => assert_true(total >= 5 && total <= 15)
      None => fail("2d6+3 应该能掷出来")
    }
    match @diceexpr.roll_ndm_mod("2d6-1") {
      Some(total) => assert_true(total >= 1 && total <= 11)
      None => fail("2d6-1 应该能掷出来")
    }
  }
  assert_eq(@diceexpr.roll_ndm_mod("2d6+"), None)
}