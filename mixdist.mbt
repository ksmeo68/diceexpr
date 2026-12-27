// 混合运算的精确概率分布。
// 在命令行最前面写 dist，就能看到混合运算表达式每种结果有多少种掷法。
// 例如：dist 2d6+1d4、dist "(4d6kh3 + 2) * 2"
// 统计功能 stats 也用这里算出的分布。
//
// 算法：按混合运算原来的计算顺序（先括号，再乘除，后加减）逐层计算。
// 每个骰子、每个数字先变成自己的分布，再用加、减、乘、除把两个分布合起来：
// 左边每种结果和右边每种结果两两组合，组合的掷法数量是两边掷法数量的乘积。
// 掷法数量用大整数，结果用 64 位整数计算，避免溢出后给出错误的数字。

///|
/// 混合运算概率分布的计算结果。
pub(all) enum MixDistResult {
  /// 不是能算分布的混合运算，或者写法不对
  MixNot
  /// 表达式太大，算不出分布
  MixTooBig
  /// 某一步的结果超出了 32 位整数能存的范围
  MixOverflow
  /// 算出来了：(结果, 掷法数量)，按结果从小到大排列
  MixRows(Array[(Int64, BigInt)])
}

///|
/// 计算过程中的一步：(分布, 算完后的位置)。
priv enum MixStep {
  MixOk(Array[(Int64, BigInt)], Int32)
  MixBad
  MixBig
  MixOver
}

///|
/// 两个分布合起来时，最多做多少次两两组合。
const MixMaxPairs : Int64 = 4000000L

///|
/// 一个分布最多有多少种不同的结果。
const MixMaxRows : Int32 = 200000

///|
/// 算普通 NdM 分布时，最多做多少次累加。
const MixMaxNdmWork : Int64 = 60000000L

///|
/// 去掉骰子记号里的空格，并把大写字母换成小写。
fn mix_clean_dice(dice : String) -> String {
  dice.replace_all(old=" ", new="").replace_all(old="\t", new="").to_lower()
}

///|
/// 把 (结果, 掷法数量) 的表按结果从小到大排好，合成一个分布。
fn mix_from_map(table : Map[Int64, BigInt]) -> MixStep {
  let rows : Array[(Int64, BigInt)] = []
  table.each(fn(value, ways) { rows.push((value, ways)) })
  rows.sort_by(fn(a, b) { a.0.compare(b.0) })
  MixOk(rows, 0)
}

///|
/// 往表里加上一种结果的掷法数量。
fn mix_add_ways(
  table : Map[Int64, BigInt],
  value : Int64,
  ways : BigInt,
) -> Unit {
  table[value] = match table.get(value) {
    Some(old) => old + ways
    None => ways
  }
}

///|
/// 用大整数算出普通 NdM 每个总和各有多少种掷法，不会因为数量太大而算错。
fn mix_ndm_rows(count : Int32, sides : Int32) -> MixStep {
  let work = count.to_int64() *
    count.to_int64() *
    sides.to_int64() *
    sides.to_int64()
  if work > MixMaxNdmWork {
    return MixBig
  }
  let mut current : Map[Int64, BigInt] = Map([])
  current[0L] = BigInt::from_int(1)
  for _ in 0..<count {
    let next : Map[Int64, BigInt] = Map([])
    current.each(fn(sum, ways) {
      for face in 1..<(sides + 1) {
        mix_add_ways(next, sum + face.to_int64(), ways)
      }
    })
    current = next
  }
  mix_from_map(current)
}

///|
/// 算出带保留的骰子，或者成功计数的分布。
/// 做法和原来一样，把每一种掷法都列出来再统计。掷法超过 100 万种时返回 MixBig。
fn mix_enum_rows(
  count : Int32,
  sides : Int32,
  keep : Int32,
  highest : Bool,
  success : (String, Int32)?,
) -> MixStep {
  let mut total_outcomes = 1L
  for _ in 0..<count {
    total_outcomes = total_outcomes * sides.to_int64()
    if total_outcomes > 1000000L {
      return MixBig
    }
  }
  let table : Map[Int64, BigInt] = Map([])
  let one = BigInt::from_int(1)
  for outcome in 0..<total_outcomes.to_int() {
    let rolls : Array[Int32] = []
    let mut rest = outcome
    for _ in 0..<count {
      rolls.push(rest % sides + 1)
      rest = rest / sides
    }
    sort_ascending(rolls)
    let start = if highest { count - keep } else { 0 }
    let mut value = 0
    match success {
      Some((op, target)) =>
        for i in start..<(start + keep) {
          if is_success(rolls[i], op, target) {
            value = value + 1
          }
        }
      None =>
        for i in start..<(start + keep) {
          value = value + rolls[i]
        }
    }
    mix_add_ways(table, value.to_int64(), one)
  }
  mix_from_map(table)
}

///|
/// 算出一个骰子记号的分布。
/// 支持普通 NdM、kh 和 kl、成功计数、优势和劣势，以及重掷和爆骰。
fn mix_dice_rows(dice_text : String) -> MixStep {
  let dice = mix_clean_dice(dice_text)
  if is_reroll_explode(dice) {
    return match distribution_reroll_explode(dice) {
      RxRows(rows, _) =>
        MixOk(rows.map(fn(row) { (row.0.to_int64(), row.1) }), 0)
      TooBig => MixBig
      NotRx => MixBad
    }
  }
  match parse_success(dice) {
    Some((part, op, target)) => {
      let (count, sides, keep, highest) = match parse_ndm_keep(part) {
        Some(parsed) => parsed
        None =>
          match parse_ndm(part) {
            Some((count, sides)) => (count, sides, count, true)
            None => return MixBad
          }
      }
      return mix_enum_rows(count, sides, keep, highest, Some((op, target)))
    }
    None => ()
  }
  if is_advantage(dice) {
    // 原来的优势劣势分布：两次合起来超过 100 万种掷法时算不出
    return match distribution_advantage(dice) {
      Some(rows) =>
        MixOk(rows.map(fn(row) { (row.0, BigInt::from_int64(row.1)) }), 0)
      None => MixBig
    }
  }
  match parse_ndm_keep(dice) {
    Some((count, sides, keep, highest)) =>
      return mix_enum_rows(count, sides, keep, highest, None)
    None => ()
  }
  match parse_ndm(dice) {
    Some((count, sides)) => mix_ndm_rows(count, sides)
    None => MixBad
  }
}

///|
/// 把两个分布按一种运算合起来。op 是 +、-、* 或 / 的字符编号。
fn mix_combine(
  left : Array[(Int64, BigInt)],
  right : Array[(Int64, BigInt)],
  op : Int32,
) -> MixStep {
  if left.length().to_int64() * right.length().to_int64() > MixMaxPairs {
    return MixBig
  }
  let table : Map[Int64, BigInt] = Map([])
  for a in left {
    let (x, wx) = a
    for b in right {
      let (y, wy) = b
      let value = if op == 43 {
        x + y
      } else if op == 45 {
        x - y
      } else if op == 42 {
        x * y
      } else if y == 0L {
        // 除以 0 算不出
        return MixBad
      } else if x == -2147483648L && y == -1L {
        return MixOver
      } else {
        // 整数除法，只保留整数部分，和直接计算时一样
        x / y
      }
      if !expr_fits_int32(value) {
        return MixOver
      }
      mix_add_ways(table, value, wx * wy)
      if table.length() > MixMaxRows {
        return MixBig
      }
    }
  }
  mix_from_map(table)
}

///|
fn mix_primary(
  tokens : Array[ExprToken],
  pos : Int32,
  depth : Int32,
) -> MixStep {
  if depth > 32 || pos >= tokens.length() {
    return MixBad
  }
  match tokens[pos] {
    ExNum(value) => MixOk([(value.to_int64(), BigInt::from_int(1))], pos + 1)
    ExDice(dice) =>
      match mix_dice_rows(dice) {
        MixOk(rows, _) => MixOk(rows, pos + 1)
        other => other
      }
    ExPlus => mix_primary(tokens, pos + 1, depth + 1)
    ExMinus =>
      match mix_primary(tokens, pos + 1, depth + 1) {
        MixOk(rows, next) => {
          let table : Map[Int64, BigInt] = Map([])
          let mut over = false
          for row in rows {
            let (value, ways) = row
            if expr_fits_int32(-value) {
              mix_add_ways(table, -value, ways)
            } else {
              over = true
            }
          }
          if over {
            MixOver
          } else {
            match mix_from_map(table) {
              MixOk(negated, _) => MixOk(negated, next)
              other => other
            }
          }
        }
        other => other
      }
    ExLParen =>
      match mix_sum(tokens, pos + 1, depth + 1) {
        MixOk(rows, next) =>
          if next < tokens.length() && tokens[next] is ExRParen {
            MixOk(rows, next + 1)
          } else {
            MixBad
          }
        other => other
      }
    _ => MixBad
  }
}

///|
fn mix_product(
  tokens : Array[ExprToken],
  pos : Int32,
  depth : Int32,
) -> MixStep {
  match mix_primary(tokens, pos, depth) {
    MixOk(first, next) => {
      let mut rows = first
      let mut i = next
      while i < tokens.length() && (tokens[i] is ExStar || tokens[i] is ExSlash) {
        let op = if tokens[i] is ExStar { 42 } else { 47 }
        match mix_primary(tokens, i + 1, depth) {
          MixOk(rhs, after) =>
            match mix_combine(rows, rhs, op) {
              MixOk(combined, _) => {
                rows = combined
                i = after
              }
              other => return other
            }
          other => return other
        }
      }
      MixOk(rows, i)
    }
    other => other
  }
}

///|
fn mix_sum(tokens : Array[ExprToken], pos : Int32, depth : Int32) -> MixStep {
  match mix_product(tokens, pos, depth) {
    MixOk(first, next) => {
      let mut rows = first
      let mut i = next
      while i < tokens.length() && (tokens[i] is ExPlus || tokens[i] is ExMinus) {
        let op = if tokens[i] is ExPlus { 43 } else { 45 }
        match mix_product(tokens, i + 1, depth) {
          MixOk(rhs, after) =>
            match mix_combine(rows, rhs, op) {
              MixOk(combined, _) => {
                rows = combined
                i = after
              }
              other => return other
            }
          other => return other
        }
      }
      MixOk(rows, i)
    }
    other => other
  }
}

///|
/// 算出混合运算表达式的精确概率分布。
/// 支持普通骰子、kh 和 kl、成功计数、优势和劣势、重掷和爆骰、数字、括号和加减乘除。
/// 带括号的单个骰子也按混合运算来算，比如 "(2d6)"。
pub fn distribution_mixed(expr : String) -> MixDistResult {
  match expr_tokenize(expr) {
    None => MixNot
    Some(tokens) =>
      if tokens.length() <= 1 {
        // 只有一个骰子或一个数字、没有运算和括号时，交给原来的写法处理
        MixNot
      } else {
        match mix_sum(tokens, 0, 0) {
          MixOk(rows, next) =>
            if next == tokens.length() && rows.length() > 0 {
              MixRows(rows)
            } else {
              MixNot
            }
          MixBig => MixTooBig
          MixOver => MixOverflow
          MixBad => MixNot
        }
      }
  }
}

///|
/// 把混合运算的概率分布整理成一段可以直接打印的文字。
/// 不是混合运算，或者算不出分布时，返回 None。
pub fn format_mixed_distribution(expr : String) -> String? {
  match distribution_mixed(expr) {
    MixRows(rows) => {
      let mut total = BigInt::from_int(0)
      let mut hide_counts = false
      for row in rows {
        total = total + row.1
        if rx_count_too_long(row.1) {
          hide_counts = true
        }
      }
      if rx_count_too_long(total) {
        hide_counts = true
      }
      // 结果可能有很多行，用 StringBuilder 拼接，避免一行一行相加越来越慢
      let text = StringBuilder()
      text.write_string(
        if hide_counts {
          expr + " 的概率分布："
        } else {
          expr +
          " 的概率分布，一共 " +
          total.to_string() +
          " 种掷法："
        },
      )
      for row in rows {
        let (value, ways) = row
        text.write_string("\n  总和 " + value.to_string() + "：")
        if !hide_counts {
          text.write_string(ways.to_string() + " 种，")
        }
        text.write_string("约 " + rx_percent_tenths(ways, total))
      }
      Some(text.to_string())
    }
    _ => None
  }
}
