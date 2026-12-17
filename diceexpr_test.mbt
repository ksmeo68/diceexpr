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

///|
/// "2d6" 的总和从 2 到 12。
/// 每种总和的掷法数量应该是 1、2、3、4、5、6、5、4、3、2、1。
/// 下标 0 和 1 不可能出现，所以是 0。
test "算出 2d6 每种总和的掷法数量" {
  let expected = [0, 0, 1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1]
  assert_eq(@diceexpr.distribution_ndm("2d6"), Some(expected))
}

///|
/// 写法不对时，不应该算出分布。
test "写法不对时算不出分布" {
  assert_eq(@diceexpr.distribution_ndm("2d"), None)
  assert_eq(@diceexpr.distribution_ndm("hello"), None)
}

///|
/// "2d6+3" 的总和从 5 到 15。
/// 掷法数量和 "2d6" 一样，只是每个总和都加了 3。
test "算出 2d6+3 每种总和的掷法数量" {
  let expected = [
    (5, 1),
    (6, 2),
    (7, 3),
    (8, 4),
    (9, 5),
    (10, 6),
    (11, 5),
    (12, 4),
    (13, 3),
    (14, 2),
    (15, 1),
  ]
  assert_eq(@diceexpr.distribution("2d6+3"), Some(expected))
}

///|
/// "2d6-1" 的总和从 1 到 11。
/// 掷法数量和 "2d6" 一样，只是每个总和都减了 1。
test "算出 2d6-1 每种总和的掷法数量" {
  let expected = [
    (1, 1),
    (2, 2),
    (3, 3),
    (4, 4),
    (5, 5),
    (6, 6),
    (7, 5),
    (8, 4),
    (9, 3),
    (10, 2),
    (11, 1),
  ]
  assert_eq(@diceexpr.distribution("2d6-1"), Some(expected))
}

///|
/// 没有修正的 "2d6" 也应该能用这个函数算出来。
/// 写法不对时返回 None。
test "distribution 也能算 2d6，写错时返回 None" {
  let expected = [
    (2, 1),
    (3, 2),
    (4, 3),
    (5, 4),
    (6, 5),
    (7, 6),
    (8, 5),
    (9, 4),
    (10, 3),
    (11, 2),
    (12, 1),
  ]
  assert_eq(@diceexpr.distribution("2d6"), Some(expected))
  assert_eq(@diceexpr.distribution("2d6+"), None)
  assert_eq(@diceexpr.distribution("hello"), None)
}

///|
/// "4d6kh3" 一共有 6×6×6×6 = 1296 种掷法。
/// 留下最高的 3 个后，总和从 3 到 18，最常见的是 13。
test "算出 4d6kh3 每种总和的掷法数量" {
  let expected = [
    (3, 1),
    (4, 4),
    (5, 10),
    (6, 21),
    (7, 38),
    (8, 62),
    (9, 91),
    (10, 122),
    (11, 148),
    (12, 167),
    (13, 172),
    (14, 160),
    (15, 131),
    (16, 94),
    (17, 54),
    (18, 21),
  ]
  assert_eq(@diceexpr.distribution("4d6kh3"), Some(expected))
}

///|
/// "4d6kl1" 只留下最低的 1 个，总和就是 1 到 6。
/// 结果偏向小的点数：总和 1 有 671 种，总和 6 只有 1 种。
test "算出 4d6kl1 每种总和的掷法数量" {
  let expected = [(1, 671), (2, 369), (3, 175), (4, 65), (5, 15), (6, 1)]
  assert_eq(@diceexpr.distribution("4d6kl1"), Some(expected))
}

///|
/// 保留的个数比骰子个数还多时，写法不对，应该算不出分布。
test "保留个数太多时算不出分布" {
  assert_eq(@diceexpr.distribution("4d6kh5"), None)
}

///|
/// 1d6 每一面都是 1 种，约占 16.6%。
test "把 1d6 的概率分布写成文字" {
  let expected = "1d6 的概率分布，一共 6 种掷法：\n  总和 1：1 种，约 16.6%\n  总和 2：1 种，约 16.6%\n  总和 3：1 种，约 16.6%\n  总和 4：1 种，约 16.6%\n  总和 5：1 种，约 16.6%\n  总和 6：1 种，约 16.6%"
  assert_eq(@diceexpr.format_distribution("1d6"), Some(expected))
}

///|
/// 写法不对时，写不出概率分布文字。
test "写法不对时写不出概率分布文字" {
  assert_eq(@diceexpr.format_distribution("abc"), None)
}

///|
/// 空文字、前后有空格、大写的 D，都应该读不懂。
test "空文字、空格和大写 D 都读不懂" {
  assert_eq(@diceexpr.parse_ndm(""), None)
  assert_eq(@diceexpr.parse_ndm(" 2d6"), None)
  assert_eq(@diceexpr.parse_ndm("2d6 "), None)
  assert_eq(@diceexpr.parse_ndm("2D6"), None)
  assert_eq(@diceexpr.explain(""), None)
}

///|
/// 前面多写的 0 不影响数值，02d6 仍然是 2 个 6 面骰。
/// 1d1 只有 1 个 1 面骰，结果只能是 1。
test "前面的 0 和 1d1 也能读懂" {
  assert_eq(@diceexpr.parse_ndm("02d6"), Some((2, 6)))
  assert_eq(@diceexpr.roll_ndm("1d1"), Some(1))
}

///|
/// 保留的个数等于骰子个数时，全部留下，这是允许的。
test "保留个数等于骰子个数时可以读懂" {
  assert_eq(@diceexpr.parse_ndm_keep("4d6kh4"), Some((4, 6, 4, true)))
  assert_eq(@diceexpr.parse_ndm_keep("4d6kl4"), Some((4, 6, 4, false)))
}

///|
/// 骰子个数超过 100、面数超过 1000、或者数字大到会出问题，都应该读不懂。
test "数字太大时读不懂" {
  assert_eq(@diceexpr.parse_ndm("100d6"), Some((100, 6)))
  assert_eq(@diceexpr.parse_ndm("101d6"), None)
  assert_eq(@diceexpr.parse_ndm("2d1000"), Some((2, 1000)))
  assert_eq(@diceexpr.parse_ndm("2d1001"), None)
  assert_eq(@diceexpr.parse_ndm("100000d6"), None)
  assert_eq(@diceexpr.parse_ndm("9999999999d6"), None)
  assert_eq(@diceexpr.explain("9999999999d6"), None)
  assert_eq(@diceexpr.distribution("100000d6"), None)
  assert_eq(@diceexpr.parse_ndm_mod("2d6+100001"), None)
}
