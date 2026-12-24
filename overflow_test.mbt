///|
/// 结果太大，超出 32 位整数范围时，不算，返回 None，不会给出错误的数字。
test "结果超出范围时算不出" {
  // 乘法、连乘
  assert_eq(@diceexpr.eval_expr("100000*100000"), None)
  assert_eq(@diceexpr.eval_expr("100000*100000*100000"), None)
  assert_eq(@diceexpr.eval_expr("100000*30000"), None)
  // 减法得到的负数超出范围
  assert_eq(@diceexpr.eval_expr("0-100000*100000"), None)
  // 加法超出范围
  assert_eq(@diceexpr.eval_expr("100000*21474+83648"), None)
  // 取相反数超出范围
  assert_eq(@diceexpr.eval_expr("-(0-100000*21474-83648)"), None)
  // 最小的整数除以 -1 超出范围
  assert_eq(@diceexpr.eval_expr("(0-100000*21474-83648)/-1"), None)
  // 中间结果超出范围，即使最后的结果能存下也不算
  assert_eq(@diceexpr.eval_expr("100000*100000-100000*100000"), None)
  assert_eq(@diceexpr.eval_expr("100000*100000*2/100000"), None)
  // 骰子乘上大数也会超出范围
  assert_eq(@diceexpr.eval_expr("2d6*100000*100000"), None)
  assert_eq(@diceexpr.eval_expr("(1d1 + 0) * 100000 * 100000"), None)
}

///|
/// 刚好在范围内的结果照常算出，写法不对和超出范围能区分开。
test "刚好在范围内的结果和超出范围的区分" {
  assert_eq(@diceexpr.eval_expr("100000*21474+83647"), Some(2147483647))
  assert_eq(@diceexpr.eval_expr("0-100000*21474-83648"), Some(-2147483648))
  assert_eq(@diceexpr.eval_expr("(0-100000*21474-83648)/1"), Some(-2147483648))
  assert_eq(@diceexpr.eval_expr("-7/2"), Some(-3))
  assert_eq(@diceexpr.eval_expr("7/-2"), Some(-3))
  assert_eq(@diceexpr.eval_expr("100000+100000"), Some(200000))
  assert_eq(@diceexpr.eval_expr_checked("100000*100000*100000"), (None, true))
  assert_eq(@diceexpr.eval_expr_checked("1/0"), (None, false))
  assert_eq(@diceexpr.eval_expr_checked("abc"), (None, false))
  assert_eq(@diceexpr.eval_expr_checked("2+3*4"), (Some(14), false))
  assert_true(@diceexpr.simulate(10, "100000*100000") is Err(Overflow))
  assert_true(@diceexpr.simulate(10, "abc") is Err(BadExpr))
}
