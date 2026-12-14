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

///|
/// kh 和 kl 应该被读成个数、面数、保留几个，以及是否保留最高。
test "读懂保留最高或最低" {
  assert_eq(@diceexpr.parse_ndm_keep("4d6kh3"), Some((4, 6, 3, true)))
  assert_eq(@diceexpr.parse_ndm_keep("4d6kl1"), Some((4, 6, 1, false)))
}

///|
/// 保留个数比骰子个数还多，或者保留后面缺数字，都应该读不懂。
test "保留写法不对时读不懂" {
  assert_eq(@diceexpr.parse_ndm_keep("4d6kh5"), None)
  assert_eq(@diceexpr.parse_ndm_keep("4d6kh"), None)
  assert_eq(@diceexpr.parse_ndm_keep("4d6kl0"), None)
  assert_eq(@diceexpr.parse_ndm_keep("2d6"), None)
}

///|
/// 4d6kh3 掷 30 次，留下最高的 3 个，结果应该在 3 到 18 之间。
/// 4d6kl1 掷 30 次，只留下最低的 1 个，结果应该在 1 到 6 之间。
test "保留后的掷骰结果在合理范围" {
  for _ in 0..<30 {
    match @diceexpr.roll_ndm_keep("4d6kh3") {
      Some(total) => assert_true(total >= 3 && total <= 18)
      None => fail("4d6kh3 应该能掷出来")
    }
    match @diceexpr.roll_ndm_keep("4d6kl1") {
      Some(total) => assert_true(total >= 1 && total <= 6)
      None => fail("4d6kl1 应该能掷出来")
    }
  }
  assert_eq(@diceexpr.roll_ndm_keep("4d6kh5"), None)
}

///|
/// 解释 2d6 时，说明里应该有“掷出”和“总和”，并且以“2d6：”开头。
test "解释 2d6 的掷骰过程" {
  match @diceexpr.explain("2d6") {
    Some(text) => {
      assert_true(text.has_prefix("2d6："))
      assert_true(text.contains("掷出"))
      assert_true(text.contains("总和"))
    }
    None => fail("2d6 应该能解释出来")
  }
}

///|
/// 解释带加减的写法时，说明里应该写出修正值。
/// 写法不对时应该返回 None。
test "解释带修正的掷骰过程" {
  match @diceexpr.explain("2d6+3") {
    Some(text) => assert_true(text.contains("修正 +3"))
    None => fail("2d6+3 应该能解释出来")
  }
  match @diceexpr.explain("2d6-1") {
    Some(text) => assert_true(text.contains("修正 -1"))
    None => fail("2d6-1 应该能解释出来")
  }
  assert_eq(@diceexpr.explain("abc"), None)
}

///|
/// 解释 4d6kh3 和 4d6kl1 时，说明里应该写出保留方式、留下的点数和丢掉的点数。
test "解释保留最高或最低的掷骰过程" {
  match @diceexpr.explain("4d6kh3") {
    Some(text) => {
      assert_true(text.contains("保留最高 3 个"))
      assert_true(text.contains("留下"))
      assert_true(text.contains("丢掉"))
    }
    None => fail("4d6kh3 应该能解释出来")
  }
  match @diceexpr.explain("4d6kl1") {
    Some(text) => assert_true(text.contains("保留最低 1 个"))
    None => fail("4d6kl1 应该能解释出来")
  }
  assert_eq(@diceexpr.explain("4d6kh5"), None)
}