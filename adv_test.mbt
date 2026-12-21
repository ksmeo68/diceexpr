///|
/// 优势和劣势的表达式应该能被认出来，普通写法不算。
test "认出优势和劣势" {
  assert_true(@diceexpr.is_advantage("d20adv"))
  assert_true(@diceexpr.is_advantage("1d20adv"))
  assert_true(@diceexpr.is_advantage("d20dis"))
  assert_true(@diceexpr.is_advantage("2d6dis-1"))
  assert_true(@diceexpr.is_advantage("d20adv+5"))
  // 空格和大写也能认出来
  assert_true(@diceexpr.is_advantage(" D20 ADV "))
  assert_true(@diceexpr.is_advantage("2D6Dis+2"))
  // 普通写法和写错的写法不算
  assert_false(@diceexpr.is_advantage("2d6"))
  assert_false(@diceexpr.is_advantage("d20"))
  assert_false(@diceexpr.is_advantage("d20advantage"))
  assert_false(@diceexpr.is_advantage("d20adv+"))
  assert_false(@diceexpr.is_advantage("d20advkh1"))
  assert_false(@diceexpr.is_advantage("0d20adv"))
  assert_false(@diceexpr.is_advantage("d0adv"))
  assert_false(@diceexpr.is_advantage("101d6adv"))
  assert_false(@diceexpr.is_advantage("d1001adv"))
}

///|
/// 1 面骰每次都掷出 1，所以结果是固定的，可以用来检查规则。
test "优势和劣势的结果" {
  assert_eq(@diceexpr.roll_advantage("d1adv"), Some(1))
  assert_eq(@diceexpr.roll_advantage("3d1dis"), Some(3))
  assert_eq(@diceexpr.roll_advantage("d1adv+5"), Some(6))
  assert_eq(@diceexpr.roll_advantage("2d1dis-1"), Some(1))
  assert_eq(@diceexpr.roll_advantage("2d6"), None)
  // 放进混合运算
  assert_eq(@diceexpr.eval_expr("d1adv+5"), Some(6))
  assert_eq(@diceexpr.eval_expr("d1adv + 5"), Some(6))
  assert_eq(@diceexpr.eval_expr("(2d1dis + 3) * 2"), Some(10))
  assert_eq(@diceexpr.eval_expr("D1ADV + 1d1"), Some(2))
  assert_eq(@diceexpr.eval_expr("d1adv + d1dis"), Some(2))
  assert_eq(@diceexpr.eval_expr("d1advantage"), None)
  // 单独的 d20 仍然不支持
  assert_eq(@diceexpr.eval_expr("d20"), None)
}

///|
/// 过程说明里要写出两次掷骰和最后的结果。
test "优势和劣势的过程说明" {
  assert_eq(
    @diceexpr.explain_advantage("d1adv+2"),
    Some(
      "d1adv+2：优势掷两次，第一次掷出 1，第二次掷出 1；两次相同，取 1；修正 +2；结果 3",
    ),
  )
  assert_eq(
    @diceexpr.explain_advantage("2d1dis"),
    Some(
      "2d1dis：劣势掷两次，第一次掷出 1, 1（合计 2），第二次掷出 1, 1（合计 2）；两次相同，取 2；结果 2",
    ),
  )
  assert_eq(@diceexpr.explain_advantage("2d6"), None)
}

///|
/// 优势和劣势的概率分布可以精确算出来。
test "优势和劣势的概率分布" {
  // d2 优势：两次合起来 4 种，较高的一次是 1 只有 1 种，是 2 有 3 种
  assert_eq(
    @diceexpr.distribution_advantage("d2adv"),
    Some([(1L, 1L), (2L, 3L)]),
  )
  // d2 劣势：较低的一次是 1 有 3 种，是 2 只有 1 种
  assert_eq(
    @diceexpr.distribution_advantage("d2dis"),
    Some([(1L, 3L), (2L, 1L)]),
  )
  // 修正值把结果整体移动
  assert_eq(
    @diceexpr.distribution_advantage("d2adv+3"),
    Some([(4L, 1L), (5L, 3L)]),
  )
  // d20 优势掷出 20 的概率是 39/400，约为 9.75%
  match @diceexpr.distribution_advantage("d20adv") {
    Some(rows) => {
      assert_eq(rows.length(), 20)
      assert_eq(rows[19], (20L, 39L))
      assert_eq(rows[0], (1L, 1L))
      let mut total = 0L
      for row in rows {
        let (_, ways) = row
        total = total + ways
      }
      assert_eq(total, 400L)
    }
    None => fail("d20adv 应该能算出分布")
  }
  // d20 劣势掷出 1 的概率也是 39/400
  match @diceexpr.distribution_advantage("d20dis") {
    Some(rows) => assert_eq(rows[0], (1L, 39L))
    None => fail("d20dis 应该能算出分布")
  }
  assert_eq(
    @diceexpr.format_advantage_distribution("d2adv"),
    Some(
      "d2adv 的概率分布，一共 4 种掷法：\n  总和 1：1 种，约 25.0%\n  总和 2：3 种，约 75.0%",
    ),
  )
  // 两次合起来超过 100 万种掷法时不算
  assert_eq(@diceexpr.distribution_advantage("4d6adv"), None)
  assert_eq(@diceexpr.distribution_advantage("2d6"), None)
}
