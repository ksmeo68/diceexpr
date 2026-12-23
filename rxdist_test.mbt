///|
/// 重掷的概率分布：2d6r1 每个骰子重掷一次 1，一共 6×6×6×6 = 1296 种掷法。
test "重掷的概率分布" {
  assert_eq(
    @diceexpr.format_reroll_explode_distribution("2d6r1"),
    Some(
      "2d6r1 的概率分布，一共 1296 种掷法：\n  总和 2：1 种，约 0.0%\n  总和 3：14 种，约 1.0%\n  总和 4：63 种，约 4.8%\n  总和 5：112 种，约 8.6%\n  总和 6：161 种，约 12.4%\n  总和 7：210 种，约 16.2%\n  总和 8：245 种，约 18.9%\n  总和 9：196 种，约 15.1%\n  总和 10：147 种，约 11.3%\n  总和 11：98 种，约 7.5%\n  总和 12：49 种，约 3.7%",
    ),
  )
}

///|
/// 重掷和 kh、kl、成功计数一起用时的概率分布。
test "重掷加保留和成功计数的概率分布" {
  assert_eq(
    @diceexpr.format_reroll_explode_distribution("4d6r1kh3"),
    Some(
      "4d6r1kh3 的概率分布，一共 1679616 种掷法：\n  总和 3：1 种，约 0.0%\n  总和 4：28 种，约 0.0%\n  总和 5：322 种，约 0.0%\n  总和 6：4389 种，约 0.2%\n  总和 7：14630 种，约 0.8%\n  总和 8：33446 种，约 1.9%\n  总和 9：65611 种，约 3.9%\n  总和 10：112994 种，约 6.7%\n  总和 11：164836 种，约 9.8%\n  总和 12：216335 种，约 12.8%\n  总和 13：250684 种，约 14.9%\n  总和 14：260680 种，约 15.5%\n  总和 15：232211 种，约 13.8%\n  总和 16：176302 种，约 10.4%\n  总和 17：104958 种，约 6.2%\n  总和 18：42189 种，约 2.5%",
    ),
  )
  assert_eq(
    @diceexpr.format_reroll_explode_distribution("4d6r1kl2"),
    Some(
      "4d6r1kl2 的概率分布，一共 1679616 种掷法：\n  总和 2：7491 种，约 0.4%\n  总和 3：83692 种，约 4.9%\n  总和 4：322077 种，约 19.1%\n  总和 5：381416 种，约 22.7%\n  总和 6：352947 种，约 21.0%\n  总和 7：251076 种，约 14.9%\n  总和 8：156065 种，约 9.2%\n  总和 9：76832 种，约 4.5%\n  总和 10：36015 种，约 2.1%\n  总和 11：9604 种，约 0.5%\n  总和 12：2401 种，约 0.1%",
    ),
  )
  assert_eq(
    @diceexpr.format_reroll_explode_distribution("4d6r1>=4"),
    Some(
      "4d6r1>=4 的成功个数分布，一共 20736 种掷法：\n  成功 0 个：625 种，约 3.0%\n  成功 1 个：3500 种，约 16.8%\n  成功 2 个：7350 种，约 35.4%\n  成功 3 个：6860 种，约 33.0%\n  成功 4 个：2401 种，约 11.5%",
    ),
  )
}

///|
/// 数一数一段文字里最长的一串连续数字有多少位，用来确认输出里没有很长的掷法数量。
fn longest_digit_run(text : String) -> Int32 {
  let mut best = 0
  let mut run = 0
  for c in text {
    if c >= '0' && c <= '9' {
      run = run + 1
      if run > best {
        best = run
      }
    } else {
      run = 0
    }
  }
  best
}

///|
/// 爆骰的概率分布：结果可以超过骰子面数，3d6! 最大可以到 1818。
/// 掷法数量太长时，不写掷法数量，只写百分比。
test "爆骰的概率分布" {
  match @diceexpr.format_reroll_explode_distribution("3d6!") {
    Some(text) => {
      assert_true(
        text.has_prefix("3d6! 的概率分布：\n  总和 3：约 0.4%\n"),
      )
      assert_true(text.contains("\n  总和 3：约 "))
      assert_true(text.has_suffix("\n  总和 1818：约 0.0%"))
      assert_true(longest_digit_run(text) <= 15)
    }
    None => fail("3d6! 应该能算出概率分布")
  }
  match @diceexpr.format_reroll_explode_distribution("1d6rr1!") {
    Some(text) => {
      assert_true(text.has_prefix("1d6rr1! 的概率分布：\n"))
      assert_true(text.contains("约 "))
      assert_true(longest_digit_run(text) <= 15)
    }
    None => fail("1d6rr1! 应该能算出概率分布")
  }
  // 掷法数量不长时，照样写出掷法数量
  match @diceexpr.format_reroll_explode_distribution("4d6r1") {
    Some(text) =>
      assert_true(
        text.has_prefix("4d6r1 的概率分布，一共 1679616 种掷法：\n"),
      )
    None => fail("4d6r1 应该能算出概率分布")
  }
}

///|
/// 重掷和爆骰的统计。
test "重掷和爆骰的统计" {
  assert_eq(
    @diceexpr.format_stats("4d6r1"),
    Some(
      "4d6r1 的统计，一共 1679616 种掷法：\n  平均值：15.67\n  最小值：4\n  最大值：24\n  最常见：16，约 12.97%",
    ),
  )
  assert_eq(
    @diceexpr.format_stats("3d6!"),
    Some(
      "3d6! 的统计：\n  平均值：12.60\n  最小值：3\n  最大值：1818\n  最常见：9，10，约 9.03%",
    ),
  )
}

///|
/// 重掷和爆骰的统计条件，包括和保留、成功计数一起用的写法。
test "重掷和爆骰的统计条件" {
  assert_eq(
    @diceexpr.format_stats("4d6r1:>=12"),
    Some(
      "4d6r1 的统计，一共 1679616 种掷法：\n  平均值：15.67\n  最小值：4\n  最大值：24\n  最常见：16，约 12.97%\n  结果 >=12 的概率（胜率）：1541834 种，约 91.80%",
    ),
  )
  assert_eq(
    @diceexpr.format_stats("4d6r1kh3:>=15"),
    Some(
      "4d6r1kh3 的统计，一共 1679616 种掷法：\n  平均值：13.27\n  最小值：3\n  最大值：18\n  最常见：14，约 15.52%\n  结果 >=15 的概率（胜率）：555660 种，约 33.08%",
    ),
  )
  assert_eq(
    @diceexpr.format_stats("4d6r1>=4:>=3"),
    Some(
      "4d6r1>=4 的统计，一共 20736 种掷法：\n  平均值：2.33\n  最小值：0\n  最大值：4\n  最常见：2，约 35.45%\n  结果 >=3 的概率（胜率）：9261 种，约 44.66%",
    ),
  )
  match @diceexpr.format_stats("3d6!kh2:>=10") {
    Some(text) =>
      assert_true(text.contains("结果 >=10 的概率（胜率）："))
    None => fail("3d6!kh2 应该能统计")
  }
}

///|
/// 太大的重掷和爆骰表达式，dist 和 stats 都算不出。
test "太大的重掷和爆骰表达式" {
  for
    e in [
      "2d6rr1!", "3d6rr1!", "4d6rr1!kh2", "3d6rr1!kl2", "1d20rr1!", "10d6!", "100d6!",
    ] {
    assert_true(@diceexpr.distribution_reroll_explode(e) is TooBig)
    assert_eq(@diceexpr.format_reroll_explode_distribution(e), None)
    assert_true(@diceexpr.reroll_explode_dist_output_too_big(e))
    assert_eq(@diceexpr.format_stats(e), None)
  }
  // 不是重掷或爆骰的表达式，不受影响
  assert_true(@diceexpr.distribution_reroll_explode("2d6") is NotRx)
  assert_false(@diceexpr.reroll_explode_dist_output_too_big("2d6"))
  assert_eq(@diceexpr.format_reroll_explode_distribution("2d6"), None)
}
