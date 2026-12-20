///|
/// 成功计数应该被读成骰子部分、比较方式和目标点数。
test "读懂成功计数" {
  assert_eq(@diceexpr.parse_success("6d6>=4"), Some(("6d6", ">=", 4)))
  assert_eq(@diceexpr.parse_success("6d6>4"), Some(("6d6", ">", 4)))
  assert_eq(@diceexpr.parse_success("6d6<4"), Some(("6d6", "<", 4)))
  assert_eq(@diceexpr.parse_success("6d6<=4"), Some(("6d6", "<=", 4)))
  assert_eq(@diceexpr.parse_success("6d6=4"), Some(("6d6", "=", 4)))
  assert_eq(@diceexpr.parse_success("6d6==4"), Some(("6d6", "=", 4)))
  assert_eq(@diceexpr.parse_success("4d6kh3>=5"), Some(("4d6kh3", ">=", 5)))
  assert_eq(@diceexpr.parse_success("4d6kl1<=2"), Some(("4d6kl1", "<=", 2)))
  // 目标点数可以是 0
  assert_eq(@diceexpr.parse_success("6d6>=0"), Some(("6d6", ">=", 0)))
}

///|
/// 没有比较条件、比较条件写错、或者骰子部分写错，都应该读不懂。
test "成功计数写错时读不懂" {
  assert_eq(@diceexpr.parse_success("6d6"), None)
  assert_eq(@diceexpr.parse_success("6d6>="), None)
  assert_eq(@diceexpr.parse_success("6d6>"), None)
  assert_eq(@diceexpr.parse_success("6d6="), None)
  assert_eq(@diceexpr.parse_success("6d6><4"), None)
  assert_eq(@diceexpr.parse_success("6d6=>4"), None)
  assert_eq(@diceexpr.parse_success("6d6=<4"), None)
  assert_eq(@diceexpr.parse_success("6d6===4"), None)
  assert_eq(@diceexpr.parse_success("6d6>=4a"), None)
  assert_eq(@diceexpr.parse_success("6d6>=-1"), None)
  assert_eq(@diceexpr.parse_success("6d6>=4>=2"), None)
  assert_eq(@diceexpr.parse_success("6d6>=100001"), None)
  assert_eq(@diceexpr.parse_success(">=4"), None)
  assert_eq(@diceexpr.parse_success("abc>=4"), None)
  assert_eq(@diceexpr.parse_success("0d6>=4"), None)
  assert_eq(@diceexpr.parse_success("101d6>=4"), None)
  assert_eq(@diceexpr.parse_success("4d6kh5>=4"), None)
  assert_eq(@diceexpr.parse_success("2d6+3>=4"), None)
  assert_eq(@diceexpr.roll_success("6d6>="), None)
  assert_eq(@diceexpr.explain_success("6d6>>4"), None)
}

///|
/// 每种比较方式掷出来的成功个数都在合理范围里。
/// 一定成功或一定失败的条件，可以精确检查结果。
test "各种比较方式的成功计数" {
  for _ in 0..<30 {
    match @diceexpr.roll_success("6d6>=4") {
      Some(n) => assert_true(n >= 0 && n <= 6)
      None => fail("6d6>=4 应该能算出来")
    }
    match @diceexpr.roll_success("6d6>3") {
      Some(n) => assert_true(n >= 0 && n <= 6)
      None => fail("6d6>3 应该能算出来")
    }
    match @diceexpr.roll_success("6d6<3") {
      Some(n) => assert_true(n >= 0 && n <= 6)
      None => fail("6d6<3 应该能算出来")
    }
    match @diceexpr.roll_success("6d6<=2") {
      Some(n) => assert_true(n >= 0 && n <= 6)
      None => fail("6d6<=2 应该能算出来")
    }
    match @diceexpr.roll_success("6d6=6") {
      Some(n) => assert_true(n >= 0 && n <= 6)
      None => fail("6d6=6 应该能算出来")
    }
    match @diceexpr.roll_success("6d6==6") {
      Some(n) => assert_true(n >= 0 && n <= 6)
      None => fail("6d6==6 应该能算出来")
    }
  }
  // 6 面骰的点数总是在 1 到 6 之间
  assert_eq(@diceexpr.roll_success("6d6>=1"), Some(6))
  assert_eq(@diceexpr.roll_success("6d6>0"), Some(6))
  assert_eq(@diceexpr.roll_success("6d6<=6"), Some(6))
  assert_eq(@diceexpr.roll_success("6d6<7"), Some(6))
  assert_eq(@diceexpr.roll_success("6d6>6"), Some(0))
  assert_eq(@diceexpr.roll_success("6d6<1"), Some(0))
  assert_eq(@diceexpr.roll_success("6d6=0"), Some(0))
  assert_eq(@diceexpr.roll_success("6d6==7"), Some(0))
  // 1 面骰只能掷出 1
  assert_eq(@diceexpr.roll_success("3d1=1"), Some(3))
  assert_eq(@diceexpr.roll_success("3d1==1"), Some(3))
  assert_eq(@diceexpr.roll_success("3d1>1"), Some(0))
  assert_eq(@diceexpr.roll_success("3d1<2"), Some(3))
}

///|
/// 带 kh 或 kl 时，只数保留下来的骰子，所以成功个数不会超过保留的个数。
test "成功计数和保留一起用" {
  for _ in 0..<30 {
    match @diceexpr.roll_success("4d6kh3>=1") {
      Some(n) => assert_eq(n, 3)
      None => fail("4d6kh3>=1 应该能算出来")
    }
    match @diceexpr.roll_success("4d6kl1<=6") {
      Some(n) => assert_eq(n, 1)
      None => fail("4d6kl1<=6 应该能算出来")
    }
    match @diceexpr.roll_success("4d6kh2>=4") {
      Some(n) => assert_true(n >= 0 && n <= 2)
      None => fail("4d6kh2>=4 应该能算出来")
    }
  }
  assert_eq(@diceexpr.roll_success("4d6kh5>=4"), None)
}

///|
/// 成功计数可以放进混合运算，结果是成功个数参与加减乘除。
test "成功计数参与混合运算" {
  // 6 个骰子全部成功，所以成功个数一定是 6
  assert_eq(@diceexpr.eval_expr("6d6>=1 + 1"), Some(7))
  assert_eq(@diceexpr.eval_expr("(6d6>=1) * 2"), Some(12))
  assert_eq(@diceexpr.eval_expr("10 - 6d6>6"), Some(10))
  assert_eq(@diceexpr.eval_expr("6d6>=1 / 2"), Some(3))
  assert_eq(@diceexpr.eval_expr("(4d6kh3>=1 + 1d1=1) * 2"), Some(8))
  match @diceexpr.eval_expr("6d6>=4 + 1") {
    Some(n) => assert_true(n >= 1 && n <= 7)
    None => fail("6d6>=4 + 1 应该能算出来")
  }
  // 写错的比较条件算不出结果
  assert_eq(@diceexpr.eval_expr("6d6>="), None)
  assert_eq(@diceexpr.eval_expr("6d6><4"), None)
  assert_eq(@diceexpr.eval_expr("6d6>=4>=2"), None)
  assert_eq(@diceexpr.eval_expr("6d6>=a"), None)
  assert_eq(@diceexpr.eval_expr("(6d6>=4"), None)
}

///|
/// 空格和大写字母也应该能算成功计数。
test "成功计数接受空格和大写" {
  assert_eq(@diceexpr.eval_expr(" 6D6 >= 1 "), Some(6))
  assert_eq(@diceexpr.eval_expr("6D6==1 * 0 + 3d1 = 1"), Some(3))
  assert_eq(@diceexpr.eval_expr("4D6KH3 >= 1"), Some(3))
  assert_eq(@diceexpr.eval_expr("4d6KL1 <= 6 + 2"), Some(3))
}

///|
/// 成功计数的说明里应该写出掷出的点数和成功个数。
test "解释成功计数的过程" {
  match @diceexpr.explain_success("6d6>=4") {
    Some(text) => {
      assert_true(text.has_prefix("6d6>=4：掷出 "))
      assert_true(text.contains("满足 >=4 的有"))
      assert_true(text.contains("成功"))
    }
    None => fail("6d6>=4 应该能解释出来")
  }
  match @diceexpr.explain_success("6d6>6") {
    Some(text) => assert_true(text.has_suffix("成功 0 个"))
    None => fail("6d6>6 应该能解释出来")
  }
  match @diceexpr.explain_success("4d6kh3>=5") {
    Some(text) => assert_true(text.contains("保留最高 3 个"))
    None => fail("4d6kh3>=5 应该能解释出来")
  }
  assert_eq(@diceexpr.explain_success("2d6"), None)
}

///|
/// 2d6>=5：两个骰子都小于 5 有 16 种，恰好一个大于等于 5 有 16 种，两个都大于等于 5 有 4 种。
test "算出成功个数的分布" {
  assert_eq(
    @diceexpr.distribution_success("2d6>=5"),
    Some([(0, 16), (1, 16), (2, 4)]),
  )
  assert_eq(
    @diceexpr.distribution_success("2d6=6"),
    Some([(0, 25), (1, 10), (2, 1)]),
  )
  assert_eq(@diceexpr.distribution_success("3d1<2"), Some([(3, 1)]))
  // 带保留时，成功个数最多是保留的个数
  assert_eq(@diceexpr.distribution_success("4d6kh3>=7"), Some([(0, 1296)]))
  match @diceexpr.distribution_success("4d6kl1<=2") {
    Some(rows) => {
      let mut total = 0
      for row in rows {
        let (successes, ways) = row
        assert_true(successes <= 1)
        total = total + ways
      }
      assert_eq(total, 1296)
    }
    None => fail("4d6kl1<=2 应该能算出分布")
  }
  assert_eq(@diceexpr.distribution_success("6d6"), None)
  assert_eq(@diceexpr.distribution_success("6d6>="), None)
  // 掷法太多时算不出分布
  assert_eq(@diceexpr.distribution_success("100d6>=4"), None)
}

///|
/// 成功个数的分布文字。
test "把成功个数的分布写成文字" {
  let expected = "1d6>=4 的成功个数分布，一共 6 种掷法：\n  成功 0 个：3 种，约 50.0%\n  成功 1 个：3 种，约 50.0%"
  assert_eq(@diceexpr.format_success_distribution("1d6>=4"), Some(expected))
  assert_eq(@diceexpr.format_success_distribution("abc"), None)
}
