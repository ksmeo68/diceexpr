// 批量模拟。
// 在命令行最前面写 sim 和模拟次数，就能把一个表达式掷很多次，统计模拟出来的结果。
// 例如：sim 1000 2d6
// 重掷和爆骰算不出精确的概率分布，可以用批量模拟来估计。
// 在表达式后面用冒号写一个条件，还能统计模拟结果满足这个条件的比例。
// 例如：sim 1000 4d6r1:>=12

///|
/// 批量模拟最多能掷的次数。
pub let sim_max_times : Int32 = 100000

///|
/// 批量模拟的输入有哪里不对。
#derive(Eq, Debug)
pub(all) enum SimError {
  /// 模拟次数写得不对，比如不是数字，或者是 0
  BadTimes
  /// 模拟次数超过了上限
  TooManyTimes
  /// 看不懂这个表达式，或者掷不出结果
  BadExpr
  /// 冒号后面的条件写得不对
  BadCondition
  /// 计算过程中某一步的结果超出了 32 位整数能存的范围
  Overflow
}

///|
/// 读懂模拟次数。只能写数字，前后可以有空格。
/// 不是数字时返回 None。
pub fn parse_sim_times(text : String) -> Int32? {
  let clean = text.trim().to_owned()
  let len = clean.length()
  if len == 0 || len > 9 {
    return None
  }
  let mut value = 0
  for i in 0..<len {
    let code = clean[i].to_int()
    if code < 48 || code > 57 {
      return None
    }
    value = value * 10 + (code - 48)
  }
  Some(value)
}

///|
/// 把一个表达式掷一次，返回结果。
/// 普通写法、保留、成功计数、重掷、爆骰、优势劣势和混合运算都可以。
/// 看不懂或者掷不出结果时返回 None。
pub fn roll_once(expr : String) -> Int32? {
  eval_expr(expr)
}

///|
/// 把冒号后面的条件写回文字，== 写成 =，和统计功能的写法保持一致。
fn sim_condition_label(op : String, target : Int64) -> String {
  let shown = if op == "==" { "=" } else { op }
  shown + target.to_string()
}

///|
/// 批量模拟一个表达式，把结果写成一段可以直接打印的文字。
/// times 是模拟次数，input 是表达式，可以在后面用冒号写条件，比如 "2d6:>=7"。
/// 输入不对时返回 Err，说明哪里不对。
pub fn simulate(times : Int32, input : String) -> Result[String, SimError] {
  if times <= 0 {
    return Err(BadTimes)
  }
  if times > sim_max_times {
    return Err(TooManyTimes)
  }
  // 按冒号分成表达式和条件
  let clean = input.trim().to_owned().replace_all(old="D", new="d")
  let mut colon = -1
  for i in 0..<clean.length() {
    if clean[i].to_int() == 58 {
      if colon >= 0 {
        return Err(BadCondition)
      }
      colon = i
    }
  }
  let expr = (if colon >= 0 { clean[:colon].to_owned() } else { clean })
    .trim()
    .to_owned()
  let condition = if colon >= 0 {
    match
      stats_parse_condition(
        clean[colon + 1:].to_owned().replace_all(old=" ", new=""),
      ) {
      Some(c) => Some(c)
      None => return Err(BadCondition)
    }
  } else {
    None
  }
  if expr.length() == 0 {
    return Err(BadExpr)
  }
  // 先掷一次，看表达式能不能掷
  match eval_expr_checked(expr) {
    (None, true) => return Err(Overflow)
    (None, false) => return Err(BadExpr)
    (Some(_), _) => ()
  }
  let counts : Map[Int32, Int32] = Map([])
  let mut sum = 0L
  let mut low = 0
  let mut high = 0
  let mut hits = 0
  for i in 0..<times {
    let value = match eval_expr_checked(expr) {
      (Some(v), _) => v
      (None, true) => return Err(Overflow)
      (None, false) => return Err(BadExpr)
    }
    if i == 0 || value < low {
      low = value
    }
    if i == 0 || value > high {
      high = value
    }
    sum = sum + value.to_int64()
    counts[value] = counts.get_or_default(value, 0) + 1
    match condition {
      Some((op, target)) =>
        if stats_meets(value.to_int64(), op, target) {
          hits = hits + 1
        }
      None => ()
    }
  }
  let mut best = 0
  counts.each(fn(_, count) { if count > best { best = count } })
  let values : Array[Int32] = []
  counts.each(fn(value, count) { if count == best { values.push(value) } })
  values.sort()
  let total = times.to_int64()
  let mut text = expr +
    " 模拟了 " +
    times.to_string() +
    " 次：" +
    "\n  平均值：" +
    stats_average_text(BigInt::from_int64(sum), BigInt::from_int64(total)) +
    "\n  最小值：" +
    low.to_string() +
    "\n  最大值：" +
    high.to_string() +
    "\n  最常见："
  for i in 0..<values.length() {
    if i > 0 {
      text = text + "，"
    }
    text = text + values[i].to_string()
  }
  text = text +
    "，出现 " +
    best.to_string() +
    " 次，约 " +
    stats_percent(best.to_int64(), total)
  match condition {
    None => ()
    Some((op, target)) =>
      text = text +
        "\n  结果 " +
        sim_condition_label(op, target) +
        " 的比例：" +
        hits.to_string() +
        " 次，约 " +
        stats_percent(hits.to_int64(), total)
  }
  Ok(text)
}

///|
/// 判断交互模式里的一行是不是退出命令。quit、exit、q 都可以，不分大小写。
pub fn is_quit_command(line : String) -> Bool {
  let word = line.trim().to_owned().to_lower()
  word == "quit" || word == "exit" || word == "q"
}

///|
/// 把交互模式里的一行按空格拆开。
/// 用引号括起来的部分算作一段，引号本身会被去掉，比如 dist "2d6 + 1" 拆成 dist 和 2d6 + 1。
/// 中文引号“”和「」也可以用。
pub fn split_interactive_line(line : String) -> Array[String] {
  let parts : Array[String] = []
  let mut current = StringBuilder()
  let mut has_current = false
  let mut quote = 0
  for ch in line {
    let code = ch.to_int()
    if quote != 0 {
      if code == quote {
        quote = 0
      } else {
        current.write_char(ch)
      }
    } else if code == 34 || code == 39 || code == 0x201C || code == 0x300C {
      quote = if code == 0x201C {
        0x201D
      } else if code == 0x300C {
        0x300D
      } else {
        code
      }
      has_current = true
    } else if code == 32 || code == 9 {
      if has_current {
        parts.push(current.to_string())
        current = StringBuilder()
        has_current = false
      }
    } else {
      current.write_char(ch)
      has_current = true
    }
  }
  if has_current {
    parts.push(current.to_string())
  }
  parts
}
