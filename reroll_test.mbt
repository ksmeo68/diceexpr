///|
/// 重掷和爆骰的表达式应该能被认出来，普通写法不算重掷或爆骰。
test "认出重掷和爆骰" {
  assert_true(@diceexpr.is_reroll_explode("4d6r1"))
  assert_true(@diceexpr.is_reroll_explode("4d6ro1"))
  assert_true(@diceexpr.is_reroll_explode("4d6rr1"))
  assert_true(@diceexpr.is_reroll_explode("4d6r<3"))
  assert_true(@diceexpr.is_reroll_explode("4d6rr<=2"))
  assert_true(@diceexpr.is_reroll_explode("4d6r>=5"))
  assert_true(@diceexpr.is_reroll_explode("4d6r>5"))
  assert_true(@diceexpr.is_reroll_explode("4d6r=2"))
  assert_true(@diceexpr.is_reroll_explode("4d6r==2"))
  assert_true(@diceexpr.is_reroll_explode("3d6!"))
  assert_true(@diceexpr.is_reroll_explode("3d6!>=5"))
  assert_true(@diceexpr.is_reroll_explode("3d6!6"))
  assert_true(@diceexpr.is_reroll_explode("4d6r1kh3"))
  assert_true(@diceexpr.is_reroll_explode("4d6kh3r1"))
  assert_true(@diceexpr.is_reroll_explode("4d6r1>=4"))
  assert_true(@diceexpr.is_reroll_explode("3d6!kh2>=8"))
  // 空格和大写也能认出来
  assert_true(@diceexpr.is_reroll_explode(" 4D6 R1 "))
  assert_true(@diceexpr.is_reroll_explode("4d6RR<3"))
  assert_true(@diceexpr.is_reroll_explode("4d6RO1"))
  assert_true(@diceexpr.is_reroll_explode("3d6! KH2"))
  // 没有重掷或爆骰的写法，交给原来的功能处理
  assert_false(@diceexpr.is_reroll_explode("2d6"))
  assert_false(@diceexpr.is_reroll_explode("4d6kh3"))
  assert_false(@diceexpr.is_reroll_explode("6d6>=4"))
  assert_false(@diceexpr.is_reroll_explode("2d6+3"))
}

///|
/// 1 面骰每次都掷出 1，所以结果是固定的，可以用来检查规则。
test "重掷一次和一直重掷" {
  // 只重掷一次：掷出 1，重掷一次还是 1，结果是 1
  assert_eq(@diceexpr.roll_reroll_explode("1d1r1"), Some(1))
  assert_eq(@diceexpr.roll_reroll_explode("1d1ro1"), Some(1))
  assert_eq(@diceexpr.roll_reroll_explode("3d1rr1"), Some(3))
  // 条件不满足时不重掷
  assert_eq(@diceexpr.roll_reroll_explode("3d1r2"), Some(3))
  assert_eq(@diceexpr.roll_reroll_explode("3d1r>1"), Some(3))
  // 条件满足时重掷
  assert_eq(@diceexpr.roll_reroll_explode("3d1r<=1"), Some(3))
  assert_eq(@diceexpr.roll_reroll_explode("3d1rr<2"), Some(3))
}

///|
/// 爆骰有上限：1d1! 每次都爆，加上第一次一共掷 101 次，总和是 101。
test "爆骰和爆骰上限" {
  assert_eq(@diceexpr.roll_reroll_explode("1d1!"), Some(101))
  assert_eq(@diceexpr.roll_reroll_explode("2d1!"), Some(202))
  assert_eq(@diceexpr.roll_reroll_explode("1d1!1"), Some(101))
  assert_eq(@diceexpr.roll_reroll_explode("1d1!>0"), Some(101))
  // 条件不满足时不爆骰
  assert_eq(@diceexpr.roll_reroll_explode("3d1!2"), Some(3))
  assert_eq(@diceexpr.roll_reroll_explode("3d1!<1"), Some(3))
  // 重掷和爆骰一起用
  assert_eq(@diceexpr.roll_reroll_explode("2d1r1!"), Some(202))
  assert_eq(@diceexpr.roll_reroll_explode("2d1!rr1"), Some(202))
}

///|
/// 重掷的结果不会超出骰子本身的范围。
test "重掷结果在合理范围" {
  for _ in 0..<200 {
    match @diceexpr.roll_reroll_explode("4d6r1") {
      Some(n) => assert_true(n >= 4 && n <= 24)
      None => fail("4d6r1 应该能掷出来")
    }
    match @diceexpr.roll_reroll_explode("4d6rr<3") {
      // 一直重掷小于 3 的点数，最后每个骰子至少是 3，除非达到上限
      Some(n) => assert_true(n >= 4 && n <= 24)
      None => fail("4d6rr<3 应该能掷出来")
    }
  }
  // 重掷条件永远满足时，达到 100 次上限后停下，不会卡住
  match @diceexpr.roll_reroll_explode("2d6rr>=1") {
    Some(n) => assert_true(n >= 2 && n <= 12)
    None => fail("2d6rr>=1 应该能掷出来")
  }
}

///|
/// 爆骰只会让总和变大，不会变小。
test "爆骰结果在合理范围" {
  for _ in 0..<200 {
    match @diceexpr.roll_reroll_explode("3d6!") {
      Some(n) => assert_true(n >= 3)
      None => fail("3d6! 应该能掷出来")
    }
    match @diceexpr.roll_reroll_explode("3d6!>=5") {
      Some(n) => assert_true(n >= 3)
      None => fail("3d6!>=5 应该能掷出来")
    }
  }
  // 爆骰条件永远满足时，也会在上限停下
  match @diceexpr.roll_reroll_explode("2d6!>0") {
    Some(n) => assert_true(n >= 2 * 101)
    None => fail("2d6!>0 应该能掷出来")
  }
}

///|
/// 重掷和爆骰可以和 kh、kl 一起用，先重掷、爆骰，再保留。
test "重掷和爆骰配合保留" {
  // 每个 1 面骰爆骰后是 101，保留最高的 2 个，总和 202
  assert_eq(@diceexpr.roll_reroll_explode("3d1!kh2"), Some(202))
  assert_eq(@diceexpr.roll_reroll_explode("3d1!kl1"), Some(101))
  assert_eq(@diceexpr.roll_reroll_explode("3d1kh2!"), Some(202))
  assert_eq(@diceexpr.roll_reroll_explode("4d1r1kh3"), Some(3))
  assert_eq(@diceexpr.roll_reroll_explode("4d1kh3rr1"), Some(3))
  for _ in 0..<100 {
    match @diceexpr.roll_reroll_explode("4d6r1kh3") {
      Some(n) => assert_true(n >= 3 && n <= 18)
      None => fail("4d6r1kh3 应该能掷出来")
    }
    match @diceexpr.roll_reroll_explode("4d6kl1rr1") {
      Some(n) => assert_true(n >= 1 && n <= 6)
      None => fail("4d6kl1rr1 应该能掷出来")
    }
  }
}

///|
/// 重掷和爆骰可以和成功计数一起用，数的是处理后留下的骰子。
test "重掷和爆骰配合成功计数" {
  assert_eq(@diceexpr.roll_reroll_explode("4d1r1>=1"), Some(4))
  assert_eq(@diceexpr.roll_reroll_explode("4d1r1>1"), Some(0))
  assert_eq(@diceexpr.roll_reroll_explode("4d1>=1rr1"), Some(4))
  assert_eq(@diceexpr.roll_reroll_explode("4d1r1kh3==1"), Some(3))
  // 爆骰后每个骰子是 101，满足 >=100
  assert_eq(@diceexpr.roll_reroll_explode("3d1!1>=100"), Some(3))
  assert_eq(@diceexpr.roll_reroll_explode("3d1!1=101"), Some(3))
  assert_eq(@diceexpr.roll_reroll_explode("3d1!kh2>=100"), Some(2))
  // 3d6!>=4 里，紧跟在 ! 后面的 >=4 是爆骰条件，不是成功计数
  for _ in 0..<50 {
    match @diceexpr.roll_reroll_explode("3d6!>=4") {
      Some(n) => assert_true(n >= 3)
      None => fail("3d6!>=4 应该能掷出来")
    }
  }
}

///|
/// 重掷和爆骰可以放进括号和加减乘除的混合运算。
test "重掷和爆骰参与混合运算" {
  assert_eq(@diceexpr.eval_expr("1d1! + 1"), Some(102))
  assert_eq(@diceexpr.eval_expr("(2d1! + 2) * 2"), Some(408))
  assert_eq(@diceexpr.eval_expr("10 - 3d1r1"), Some(7))
  assert_eq(@diceexpr.eval_expr("2d1! / 2"), Some(101))
  assert_eq(@diceexpr.eval_expr("1d1! + 6d1>=1 + 2d1kh2"), Some(109))
  assert_eq(@diceexpr.eval_expr("(3d1!kh2 + 1d1rr1) * 2"), Some(406))
  assert_eq(@diceexpr.eval_expr(" 2D1! + 1D1R1 "), Some(203))
  assert_eq(@diceexpr.eval_expr("2d1r1 + 3d1!1>=100"), Some(5))
  match @diceexpr.eval_expr("(4d6r1 + 2) * 2") {
    Some(n) => assert_true(n >= 12 && n <= 52)
    None => fail("(4d6r1 + 2) * 2 应该能算出来")
  }
  match @diceexpr.eval_expr("3d6! + 1d4") {
    Some(n) => assert_true(n >= 4)
    None => fail("3d6! + 1d4 应该能算出来")
  }
}

///|
/// 说明里写出重掷、爆骰的过程和结果。
test "解释重掷和爆骰的过程" {
  match @diceexpr.explain_reroll_explode("1d1!") {
    Some(text) => {
      assert_true(text.has_prefix("1d1!：掷出 1+1"))
      assert_true(text.contains("满足 >=1 就爆骰，有 1 个爆骰了"))
      assert_true(text.contains("达到上限 100 次，停止继续掷"))
      assert_true(text.has_suffix("；总和 101"))
    }
    None => fail("1d1! 应该能解释出来")
  }
  match @diceexpr.explain_reroll_explode("1d1rr1") {
    Some(text) => {
      assert_true(
        text.contains("一直重掷满足 =1 的骰子，有 1 个重掷了"),
      )
      assert_true(text.contains("达到上限 100 次"))
      assert_true(text.has_suffix("；总和 1"))
    }
    None => fail("1d1rr1 应该能解释出来")
  }
  match @diceexpr.explain_reroll_explode("3d1!kh2") {
    Some(text) => {
      assert_true(text.contains("(丢)"))
      assert_true(text.contains("保留最高 2 个，留下 101, 101"))
      assert_true(text.has_suffix("；总和 202"))
    }
    None => fail("3d1!kh2 应该能解释出来")
  }
  match @diceexpr.explain_reroll_explode("3d1r1>=1") {
    Some(text) => {
      assert_true(text.contains("重掷一次满足 =1 的骰子"))
      assert_true(text.has_suffix("；成功 3 个"))
    }
    None => fail("3d1r1>=1 应该能解释出来")
  }
  match @diceexpr.explain_reroll_explode("4d6r<3") {
    Some(text) => assert_true(text.has_prefix("4d6r<3：掷出 "))
    None => fail("4d6r<3 应该能解释出来")
  }
  // 普通写法不归这里解释
  assert_eq(@diceexpr.explain_reroll_explode("2d6"), None)
  assert_eq(@diceexpr.explain_reroll_explode("6d6>=4"), None)
}

///|
/// 写错的重掷和爆骰应该读不懂，返回 None，而不是出错。
test "重掷和爆骰写错时读不懂" {
  let bad : Array[String] = [
    "4d6r", "4d6rr", "4d6ro", "4d6r<", "4d6r>=", "4d6rx1", "4d6r-1", "4d6r1r2", "4d6r1rr2",
    "3d6!!", "3d6!>", "3d6!>=", "3d6!a", "4d6r1kh5", "4d6r1kh0", "4d6r1kh3kh2", "4d6r1>=4>=2",
    "101d6r1", "2d1001!", "0d6r1", "4d0r1", "4d6r100001", "d6r1", "r1", "!", "4d6r1+3",
    "4d6r1x", "", "4d6 r 1 a",
  ]
  for expr in bad {
    assert_eq(@diceexpr.roll_reroll_explode(expr), None)
    assert_eq(@diceexpr.explain_reroll_explode(expr), None)
  }
  // 放进混合运算时，写错的也算不出结果
  assert_eq(@diceexpr.eval_expr("4d6r + 1"), None)
  assert_eq(@diceexpr.eval_expr("3d6!! + 1"), None)
  assert_eq(@diceexpr.eval_expr("(4d6r1"), None)
  assert_eq(@diceexpr.eval_expr("4d6r1 #"), None)
  assert_eq(@diceexpr.eval_expr("101d6!"), None)
}

///|
/// 原来的写法不受影响。
test "加上重掷和爆骰后原来的写法照常" {
  assert_eq(@diceexpr.roll_ndm("1d1"), Some(1))
  assert_eq(@diceexpr.roll_ndm_mod("1d1+2"), Some(3))
  assert_eq(@diceexpr.roll_ndm_keep("4d1kh3"), Some(3))
  assert_eq(@diceexpr.roll_success("6d1>=1"), Some(6))
  assert_eq(@diceexpr.eval_expr("6d1>=1 * 2"), Some(12))
  assert_eq(@diceexpr.explain_reroll_explode("4d6kh3"), None)
}
