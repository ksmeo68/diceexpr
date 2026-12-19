///|
test "整数运算不用掷骰也能算" {
  assert_eq(@diceexpr.eval_expr("1+2*3"), Some(7))
  assert_eq(@diceexpr.eval_expr("(1+2)*3"), Some(9))
  assert_eq(@diceexpr.eval_expr("8/2"), Some(4))
  assert_eq(@diceexpr.eval_expr("7/2"), Some(3))
  assert_eq(@diceexpr.eval_expr("2+3*4-1"), Some(13))
  assert_eq(@diceexpr.eval_expr("10-2-3"), Some(5))
  assert_eq(@diceexpr.eval_expr("20/2/5"), Some(2))
  assert_eq(@diceexpr.eval_expr("-3+5"), Some(2))
  assert_eq(@diceexpr.eval_expr("4*0"), Some(0))
}

///|
test "混合骰子表达式的结果在合理范围" {
  match @diceexpr.eval_expr("(4d6kh3 + 2) * 2 - 1d4") {
    Some(value) =>
      assert_true(value >= (3 + 2) * 2 - 4 && value <= (18 + 2) * 2 - 1)
    None => fail("应该能算出结果")
  }
  match @diceexpr.eval_expr("2d6 + 3") {
    Some(value) => assert_true(value >= 5 && value <= 15)
    None => fail("应该能算出结果")
  }
  match @diceexpr.eval_expr(" 4D6KH3 + 1 ") {
    Some(value) => assert_true(value >= 4 && value <= 19)
    None => fail("大写和空格也应该能算")
  }
}

///|
test "写错的混合运算算不出结果" {
  assert_eq(@diceexpr.eval_expr(""), None)
  assert_eq(@diceexpr.eval_expr("1+"), None)
  assert_eq(@diceexpr.eval_expr("(1+2"), None)
  assert_eq(@diceexpr.eval_expr("1+2)"), None)
  assert_eq(@diceexpr.eval_expr("1/0"), None)
  assert_eq(@diceexpr.eval_expr("1**2"), None)
  assert_eq(@diceexpr.eval_expr("abc"), None)
  assert_eq(@diceexpr.eval_expr("2d6+"), None)
  assert_eq(@diceexpr.eval_expr("()"), None)
}
