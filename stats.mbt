// 平均值和胜率这类统计。
// 在命令行最前面写 stats，就能看到一个表达式的平均值、最小值、最大值和最常见的结果。
// 例如：stats 2d6
// 在表达式后面用冒号写一个条件，就能看到结果满足这个条件的概率，也就是胜率。
// 例如：stats 2d6:>=7 表示 2d6 的总和大于等于 7 的概率。

///|
/// 找出表达式能算出的概率分布，统一写成 (结果, 掷法数量)，数量用 64 位整数。
/// 依次尝试成功计数、普通写法和保留、优势和劣势。
/// 算不出分布时返回 None。
fn stats_rows(expr : String) -> Array[(Int64, Int64)]? {
  match distribution_success(expr) {
    Some(rows) =>
      return Some(rows.map(fn(row) { (row.0.to_int64(), row.1.to_int64()) }))
    None => ()
  }
  match distribution(expr) {
    Some(rows) =>
      return Some(rows.map(fn(row) { (row.0.to_int64(), row.1.to_int64()) }))
    None => ()
  }
  distribution_advantage(expr)
}

///|
/// 把一个比例写成保留两位小数的百分数，比如 58.33%。
/// 用整数计算，四舍五入到小数点后两位。
fn stats_percent(part : Int64, total : Int64) -> String {
  let hundredths = (part * 10000L + total / 2L) / total
  let whole = hundredths / 100L
  let frac = hundredths % 100L
  let frac_text = if frac < 10L {
    "0" + frac.to_string()
  } else {
    frac.to_string()
  }
  whole.to_string() + "." + frac_text + "%"
}

///|
/// 把平均值写成保留两位小数的数，四舍五入。
/// weighted 是每个结果乘以掷法数量的总和，total 是掷法总数。
fn stats_average_text(weighted : Int64, total : Int64) -> String {
  // 平均值为负时，先按正数算，再补上负号
  let negative = weighted < 0L
  let w = if negative { -weighted } else { weighted }
  let hundredths = (w * 100L + total / 2L) / total
  let whole = hundredths / 100L
  let frac = hundredths % 100L
  let frac_text = if frac < 10L {
    "0" + frac.to_string()
  } else {
    frac.to_string()
  }
  let sign = if negative && hundredths != 0L { "-" } else { "" }
  sign + whole.to_string() + "." + frac_text
}

///|
/// 判断编号是不是数字 0 到 9。
fn stats_is_digit(code : Int32) -> Bool {
  code >= 48 && code <= 57
}

///|
/// 读懂冒号后面的条件，比如 >=7、<3、=6、==-2。
/// 返回 (比较方式, 目标数值)。写法不对时返回 None。
fn stats_parse_condition(text : String) -> (String, Int64)? {
  let len = text.length()
  if len == 0 {
    return None
  }
  let mut i = 0
  let first = text[i].to_int()
  let mut op = ""
  if first == 62 || first == 60 || first == 61 {
    op = text[i:i + 1].to_owned()
    i = i + 1
    if i < len && text[i].to_int() == 61 && first != 61 {
      op = op + "="
      i = i + 1
    } else if i < len && text[i].to_int() == 61 && first == 61 {
      // == 当作 =
      i = i + 1
    }
  } else {
    return None
  }
  if op == "==" {
    op = "="
  }
  // 目标数值可以带负号
  let mut negative = false
  if i < len && text[i].to_int() == 45 {
    negative = true
    i = i + 1
  }
  let start = i
  let mut value = 0L
  while i < len && stats_is_digit(text[i].to_int()) {
    value = value * 10L + (text[i].to_int() - 48).to_int64()
    if value > 100000L {
      return None
    }
    i = i + 1
  }
  if i == start || i != len {
    return None
  }
  Some((op, if negative { -value } else { value }))
}

///|
/// 判断一个结果是否满足条件。
fn stats_meets(value : Int64, op : String, target : Int64) -> Bool {
  if op == ">=" {
    value >= target
  } else if op == ">" {
    value > target
  } else if op == "<=" {
    value <= target
  } else if op == "<" {
    value < target
  } else {
    value == target
  }
}

///|
/// 把冒号后面的条件按原样写出来，== 也照写。
fn stats_condition_text(op : String) -> String {
  op
}

///|
/// 算出统计结果，写成一段可以直接打印的文字。
/// 支持 "stats 2d6" 这样的表达式，也支持 "2d6:>=7" 这样带胜率条件的写法。
/// 算不出分布时返回 None。
pub fn format_stats(input : String) -> String? {
  // 按冒号分成表达式和条件
  let clean = input.replace_all(old=" ", new="").replace_all(old="\t", new="")
  let mut colon = -1
  for i in 0..<clean.length() {
    if clean[i].to_int() == 58 {
      if colon >= 0 {
        return None
      }
      colon = i
    }
  }
  let expr = if colon >= 0 { clean[:colon].to_owned() } else { clean }
  let condition = if colon >= 0 {
    match stats_parse_condition(clean[colon + 1:].to_owned()) {
      Some(c) => Some(c)
      None => return None
    }
  } else {
    None
  }
  if expr.length() == 0 {
    return None
  }
  match stats_rows(expr) {
    None => None
    Some(rows) => {
      if rows.length() == 0 {
        return None
      }
      let mut total = 0L
      let mut weighted = 0L
      let mut best = 0L
      for row in rows {
        let (value, ways) = row
        total = total + ways
        weighted = weighted + value * ways
        if ways > best {
          best = ways
        }
      }
      let (low, _) = rows[0]
      let (high, _) = rows[rows.length() - 1]
      let mut text = expr +
        " 的统计，一共 " +
        total.to_string() +
        " 种掷法：" +
        "\n  平均值：" +
        stats_average_text(weighted, total) +
        "\n  最小值：" +
        low.to_string() +
        "\n  最大值：" +
        high.to_string() +
        "\n  最常见："
      let mut first = true
      for row in rows {
        let (value, ways) = row
        if ways == best {
          if !first {
            text = text + "，"
          }
          text = text + value.to_string()
          first = false
        }
      }
      text = text + "，约 " + stats_percent(best, total)
      match condition {
        None => ()
        Some((op, target)) => {
          let mut hit = 0L
          for row in rows {
            let (value, ways) = row
            if stats_meets(value, op, target) {
              hit = hit + ways
            }
          }
          text = text +
            "\n  结果 " +
            stats_condition_text(op) +
            target.to_string() +
            " 的概率（胜率）：" +
            hit.to_string() +
            " 种，约 " +
            stats_percent(hit, total)
        }
      }
      Some(text)
    }
  }
}
