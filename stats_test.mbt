///|
/// 统计会给出平均值、最小值、最大值和最常见的结果。
test "统计平均值" {
  assert_eq(
    @diceexpr.format_stats("2d6"),
    Some(
      "2d6 的统计，一共 36 种掷法：\n  平均值：7.00\n  最小值：2\n  最大值：12\n  最常见：7，约 16.67%",
    ),
  )
  // 一个 d6 的平均值是 3.5，每个点数一样常见
  assert_eq(
    @diceexpr.format_stats("1d6"),
    Some(
      "1d6 的统计，一共 6 种掷法：\n  平均值：3.50\n  最小值：1\n  最大值：6\n  最常见：1，2，3，4，5，6，约 16.67%",
    ),
  )
  // 修正值会改变平均值
  match @diceexpr.format_stats("2d6+3") {
    Some(text) => assert_true(text.contains("平均值：10.00"))
    None => fail("2d6+3 应该能统计")
  }
  // 保留最高 3 个的平均值
  match @diceexpr.format_stats("4d6kh3") {
    Some(text) => assert_true(text.contains("一共 1296 种掷法"))
    None => fail("4d6kh3 应该能统计")
  }
  // 成功计数统计的是成功个数
  match @diceexpr.format_stats("6d6>=4") {
    Some(text) => assert_true(text.contains("6d6>=4 的统计"))
    None => fail("6d6>=4 应该能统计")
  }
  // 优势的平均值比普通 d20 高
  match @diceexpr.format_stats("d20adv") {
    Some(text) => {
      assert_true(text.contains("一共 400 种掷法"))
      assert_true(text.contains("平均值：13.83"))
    }
    None => fail("d20adv 应该能统计")
  }
  match @diceexpr.format_stats("d20dis") {
    Some(text) => assert_true(text.contains("平均值：7.18"))
    None => fail("d20dis 应该能统计")
  }
}

///|
/// 冒号后面写条件时，统计会给出结果满足条件的概率，也就是胜率。
test "统计胜率" {
  // 2d6 总和大于等于 7 有 21 种，一共 36 种，约 58.33%
  match @diceexpr.format_stats("2d6:>=7") {
    Some(text) =>
      assert_true(
        text.contains("结果 >=7 的概率（胜率）：21 种，约 58.33%"),
      )
    None => fail("2d6:>=7 应该能统计")
  }
  match @diceexpr.format_stats("2d6:=7") {
    Some(text) =>
      assert_true(
        text.contains("结果 =7 的概率（胜率）：6 种，约 16.67%"),
      )
    None => fail("2d6:=7 应该能统计")
  }
  match @diceexpr.format_stats("2d6:==7") {
    Some(text) =>
      assert_true(
        text.contains("结果 =7 的概率（胜率）：6 种，约 16.67%"),
      )
    None => fail("2d6:==7 应该能统计")
  }
  match @diceexpr.format_stats("1d20:>20") {
    Some(text) =>
      assert_true(
        text.contains("结果 >20 的概率（胜率）：0 种，约 0.00%"),
      )
    None => fail("1d20:>20 应该能统计")
  }
  match @diceexpr.format_stats("1d20:<=20") {
    Some(text) =>
      assert_true(
        text.contains(
          "结果 <=20 的概率（胜率）：20 种，约 100.00%",
        ),
      )
    None => fail("1d20:<=20 应该能统计")
  }
  // 成功计数的胜率：6d6>=4 至少成功 3 个
  match @diceexpr.format_stats("6d6>=4:>=3") {
    Some(text) => assert_true(text.contains("结果 >=3 的概率（胜率）"))
    None => fail("6d6>=4:>=3 应该能统计")
  }
  // 空格不影响结果
  assert_eq(
    @diceexpr.format_stats(" 2d6 : >= 7 "),
    @diceexpr.format_stats("2d6:>=7"),
  )
}

///|
/// 写错的统计表达式，或者算不出分布的表达式，返回 None。
test "统计的错误写法" {
  assert_eq(@diceexpr.format_stats("2d6:"), None)
  assert_eq(@diceexpr.format_stats("2d6:7"), None)
  assert_eq(@diceexpr.format_stats("2d6:>=x"), None)
  assert_eq(@diceexpr.format_stats("2d6:>=7:>=8"), None)
  assert_eq(@diceexpr.format_stats(":>=7"), None)
  assert_eq(@diceexpr.format_stats("abc"), None)
  // 重掷和爆骰现在可以统计，太大的表达式仍然算不出
  assert_eq(@diceexpr.format_stats("2d6rr1!"), None)
  assert_eq(@diceexpr.format_stats("10d6!"), None)
}
