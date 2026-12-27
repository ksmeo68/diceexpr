// 混合运算的概率分布和统计。
// 以前 dist 和 stats 遇到混合运算会提示看不懂，现在可以算出精确的概率分布和统计。

///|
/// 混合运算的概率分布：加减乘除、括号、负数结果和除法只保留整数部分。
test "混合运算的概率分布" {
  assert_eq(
    @diceexpr.format_mixed_distribution("2d6+1d4"),
    Some(
      "2d6+1d4 的概率分布，一共 144 种掷法：\n  总和 3：1 种，约 0.6%\n  总和 4：3 种，约 2.0%\n  总和 5：6 种，约 4.1%\n  总和 6：10 种，约 6.9%\n  总和 7：14 种，约 9.7%\n  总和 8：18 种，约 12.5%\n  总和 9：20 种，约 13.8%\n  总和 10：20 种，约 13.8%\n  总和 11：18 种，约 12.5%\n  总和 12：14 种，约 9.7%\n  总和 13：10 种，约 6.9%\n  总和 14：6 种，约 4.1%\n  总和 15：3 种，约 2.0%\n  总和 16：1 种，约 0.6%",
    ),
  )
  // 带括号和保留的写法
  assert_true(
    text_has(
      @diceexpr.format_mixed_distribution("(4d6kh3 + 2) * 2"),
      "(4d6kh3 + 2) * 2 的概率分布，一共 1296 种掷法：\n  总和 10：1 种，约 0.0%",
    ),
  )
  // 结果可以是负数
  assert_true(
    text_has(
      @diceexpr.format_mixed_distribution("1d4-2d6"),
      "总和 -11：1 种，约 0.6%",
    ),
  )
  // 除法只保留整数部分，所以会出现总和 0
  assert_true(
    text_has(
      @diceexpr.format_mixed_distribution("2d6/1d4"),
      "2d6/1d4 的概率分布，一共 144 种掷法：\n  总和 0：4 种，约 2.7%",
    ),
  )
  // 带括号的单个骰子
  assert_true(
    text_has(
      @diceexpr.format_mixed_distribution("(2d6)"),
      "一共 36 种掷法",
    ),
  )
  // 只有一个骰子、没有运算和括号时，交给原来的写法
  assert_true(@diceexpr.distribution_mixed("2d6") is MixNot)
  // 写法不对，或者除以 0
  assert_eq(@diceexpr.format_mixed_distribution("2d6+"), None)
  assert_eq(@diceexpr.format_mixed_distribution("1d6+abc"), None)
  assert_eq(@diceexpr.format_mixed_distribution("2d6/0"), None)
  assert_true(@diceexpr.distribution_mixed("1d6/(1d4-2)") is MixNot)
}

///|
/// 混合运算的统计：平均值、最小值、最大值、最常见的结果和胜率。
test "混合运算的统计" {
  assert_eq(
    @diceexpr.format_stats("2d6+1d4"),
    Some(
      "2d6+1d4 的统计，一共 144 种掷法：\n  平均值：9.50\n  最小值：3\n  最大值：16\n  最常见：9，10，约 13.89%",
    ),
  )
  assert_eq(
    @diceexpr.format_stats("(2d6+1)"),
    Some(
      "(2d6+1) 的统计，一共 36 种掷法：\n  平均值：8.00\n  最小值：3\n  最大值：13\n  最常见：8，约 16.67%",
    ),
  )
  assert_eq(
    @diceexpr.format_stats("(4d6kh3 + 2) * 2:>=30"),
    Some(
      "(4d6kh3+2)*2 的统计，一共 1296 种掷法：\n  平均值：28.49\n  最小值：10\n  最大值：40\n  最常见：30，约 13.27%\n  结果 >=30 的概率（胜率）：632 种，约 48.77%",
    ),
  )
  assert_eq(
    @diceexpr.format_stats("1d4-2d6"),
    Some(
      "1d4-2d6 的统计，一共 144 种掷法：\n  平均值：-4.50\n  最小值：-11\n  最大值：2\n  最常见：-5，-4，约 13.89%",
    ),
  )
  // 成功次数判定和优势放进混合运算
  assert_true(
    text_has(@diceexpr.format_stats("(6d6>=4)*2"), "平均值：6.00"),
  )
  assert_true(
    text_has(@diceexpr.format_stats("d20adv+1d4"), "平均值：16.33"),
  )
}

///|
/// 放进混合运算的重掷和爆骰，也可以算概率分布和统计。
test "混合运算里的重掷和爆骰" {
  assert_eq(
    @diceexpr.format_mixed_distribution("1d2r1+1"),
    Some(
      "1d2r1+1 的概率分布，一共 4 种掷法：\n  总和 2：1 种，约 25.0%\n  总和 3：3 种，约 75.0%",
    ),
  )
  assert_true(
    text_has(
      @diceexpr.format_mixed_distribution("1d2!+1"),
      "1d2!+1 的概率分布：\n  总和 2：约 50.0%\n  总和 4：约 25.0%",
    ),
  )
  assert_true(
    text_has(
      @diceexpr.format_mixed_distribution("(4d6r1 + 2) * 2"),
      "(4d6r1 + 2) * 2 的概率分布，一共 1679616 种掷法：",
    ),
  )
  assert_true(
    text_has(@diceexpr.format_stats("(4d6r1 + 2) * 2"), "平均值：35.33"),
  )
  assert_true(text_has(@diceexpr.format_stats("3d6!+1d4"), "平均值：15.10"))
}

///|
/// 混合运算太大，或者某一步超出 32 位整数范围时，不算分布。
test "混合运算的分布太大或超出范围" {
  assert_true(@diceexpr.distribution_mixed("100d1000*2") is MixTooBig)
  assert_true(@diceexpr.distribution_mixed("(100d1000)+1d4") is MixTooBig)
  assert_true(@diceexpr.distribution_mixed("8d6kh3+1") is MixTooBig)
  assert_eq(@diceexpr.format_stats("100d1000*2"), None)
  // 只有一部分点数会超出范围，也不能给出错误的分布
  assert_true(@diceexpr.distribution_mixed("1d6*100000*4000") is MixOverflow)
  assert_eq(@diceexpr.format_mixed_distribution("1d6*100000*4000"), None)
  assert_eq(@diceexpr.format_stats("1d6*100000*4000"), None)
  assert_true(
    @diceexpr.distribution_mixed("100000*100000*100000") is MixOverflow,
  )
}
