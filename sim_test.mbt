///|
/// 模拟次数只能写数字。
test "读懂模拟次数" {
  assert_eq(@diceexpr.parse_sim_times("1000"), Some(1000))
  assert_eq(@diceexpr.parse_sim_times(" 5 "), Some(5))
  assert_eq(@diceexpr.parse_sim_times("0"), Some(0))
  assert_eq(@diceexpr.parse_sim_times(""), None)
  assert_eq(@diceexpr.parse_sim_times("abc"), None)
  assert_eq(@diceexpr.parse_sim_times("-3"), None)
  assert_eq(@diceexpr.parse_sim_times("1.5"), None)
  assert_eq(@diceexpr.parse_sim_times("10次"), None)
  assert_eq(@diceexpr.parse_sim_times("99999999999"), None)
}

///|
/// 1 面骰每次都掷出 1，所以模拟结果是固定的，可以检查输出文字。
test "批量模拟的结果" {
  assert_eq(
    @diceexpr.simulate(3, "2d1"),
    Ok(
      "2d1 模拟了 3 次：\n  平均值：2.00\n  最小值：2\n  最大值：2\n  最常见：2，出现 3 次，约 100.00%",
    ),
  )
  // 带修正值和大写的 D
  assert_eq(
    @diceexpr.simulate(2, "3D1+4"),
    Ok(
      "3d1+4 模拟了 2 次：\n  平均值：7.00\n  最小值：7\n  最大值：7\n  最常见：7，出现 2 次，约 100.00%",
    ),
  )
  // 重掷、爆骰、优势劣势和混合运算都能模拟
  match @diceexpr.simulate(10, "4d6r1") {
    Ok(text) => assert_true(text.contains("4d6r1 模拟了 10 次"))
    Err(_) => fail("4d6r1 应该能模拟")
  }
  match @diceexpr.simulate(10, "3d6!") {
    Ok(text) => assert_true(text.contains("最小值"))
    Err(_) => fail("3d6! 应该能模拟")
  }
  match @diceexpr.simulate(10, "d20adv") {
    Ok(text) => assert_true(text.contains("d20adv 模拟了 10 次"))
    Err(_) => fail("d20adv 应该能模拟")
  }
  match @diceexpr.simulate(10, "(4d6kh3 + 2) * 2 - 1d4") {
    Ok(text) =>
      assert_true(text.contains("(4d6kh3 + 2) * 2 - 1d4 模拟了 10 次"))
    Err(_) => fail("混合运算应该能模拟")
  }
}

///|
/// 表达式后面用冒号写条件时，模拟会给出结果满足条件的比例。
test "批量模拟的条件比例" {
  assert_eq(
    @diceexpr.simulate(4, "2d1:>=2"),
    Ok(
      "2d1 模拟了 4 次：\n  平均值：2.00\n  最小值：2\n  最大值：2\n  最常见：2，出现 4 次，约 100.00%\n  结果 >=2 的比例：4 次，约 100.00%",
    ),
  )
  match @diceexpr.simulate(4, "2d1 : == 3") {
    Ok(text) =>
      assert_true(text.contains("结果 =3 的比例：0 次，约 0.00%"))
    Err(_) => fail("2d1 : == 3 应该能模拟")
  }
  // 成功计数的表达式本身就带比较符号，冒号后面才是条件
  match @diceexpr.simulate(20, "6d6>=4:>=3") {
    Ok(text) => assert_true(text.contains("结果 >=3 的比例"))
    Err(_) => fail("6d6>=4:>=3 应该能模拟")
  }
}

///|
/// 模拟次数或表达式写错时，返回对应的错误。
test "批量模拟的错误写法" {
  assert_true(@diceexpr.simulate(0, "2d6") is Err(BadTimes))
  assert_true(@diceexpr.simulate(-1, "2d6") is Err(BadTimes))
  assert_true(@diceexpr.simulate(100001, "2d6") is Err(TooManyTimes))
  assert_true(@diceexpr.simulate(10, "abc") is Err(BadExpr))
  assert_true(@diceexpr.simulate(10, "") is Err(BadExpr))
  assert_true(@diceexpr.simulate(10, "d20") is Err(BadExpr))
  assert_true(@diceexpr.simulate(10, "2d6:") is Err(BadCondition))
  assert_true(@diceexpr.simulate(10, "2d6:7") is Err(BadCondition))
  assert_true(@diceexpr.simulate(10, "2d6:>=7:>=8") is Err(BadCondition))
  assert_eq(@diceexpr.sim_max_times, 100000)
}

///|
/// 交互模式里输入 quit、exit 或 q 就退出，不分大小写。
test "交互模式的退出命令" {
  assert_true(@diceexpr.is_quit_command("quit"))
  assert_true(@diceexpr.is_quit_command(" EXIT "))
  assert_true(@diceexpr.is_quit_command("Q"))
  assert_false(@diceexpr.is_quit_command("2d6"))
  assert_false(@diceexpr.is_quit_command("quitter"))
  assert_false(@diceexpr.is_quit_command(""))
}

///|
/// 交互模式里的一行按空格拆开，引号里的空格不拆。
test "交互模式拆分一行" {
  assert_eq(@diceexpr.split_interactive_line("2d6"), ["2d6"])
  assert_eq(@diceexpr.split_interactive_line("  dist   2d6 "), ["dist", "2d6"])
  assert_eq(@diceexpr.split_interactive_line("(4d6kh3 + 2) * 2"), [
    "(4d6kh3", "+", "2)", "*", "2",
  ])
  assert_eq(@diceexpr.split_interactive_line("sim 1000 \"(4d6kh3 + 2) * 2\""), [
    "sim", "1000", "(4d6kh3 + 2) * 2",
  ])
  assert_eq(@diceexpr.split_interactive_line("dist '2d6 + 1'"), [
    "dist", "2d6 + 1",
  ])
  assert_eq(@diceexpr.split_interactive_line(""), [])
  assert_eq(@diceexpr.split_interactive_line("stats \"2d6:>=7\""), [
    "stats", "2d6:>=7",
  ])
}
