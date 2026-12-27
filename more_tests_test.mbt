// 补充测试：各个功能的边界情况和错误写法。
// 1 面骰每次都掷出 1，结果是固定的，适合精确检查。

///|
/// 检查一个可能失败的结果在指定范围里。
fn in_range(value : Int32?, low : Int32, high : Int32) -> Bool {
  match value {
    Some(n) => n >= low && n <= high
    None => false
  }
}

///|
/// 取出模拟结果的文字，失败时是空文字。
fn sim_text(r : Result[String, @diceexpr.SimError]) -> String {
  match r {
    Ok(t) => t
    Err(_) => ""
  }
}

///|
/// 检查一段可能失败的文字里包含指定内容。
fn has_text(text : String, part : String) -> Bool {
  text.contains(part)
}

///|
/// 检查一段可能失败的文字里包含指定内容。
fn text_has(text : String?, part : String) -> Bool {
  match text {
    Some(t) => t.contains(part)
    None => false
  }
}

///|
/// 普通骰子：个数和面数的上下限。
test "普通骰子的个数和面数上限" {
  assert_eq(@diceexpr.parse_ndm("1d1"), Some((1, 1)))
  assert_eq(@diceexpr.parse_ndm("100d1000"), Some((100, 1000)))
  assert_eq(@diceexpr.parse_ndm("101d1"), None)
  assert_eq(@diceexpr.parse_ndm("1d1001"), None)
  assert_eq(@diceexpr.parse_ndm("101d1001"), None)
  for _ in 0..<5 {
    assert_true(in_range(@diceexpr.roll_ndm("100d1000"), 100, 100000))
    assert_true(in_range(@diceexpr.roll_ndm("1d1000"), 1, 1000))
  }
  assert_eq(@diceexpr.roll_ndm("101d6"), None)
  assert_eq(@diceexpr.roll_ndm("1d1001"), None)
}

///|
/// 普通骰子：不是数字、负数、小数和多余的字母都读不懂。
test "普通骰子的错误写法" {
  for
    bad in [
      "2d6d6", "d", "dd", "2dd6", "-2d6", "2d-6", "2.5d6", "2d6.0", "2d6d", "二d6",
      "2 d 6", "2d6+3", "4d6kh3",
    ] {
    assert_eq(@diceexpr.parse_ndm(bad), None)
  }
  assert_eq(@diceexpr.roll_ndm(""), None)
  assert_eq(@diceexpr.roll_ndm("2d6 "), None)
}

///|
/// 修正值的上限是 100000，0 也可以。
test "修正值的边界" {
  assert_eq(@diceexpr.parse_ndm_mod("2d6+100000"), Some((2, 6, 100000)))
  assert_eq(@diceexpr.parse_ndm_mod("2d6-100000"), Some((2, 6, -100000)))
  assert_eq(@diceexpr.parse_ndm_mod("2d6+100001"), None)
  assert_eq(@diceexpr.parse_ndm_mod("2d6-100001"), None)
  // 修正值写成 0 时不算有效的修正值
  assert_eq(@diceexpr.parse_ndm_mod("1d1+0"), None)
  assert_eq(@diceexpr.parse_ndm_mod("1d1-0"), None)
  assert_eq(@diceexpr.roll_ndm_mod("1d1+0"), None)
  assert_eq(@diceexpr.roll_ndm_mod("3d1+100000"), Some(100003))
  assert_eq(@diceexpr.roll_ndm_mod("3d1-100000"), Some(-99997))
  assert_eq(@diceexpr.roll_ndm_mod("1d1-5"), Some(-4))
}

///|
/// 修正值写错、写两次或者骰子部分超过上限时读不懂。
test "修正值的错误写法" {
  for
    bad in [
      "+2d6", "2d6++3", "2d6--3", "2d6+3+1", "2d6-1+2", "2d6 + 3", "2d6+3.5", "101d6+1",
      "2d1001-1", "0d6+1", "2d0-1",
    ] {
    assert_eq(@diceexpr.parse_ndm_mod(bad), None)
  }
}

///|
/// 保留：保留 1 个、保留全部、骰子个数到上限都可以。
test "保留的边界" {
  assert_eq(@diceexpr.parse_ndm_keep("1d6kh1"), Some((1, 6, 1, true)))
  assert_eq(@diceexpr.parse_ndm_keep("1d6kl1"), Some((1, 6, 1, false)))
  assert_eq(@diceexpr.parse_ndm_keep("100d6kh100"), Some((100, 6, 100, true)))
  assert_eq(@diceexpr.parse_ndm_keep("100d6kl1"), Some((100, 6, 1, false)))
  assert_eq(@diceexpr.parse_ndm_keep("100d6kh101"), None)
  assert_eq(@diceexpr.parse_ndm_keep("101d6kh3"), None)
  assert_eq(@diceexpr.parse_ndm_keep("4d1001kh3"), None)
  assert_eq(@diceexpr.roll_ndm_keep("5d1kh2"), Some(2))
  assert_eq(@diceexpr.roll_ndm_keep("5d1kl2"), Some(2))
  assert_eq(@diceexpr.roll_ndm_keep("1d1kh1"), Some(1))
  assert_eq(@diceexpr.roll_ndm_keep("4d1kh4"), Some(4))
}

///|
/// 保留的错误写法：保留 0 个、kh 和 kl 写两次、写错字母。
test "保留的错误写法" {
  for
    bad in [
      "4d6kh0", "4d6kh3kl1", "4d6kl1kh3", "4d6k3", "4d6kx3", "4d6kh3+1", "4d6 kh3",
      "4D6KH3", "kh3", "4d6kl",
    ] {
    assert_eq(@diceexpr.parse_ndm_keep(bad), None)
    assert_eq(@diceexpr.roll_ndm_keep(bad), None)
  }
}

///|
/// 解释掷骰过程：1 面骰的说明文字是固定的。
test "解释 1 面骰的过程" {
  assert_eq(@diceexpr.explain("2d1"), Some("2d1：掷出 1, 1；总和 2"))
  assert_eq(
    @diceexpr.explain("2d1+3"),
    Some("2d1+3：掷出 1, 1；修正 +3；总和 5"),
  )
  assert_eq(
    @diceexpr.explain("3d1-1"),
    Some("3d1-1：掷出 1, 1, 1；修正 -1；总和 2"),
  )
  assert_eq(
    @diceexpr.explain("3d1kh2"),
    Some(
      "3d1kh2：掷出 1, 1, 1；保留最高 2 个，留下 1, 1，丢掉 1；总和 2",
    ),
  )
  assert_eq(
    @diceexpr.explain("3d1kl1"),
    Some(
      "3d1kl1：掷出 1, 1, 1；保留最低 1 个，留下 1，丢掉 1, 1；总和 1",
    ),
  )
  assert_eq(@diceexpr.explain("4d6kh5"), None)
  assert_eq(@diceexpr.explain("6d6>=4"), None)
}

///|
/// 括号和混合运算：只有整数也能算，乘除优先，除法保留整数部分。
test "括号和混合运算的整数计算" {
  assert_eq(@diceexpr.eval_expr("42"), Some(42))
  assert_eq(@diceexpr.eval_expr("((3))"), Some(3))
  assert_eq(@diceexpr.eval_expr("2*(3+(4-1))"), Some(12))
  assert_eq(@diceexpr.eval_expr("100/7"), Some(14))
  assert_eq(@diceexpr.eval_expr("2*3*4"), Some(24))
  assert_eq(@diceexpr.eval_expr("100/10/2"), Some(5))
  assert_eq(@diceexpr.eval_expr("1-2-3-4"), Some(-8))
  assert_eq(@diceexpr.eval_expr("2+3*4/2-1"), Some(7))
  assert_eq(@diceexpr.eval_expr("\t1 + 2\t"), Some(3))
}

///|
/// 前面的正负号：可以写在数字、骰子或括号前面，也可以连着写几个。
test "混合运算里的正负号" {
  assert_eq(@diceexpr.eval_expr("+5"), Some(5))
  assert_eq(@diceexpr.eval_expr("--3"), Some(3))
  assert_eq(@diceexpr.eval_expr("---3"), Some(-3))
  assert_eq(@diceexpr.eval_expr("-1d1"), Some(-1))
  assert_eq(@diceexpr.eval_expr("2*-3"), Some(-6))
  assert_eq(@diceexpr.eval_expr("2d1--1"), Some(3))
  assert_eq(@diceexpr.eval_expr("1d1/-1"), Some(-1))
  assert_eq(@diceexpr.eval_expr("-(2d1+1)"), Some(-3))
  assert_eq(@diceexpr.eval_expr("- 1d1 * -2"), Some(2))
}

///|
/// 混合运算里可以放各种骰子写法，1 面骰的结果可以精确检查。
test "混合运算里的各种骰子" {
  assert_eq(@diceexpr.eval_expr("2d1-1+3d1"), Some(4))
  assert_eq(@diceexpr.eval_expr("4d1kh2 * 3"), Some(6))
  assert_eq(@diceexpr.eval_expr("4d1kl1 + 4d1kh4"), Some(5))
  assert_eq(@diceexpr.eval_expr("6d1/2d1"), Some(3))
  assert_eq(@diceexpr.eval_expr("(2d1 + 3d1) / 5d1"), Some(1))
  assert_eq(@diceexpr.eval_expr("2D1 + 3D1"), Some(5))
  assert_eq(@diceexpr.eval_expr("4D1KH2 + 1"), Some(3))
  for _ in 0..<30 {
    assert_true(in_range(@diceexpr.eval_expr("2d6 * 2d6"), 4, 144))
    assert_true(in_range(@diceexpr.eval_expr("(4d6kl1 + 1d4) * 2"), 4, 20))
  }
}

///|
/// 混合运算的错误写法：括号不配对、运算符连写、除以 0、两个部分挨着写。
test "混合运算的错误写法" {
  for
    bad in [
      ")", "(", "(()", "())", "1+*2", "*2", "2*", "/2", "1/2/", "3(2)", "(2)3", "(2)(3)",
      "1 2", "1//2", "2d6+3d", "d6", "2d", "(1+2", "1+2)", "-(", "1d6/0", "1d6/(1-1)",
      "0/0", "2d6 kh3", "1d6 % 2", "1d6 ^ 2",
    ] {
    assert_eq(@diceexpr.eval_expr(bad), None)
  }
}

///|
/// 混合运算里的骰子也受个数和面数上限限制。
test "混合运算里的骰子上限" {
  assert_true(in_range(@diceexpr.eval_expr("100d1000 + 0"), 100, 100000))
  assert_eq(@diceexpr.eval_expr("101d6 + 1"), None)
  assert_eq(@diceexpr.eval_expr("1d1001 * 2"), None)
  assert_eq(@diceexpr.eval_expr("100001 + 1"), None)
  assert_eq(@diceexpr.eval_expr("1 + 100001"), None)
  assert_eq(@diceexpr.eval_expr("4d6kh5 + 1"), None)
  assert_eq(@diceexpr.eval_expr("100000"), Some(100000))
}

///|
/// 括号最多套 32 层左右，太深时算不出结果，也不会出错。
test "括号太深时算不出结果" {
  let mut shallow = ""
  for _ in 0..<20 {
    shallow = shallow + "("
  }
  shallow = shallow + "1d1"
  for _ in 0..<20 {
    shallow = shallow + ")"
  }
  assert_eq(@diceexpr.eval_expr(shallow), Some(1))
  let mut deep = ""
  for _ in 0..<40 {
    deep = deep + "("
  }
  deep = deep + "1d1"
  for _ in 0..<40 {
    deep = deep + ")"
  }
  assert_eq(@diceexpr.eval_expr(deep), None)
  let mut minuses = ""
  for _ in 0..<40 {
    minuses = minuses + "-"
  }
  assert_eq(@diceexpr.eval_expr(minuses + "1d1"), None)
}

///|
/// 成功计数：目标点数的边界，以及一定成功或一定失败的条件。
test "成功计数的边界" {
  assert_eq(@diceexpr.parse_success("6d6>=100000"), Some(("6d6", ">=", 100000)))
  assert_eq(@diceexpr.parse_success("6d6>=100001"), None)
  assert_eq(@diceexpr.roll_success("6d6>=100000"), Some(0))
  assert_eq(@diceexpr.roll_success("100d1=1"), Some(100))
  assert_eq(@diceexpr.roll_success("1d1>=1"), Some(1))
  assert_eq(@diceexpr.roll_success("1d1<1"), Some(0))
  assert_eq(@diceexpr.roll_success("4d1kh0>=1"), None)
  assert_eq(@diceexpr.roll_success("4d1kh4>=1"), Some(4))
  assert_eq(@diceexpr.roll_success("4d1kl2<=1"), Some(2))
  assert_eq(@diceexpr.roll_success("4d1kl2>1"), Some(0))
}

///|
/// 成功计数的说明：1 面骰的说明文字是固定的。
test "成功计数说明的固定文字" {
  assert_true(text_has(@diceexpr.explain_success("3d1>=1"), "成功 3 个"))
  assert_true(text_has(@diceexpr.explain_success("3d1<1"), "成功 0 个"))
  assert_true(
    text_has(@diceexpr.explain_success("4d1kl2<=1"), "保留最低 2 个"),
  )
  assert_eq(@diceexpr.explain_success("abc"), None)
  assert_eq(@diceexpr.explain_success("4d6kh5>=4"), None)
}

///|
/// 成功个数的分布：各种比较方式，以及掷法太多时不算。
test "成功个数分布的更多情况" {
  assert_eq(
    @diceexpr.distribution_success("2d6>4"),
    Some([(0, 16), (1, 16), (2, 4)]),
  )
  assert_eq(
    @diceexpr.distribution_success("2d2<2"),
    Some([(0, 1), (1, 2), (2, 1)]),
  )
  assert_eq(@diceexpr.distribution_success("1d1>=1"), Some([(1, 1)]))
  assert_eq(@diceexpr.distribution_success("21d2>=1"), None)
  assert_eq(@diceexpr.distribution_success("101d6>=4"), None)
  assert_eq(@diceexpr.distribution_success("2d1001>=4"), None)
  assert_eq(
    @diceexpr.format_success_distribution("1d1>=1"),
    Some(
      "1d1>=1 的成功个数分布，一共 1 种掷法：\n  成功 1 个：1 种，约 100.0%",
    ),
  )
  assert_eq(@diceexpr.format_success_distribution("100d6>=4"), None)
}

///|
/// 重掷：只重掷一次时，结果仍在骰子范围内；重掷条件的各种比较方式。
test "重掷的更多情况" {
  assert_eq(@diceexpr.roll_reroll_explode("1d1ro1"), Some(1))
  assert_eq(@diceexpr.roll_reroll_explode("5d1r>=1"), Some(5))
  assert_eq(@diceexpr.roll_reroll_explode("5d1r>1"), Some(5))
  assert_eq(@diceexpr.roll_reroll_explode("5d1r<1"), Some(5))
  assert_eq(@diceexpr.roll_reroll_explode("5d1ro==1"), Some(5))
  assert_true(@diceexpr.is_reroll_explode("1d1r0"))
  assert_eq(@diceexpr.roll_reroll_explode("3d1r0"), Some(3))
  for _ in 0..<100 {
    assert_true(in_range(@diceexpr.roll_reroll_explode("4d6ro1"), 4, 24))
    assert_true(in_range(@diceexpr.roll_reroll_explode("4d6r>4"), 4, 24))
  }
}

///|
/// 一直重掷有 100 次上限，说明里会写出达到上限。
test "一直重掷的上限" {
  assert_eq(@diceexpr.roll_reroll_explode("1d1rr1"), Some(1))
  assert_eq(@diceexpr.roll_reroll_explode("3d1rr<=1"), Some(3))
  assert_true(
    text_has(@diceexpr.explain_reroll_explode("2d1rr1"), "达到上限 100 次"),
  )
  assert_true(
    text_has(
      @diceexpr.explain_reroll_explode("2d1rr>=1"),
      "一直重掷满足 >=1 的骰子",
    ),
  )
  // 条件不会一直满足时，说明里没有达到上限
  match @diceexpr.explain_reroll_explode("2d1rr2") {
    Some(text) => assert_false(text.contains("达到上限"))
    None => fail("2d1rr2 应该能解释出来")
  }
}

///|
/// 爆骰：默认掷出最大点数时爆，也可以写别的条件。
test "爆骰的更多情况" {
  assert_eq(@diceexpr.roll_reroll_explode("1d1!>=1"), Some(101))
  assert_eq(@diceexpr.roll_reroll_explode("1d1!=1"), Some(101))
  assert_eq(@diceexpr.roll_reroll_explode("1d1!<=1"), Some(101))
  assert_eq(@diceexpr.roll_reroll_explode("1d1!<1"), Some(1))
  assert_eq(@diceexpr.roll_reroll_explode("1d1!>1"), Some(1))
  assert_eq(@diceexpr.roll_reroll_explode("100d1!2"), Some(100))
  assert_true(text_has(@diceexpr.explain_reroll_explode("1d1!"), "=101"))
  assert_true(
    text_has(@diceexpr.explain_reroll_explode("1d1!"), "达到上限 100 次"),
  )
}

///|
/// 重掷和爆骰的上限：骰子个数 100、面数 1000、条件数字 100000。
test "重掷和爆骰的数字上限" {
  assert_true(@diceexpr.is_reroll_explode("100d1000r1"))
  assert_true(@diceexpr.is_reroll_explode("1d6r100000"))
  assert_false(@diceexpr.is_reroll_explode("101d6r1"))
  assert_false(@diceexpr.is_reroll_explode("1d1001!"))
  assert_false(@diceexpr.is_reroll_explode("1d6!100001"))
  assert_false(@diceexpr.is_reroll_explode("1d6rr100001"))
  assert_eq(@diceexpr.roll_reroll_explode("101d6!"), None)
  assert_eq(@diceexpr.roll_reroll_explode("2d1001r1"), None)
}

///|
/// 重掷、爆骰、保留和成功计数一起用时的边界。
test "重掷爆骰配合保留和成功计数的边界" {
  assert_eq(@diceexpr.roll_reroll_explode("3d1!kh3"), Some(303))
  assert_eq(@diceexpr.roll_reroll_explode("3d1!kl3"), Some(303))
  assert_eq(@diceexpr.roll_reroll_explode("3d1!kh4"), None)
  assert_eq(@diceexpr.roll_reroll_explode("3d1r1kl1>=1"), Some(1))
  assert_eq(@diceexpr.roll_reroll_explode("3d1rr1kl1<1"), Some(0))
  assert_eq(@diceexpr.roll_reroll_explode("3d1!kh2<=101"), Some(2))
  assert_true(
    text_has(@diceexpr.explain_reroll_explode("3d1!kl1"), "保留最低 1 个"),
  )
}

///|
/// 优势和劣势：骰子个数和面数的上限，以及修正值。
test "优势和劣势的上限" {
  assert_true(@diceexpr.is_advantage("100d1000adv"))
  assert_true(@diceexpr.is_advantage("d1dis"))
  assert_false(@diceexpr.is_advantage("101d6adv"))
  assert_false(@diceexpr.is_advantage("d1001dis"))
  assert_true(@diceexpr.is_advantage("d20adv+100000"))
  assert_false(@diceexpr.is_advantage("d20adv+100001"))
  assert_false(@diceexpr.is_advantage("d20adv-100001"))
  assert_eq(@diceexpr.roll_advantage("d1adv+100000"), Some(100001))
  assert_eq(@diceexpr.roll_advantage("2d1dis-5"), Some(-3))
  assert_eq(@diceexpr.roll_advantage("101d6adv"), None)
  assert_eq(@diceexpr.roll_advantage("d1001dis"), None)
}

///|
/// 优势和劣势的错误写法。
test "优势和劣势的错误写法" {
  for
    bad in [
      "d20advdis", "d20advadv", "d20ad", "d20di", "d20adv-", "d20adv+", "d20adv 1",
      "d20adv*2", "adv", "d20advkh1", "-1d20adv", "d20adv+1d1", "1d20adv>=3",
    ] {
    assert_false(@diceexpr.is_advantage(bad))
    assert_eq(@diceexpr.roll_advantage(bad), None)
  }
}

///|
/// 优势和劣势在合理范围里，修正值会整体移动。
test "优势和劣势结果在合理范围" {
  for _ in 0..<200 {
    assert_true(in_range(@diceexpr.roll_advantage("d20adv"), 1, 20))
    assert_true(in_range(@diceexpr.roll_advantage("d20dis"), 1, 20))
    assert_true(in_range(@diceexpr.roll_advantage("2d6adv+3"), 5, 15))
    assert_true(in_range(@diceexpr.roll_advantage("2d6dis-1"), 1, 11))
    assert_true(in_range(@diceexpr.eval_expr("d20adv + d20dis"), 2, 40))
  }
}

///|
/// 优势和劣势的分布：带修正值、多个骰子，以及掷法太多时不算。
test "优势和劣势分布的更多情况" {
  assert_eq(
    @diceexpr.distribution_advantage("d2dis-1"),
    Some([(0L, 3L), (1L, 1L)]),
  )
  assert_eq(@diceexpr.distribution_advantage("2d1adv"), Some([(2L, 1L)]))
  match @diceexpr.distribution_advantage("2d6adv") {
    Some(rows) => {
      let mut total = 0L
      for row in rows {
        let (_, ways) = row
        total = total + ways
      }
      assert_eq(total, 1296L)
      assert_eq(rows[0], (2L, 1L))
    }
    None => fail("2d6adv 应该能算出分布")
  }
  assert_eq(@diceexpr.distribution_advantage("10d6adv"), None)
  assert_eq(@diceexpr.distribution_advantage("d20"), None)
  assert_eq(@diceexpr.format_advantage_distribution("10d6adv"), None)
  assert_eq(@diceexpr.format_advantage_distribution("abc"), None)
  assert_true(
    text_has(
      @diceexpr.format_advantage_distribution("2d1dis"),
      "一共 1 种掷法",
    ),
  )
}

///|
/// 统计：1 面骰和带负修正值的统计文字是固定的。
test "统计的固定文字" {
  assert_eq(
    @diceexpr.format_stats("1d1"),
    Some(
      "1d1 的统计，一共 1 种掷法：\n  平均值：1.00\n  最小值：1\n  最大值：1\n  最常见：1，约 100.00%",
    ),
  )
  assert_true(text_has(@diceexpr.format_stats("2d6-5"), "平均值：2.00"))
  assert_true(text_has(@diceexpr.format_stats("2d6-5"), "最小值：-3"))
  assert_true(text_has(@diceexpr.format_stats("4d6kl1"), "最小值：1"))
}

///|
/// 统计的胜率：条件里的目标数值可以是负数，各种比较方式都能用。
test "统计胜率的更多条件" {
  assert_true(
    text_has(
      @diceexpr.format_stats("2d6-5:<-1"),
      "结果 <-1 的概率（胜率）：3 种，约 8.33%",
    ),
  )
  assert_true(
    text_has(
      @diceexpr.format_stats("2d6:>7"),
      "结果 >7 的概率（胜率）：15 种",
    ),
  )
  assert_true(
    text_has(
      @diceexpr.format_stats("2d6:<=7"),
      "结果 <=7 的概率（胜率）：21 种",
    ),
  )
  assert_true(
    text_has(
      @diceexpr.format_stats("2d6:<2"),
      "结果 <2 的概率（胜率）：0 种，约 0.00%",
    ),
  )
  assert_true(
    text_has(@diceexpr.format_stats("d20adv:>=20"), "39 种，约 9.75%"),
  )
  assert_true(text_has(@diceexpr.format_stats("2d6:>=100000"), "约 0.00%"))
}

///|
/// 统计的错误写法：条件里的数字太大、缺数字、多个负号，或者掷法太多。
test "统计错误写法的更多情况" {
  for
    bad in [
      "", "   ", "2d6:>=", "2d6:>=--1", "2d6:=>7", "2d6:<>=7", "2d6:>=100001", "2d6:>=7.5",
      "101d6", "8d6kh3", "100d6>=4", "10d6adv",
    ] {
    assert_eq(@diceexpr.format_stats(bad), None)
  }
}

///|
/// 概率分布：1 面骰、修正值到上限，以及保留的掷法太多时不算。
test "概率分布的边界" {
  assert_eq(@diceexpr.distribution("1d1"), Some([(1, 1)]))
  assert_eq(@diceexpr.distribution_ndm("1d1"), Some([0, 1]))
  assert_eq(@diceexpr.distribution("1d1+100000"), Some([(100001, 1)]))
  assert_eq(@diceexpr.distribution("1d1-1"), Some([(0, 1)]))
  assert_eq(@diceexpr.distribution("1d1+100001"), None)
  assert_eq(@diceexpr.distribution("7d6kh3") is Some(_), true)
  assert_eq(@diceexpr.distribution("8d6kh3"), None)
  assert_eq(@diceexpr.distribution("3d100kl1") is Some(_), true)
  assert_eq(@diceexpr.distribution("4d100kl1"), None)
  assert_eq(@diceexpr.distribution("101d6"), None)
  assert_eq(@diceexpr.distribution("2d1001"), None)
  assert_eq(@diceexpr.format_distribution("8d6kh3"), None)
}

///|
/// 概率分布文字：每种总和的百分比保留一位小数。
test "概率分布文字的更多情况" {
  assert_eq(
    @diceexpr.format_distribution("1d1"),
    Some(
      "1d1 的概率分布，一共 1 种掷法：\n  总和 1：1 种，约 100.0%",
    ),
  )
  assert_true(
    text_has(@diceexpr.format_distribution("2d6-1"), "总和 1：1 种"),
  )
  assert_true(
    text_has(@diceexpr.format_distribution("4d6kh3"), "一共 1296 种掷法"),
  )
  assert_eq(@diceexpr.format_distribution("2d6+"), None)
  assert_eq(@diceexpr.distribution_ndm("2d6+3"), None)
}

///|
/// roll_once 能掷各种写法，看不懂时返回 None。
test "roll_once 掷各种写法" {
  assert_eq(@diceexpr.roll_once("2d1"), Some(2))
  assert_eq(@diceexpr.roll_once("2d1+3"), Some(5))
  assert_eq(@diceexpr.roll_once("3d1kh2"), Some(2))
  assert_eq(@diceexpr.roll_once("3d1>=1"), Some(3))
  assert_eq(@diceexpr.roll_once("2d1!"), Some(202))
  assert_eq(@diceexpr.roll_once("2d1r1"), Some(2))
  assert_eq(@diceexpr.roll_once("d1adv"), Some(1))
  assert_eq(@diceexpr.roll_once("(2d1 + 1) * 2"), Some(6))
  assert_eq(@diceexpr.roll_once("abc"), None)
  assert_eq(@diceexpr.roll_once("d20"), None)
  assert_eq(@diceexpr.roll_once(""), None)
}

///|
/// 模拟次数：边界值 1 和 100000，以及前后的空格和 Tab。
test "模拟次数的边界" {
  assert_eq(@diceexpr.parse_sim_times("1"), Some(1))
  assert_eq(@diceexpr.parse_sim_times("100000"), Some(100000))
  assert_eq(@diceexpr.parse_sim_times("100001"), Some(100001))
  assert_eq(@diceexpr.parse_sim_times("\t7\t"), Some(7))
  assert_eq(@diceexpr.parse_sim_times("007"), Some(7))
  assert_eq(@diceexpr.parse_sim_times("+5"), None)
  assert_eq(@diceexpr.parse_sim_times("1 000"), None)
  assert_eq(@diceexpr.parse_sim_times("   "), None)
  assert_eq(@diceexpr.parse_sim_times("999999999"), Some(999999999))
  assert_true(@diceexpr.simulate(1, "2d1") is Ok(_))
  assert_true(@diceexpr.simulate(100000, "1d1") is Ok(_))
  assert_true(@diceexpr.simulate(100001, "1d1") is Err(TooManyTimes))
}

///|
/// 批量模拟：只模拟 1 次，以及成功计数、保留和带负修正值的表达式。
test "批量模拟的更多表达式" {
  assert_eq(
    @diceexpr.simulate(1, "1d1"),
    Ok(
      "1d1 模拟了 1 次：\n  平均值：1.00\n  最小值：1\n  最大值：1\n  最常见：1，出现 1 次，约 100.00%",
    ),
  )
  assert_true(
    has_text(sim_text(@diceexpr.simulate(5, "4d1kh3")), "平均值：3.00"),
  )
  assert_true(
    has_text(sim_text(@diceexpr.simulate(5, "4d1>=1")), "平均值：4.00"),
  )
  assert_true(
    has_text(sim_text(@diceexpr.simulate(5, "2d1-5")), "平均值：-3.00"),
  )
  assert_true(
    has_text(sim_text(@diceexpr.simulate(5, "3d1!")), "平均值：303.00"),
  )
  assert_true(
    has_text(
      sim_text(@diceexpr.simulate(5, " 2d1 + 1 ")),
      "2d1 + 1 模拟了 5 次",
    ),
  )
}

///|
/// 批量模拟的条件：负数条件、各种比较方式，以及错误的条件和表达式。
test "批量模拟条件和错误的更多情况" {
  assert_true(
    has_text(
      sim_text(@diceexpr.simulate(4, "2d1-5:<-2")),
      "结果 <-2 的比例：4 次，约 100.00%",
    ),
  )
  assert_true(
    has_text(
      sim_text(@diceexpr.simulate(4, "2d1:>1")),
      "结果 >1 的比例：4 次",
    ),
  )
  assert_true(@diceexpr.simulate(10, "2d6:=>7") is Err(BadCondition))
  assert_true(@diceexpr.simulate(10, "2d6:>=100001") is Err(BadCondition))
  assert_true(@diceexpr.simulate(10, ":>=7") is Err(BadExpr))
  assert_true(@diceexpr.simulate(10, "101d6") is Err(BadExpr))
  assert_true(@diceexpr.simulate(10, "1/0") is Err(BadExpr))
  assert_true(@diceexpr.simulate(10, "(2d6") is Err(BadExpr))
  assert_true(@diceexpr.simulate(10, "4d6kh5") is Err(BadExpr))
}

///|
/// 交互模式的退出命令：前后空格、大小写和 Tab。
test "交互模式退出命令的更多写法" {
  assert_true(@diceexpr.is_quit_command("Quit"))
  assert_true(@diceexpr.is_quit_command("\tquit\t"))
  assert_true(@diceexpr.is_quit_command("  Exit"))
  assert_true(@diceexpr.is_quit_command("q "))
  assert_false(@diceexpr.is_quit_command("quit now"))
  assert_false(@diceexpr.is_quit_command("退出"))
  assert_false(@diceexpr.is_quit_command("   "))
  assert_false(@diceexpr.is_quit_command("qq"))
}

///|
/// 交互模式拆分一行：中文引号、Tab、没关上的引号和空引号。
test "交互模式拆分一行的更多写法" {
  assert_eq(@diceexpr.split_interactive_line("sim 5 “2d1 + 1”"), [
    "sim", "5", "2d1 + 1",
  ])
  assert_eq(@diceexpr.split_interactive_line("dist 「2d6 + 1」"), [
    "dist", "2d6 + 1",
  ])
  assert_eq(@diceexpr.split_interactive_line("dist\t2d6"), ["dist", "2d6"])
  assert_eq(@diceexpr.split_interactive_line("\"abc"), ["abc"])
  assert_eq(@diceexpr.split_interactive_line("sim 5 \"\""), ["sim", "5", ""])
  assert_eq(@diceexpr.split_interactive_line("   "), [])
  assert_eq(@diceexpr.split_interactive_line("stats 2d6:>=7"), [
    "stats", "2d6:>=7",
  ])
}

///|
/// 修正值和保留的分布：总和整体移动，掷法数量不变。
test "带修正值的分布更多情况" {
  assert_eq(
    @diceexpr.distribution("1d6-6"),
    Some([(-5, 1), (-4, 1), (-3, 1), (-2, 1), (-1, 1), (0, 1)]),
  )
  assert_eq(@diceexpr.distribution("2d1+2"), Some([(4, 1)]))
  assert_eq(@diceexpr.distribution("3d1kh3"), Some([(3, 1)]))
  assert_eq(@diceexpr.distribution("3d1kl3"), Some([(3, 1)]))
  assert_eq(@diceexpr.distribution("3d1kh0"), None)
}

///|
/// 大写字母和空格：混合运算、重掷、优势劣势都能接受。
test "大写和空格的更多写法" {
  assert_eq(@diceexpr.eval_expr("2D1R1 + 1D1!"), Some(103))
  assert_eq(@diceexpr.eval_expr(" D1 ADV + D1 DIS "), Some(2))
  assert_eq(@diceexpr.eval_expr("3D1 RR1"), Some(3))
  assert_eq(@diceexpr.roll_reroll_explode(" 3 D1 ! "), Some(303))
  assert_eq(@diceexpr.roll_advantage(" 2 D1 DIS "), Some(2))
  assert_eq(@diceexpr.roll_success(" 3 D1 >= 1 "), Some(3))
}

///|
/// 统计和模拟都支持优势劣势、保留最低和成功计数。
test "统计和模拟支持的写法" {
  assert_true(
    text_has(@diceexpr.format_stats("4d6kl1"), "一共 1296 种掷法"),
  )
  assert_true(text_has(@diceexpr.format_stats("2d6>=5"), "一共 36 种掷法"))
  assert_true(text_has(@diceexpr.format_stats("d2dis"), "平均值：1.25"))
  assert_true(text_has(@diceexpr.format_stats("d2adv"), "平均值：1.75"))
  assert_true(
    has_text(sim_text(@diceexpr.simulate(3, "d1dis")), "平均值：1.00"),
  )
  assert_true(
    has_text(sim_text(@diceexpr.simulate(3, "3d1kl1")), "平均值：1.00"),
  )
  assert_true(
    has_text(sim_text(@diceexpr.simulate(3, "2d1rr1")), "平均值：2.00"),
  )
}

///|
/// 错误写法在各个入口都会被拒绝，不会出错。
test "各个入口都拒绝错误写法" {
  for bad in ["", "abc", "101d6", "2d1001", "1/0", "(2d6", "4d6kh5", "2d6+"] {
    assert_eq(@diceexpr.eval_expr(bad), None)
    assert_eq(@diceexpr.roll_once(bad), None)
    assert_true(@diceexpr.simulate(2, bad) is Err(BadExpr))
  }
  for bad in ["abc", "101d6", "4d6kh5"] {
    assert_eq(@diceexpr.explain(bad), None)
    assert_eq(@diceexpr.distribution(bad), None)
    assert_eq(@diceexpr.format_distribution(bad), None)
    assert_eq(@diceexpr.format_stats(bad), None)
  }
}

///|
/// 骰子很多时，概率分布的掷法数量不会再变成负数，也不会因为总数变成 0 而算不出。
test "骰子很多时概率分布的掷法数量仍然正确" {
  match @diceexpr.format_distribution("12d6") {
    Some(text) => assert_true(text.contains("一共 2176782336 种掷法"))
    None => fail("12d6 应该能算出概率分布")
  }
  match @diceexpr.format_distribution("18d6") {
    Some(text) => assert_true(text.contains("一共 101559956668416 种掷法"))
    None => fail("18d6 应该能算出概率分布")
  }
  match @diceexpr.format_distribution("20d6") {
    Some(text) => {
      assert_true(text.contains("20d6 的概率分布："))
      assert_false(text.contains("一共"))
      assert_false(text.contains("-"))
    }
    None => fail("20d6 应该能算出概率分布")
  }
  match @diceexpr.format_distribution("100d6+1") {
    Some(text) => {
      assert_true(text.contains("100d6+1 的概率分布："))
      assert_false(text.contains("-"))
    }
    None => fail("100d6+1 应该能算出概率分布")
  }
  match @diceexpr.format_stats("20d6") {
    Some(text) => {
      assert_true(text.contains("平均值：70.00"))
      assert_false(text.contains("一共"))
    }
    None => fail("20d6 应该能算出统计")
  }
  match @diceexpr.format_distribution("2d6") {
    Some(text) => assert_true(text.contains("一共 36 种掷法"))
    None => fail("2d6 应该能算出概率分布")
  }
}
