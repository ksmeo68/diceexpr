// 成功计数：比如 6d6>=4 表示掷 6 个 6 面骰，数一数有几个骰子掷出了 4 或更大。

///|
/// 读懂成功计数的比较条件，比如 ">=4"、">4"、"<3"、"<=2"、"=6"、"==6"。
/// 返回 (比较方式, 目标点数)。比较方式用文字表示：">="、">"、"<"、"<="、"="。
/// 目标点数可以是 0。写法不对时返回 None。
fn parse_success_condition(text : String) -> (String, Int32)? {
  let (op, rest) = if text.has_prefix(">=") {
    (">=", text[2:].to_owned())
  } else if text.has_prefix("<=") {
    ("<=", text[2:].to_owned())
  } else if text.has_prefix("==") {
    ("=", text[2:].to_owned())
  } else if text.has_prefix(">") {
    (">", text[1:].to_owned())
  } else if text.has_prefix("<") {
    ("<", text[1:].to_owned())
  } else if text.has_prefix("=") {
    ("=", text[1:].to_owned())
  } else {
    ("", "")
  }
  if op == "" || rest.length() == 0 {
    return None
  }
  // 目标点数：只能是数字，允许 0，最大 100000
  let mut value = 0
  for i in 0..<rest.length() {
    let code = rest[i].to_int()
    if code < 48 || code > 57 {
      return None
    }
    value = value * 10 + (code - 48)
    if value > 100000 {
      return None
    }
  }
  Some((op, value))
}

///|
/// 读懂成功计数表达式：骰子部分后面跟比较条件和目标点数。
/// 骰子部分可以是 NdM、NdMkhK 或 NdMklK。
/// 返回 (骰子部分, 比较方式, 目标点数)。
/// 例如 "6d6>=4" 得到 Some(("6d6", ">=", 4))，"4d6kh3>4" 得到 Some(("4d6kh3", ">", 4))。
/// 空格和大小写不影响结果。没有比较条件，或者写法不对时，返回 None。
pub fn parse_success(expr : String) -> (String, String, Int32)? {
  // 先去掉空格和 Tab，并把大写字母换成小写，这样 " 6D6 >= 4 " 也能读懂
  let clean = expr
    .replace_all(old=" ", new="")
    .replace_all(old="	", new="")
    .to_lower()
  // 找到第一个比较符号的位置
  let mut at = -1
  for i in 0..<clean.length() {
    let code = clean[i].to_int()
    if code == 60 || code == 62 || code == 61 {
      at = i
      break
    }
  }
  if at <= 0 {
    return None
  }
  let dice = clean[:at].to_owned()
  let dice_ok = match parse_ndm_keep(dice) {
    Some(_) => true
    None => parse_ndm(dice) is Some(_)
  }
  if !dice_ok {
    return None
  }
  match parse_success_condition(clean[at:].to_owned()) {
    Some((op, target)) => Some((dice, op, target))
    None => None
  }
}

///|
/// 判断一个点数是否满足成功条件。
fn is_success(face : Int32, op : String, target : Int32) -> Bool {
  if op == ">=" {
    face >= target
  } else if op == ">" {
    face > target
  } else if op == "<" {
    face < target
  } else if op == "<=" {
    face <= target
  } else {
    face == target
  }
}

///|
/// 掷出骰子部分，返回参与成功计数的点数。
/// 带 kh 或 kl 时，先按保留规则留下一部分骰子，只数留下的骰子。
/// 返回 (按掷出顺序的全部点数, 参与计数的点数, 保留说明)。没有保留时，保留说明是空文字。
fn success_rolls(dice : String) -> (Array[Int32], Array[Int32], String)? {
  match parse_ndm_keep(dice) {
    Some((count, sides, keep, highest)) => {
      let rolls : Array[Int32] = []
      for _ in 0..<count {
        rolls.push(roll_one(sides))
      }
      let ordered = rolls.copy()
      sort_ascending(ordered)
      let kept : Array[Int32] = []
      if highest {
        for i in (count - keep)..<count {
          kept.push(ordered[i])
        }
      } else {
        for i in 0..<keep {
          kept.push(ordered[i])
        }
      }
      let word = if highest { "保留最高" } else { "保留最低" }
      Some(
        (
          rolls,
          kept,
          word +
          " " +
          keep.to_string() +
          " 个，留下 " +
          join_rolls(kept) +
          "，只数留下的骰子",
        ),
      )
    }
    None =>
      match parse_ndm(dice) {
        Some((count, sides)) => {
          let rolls : Array[Int32] = []
          for _ in 0..<count {
            rolls.push(roll_one(sides))
          }
          Some((rolls, rolls, ""))
        }
        None => None
      }
  }
}

///|
/// 数一数有几个点数满足成功条件。
fn count_successes(values : Array[Int32], op : String, target : Int32) -> Int32 {
  let mut successes = 0
  for value in values {
    if is_success(value, op, target) {
      successes = successes + 1
    }
  }
  successes
}

///|
/// 掷骰并数出成功的骰子有几个。
/// 例如 "6d6>=4" 掷 6 个 6 面骰，结果是点数大于等于 4 的骰子个数，在 0 到 6 之间。
/// 支持 >=、>、<、<=、= 和 ==。带 kh 或 kl 时，只数保留下来的骰子。
/// 写法不对时返回 None。
pub fn roll_success(expr : String) -> Int32? {
  match parse_success(expr) {
    None => None
    Some((dice, op, target)) =>
      match success_rolls(dice) {
        Some((_, counted, _)) => Some(count_successes(counted, op, target))
        None => None
      }
  }
}

///|
/// 掷骰、数成功个数，并把过程写成一段说明。
/// 说明里写出每个骰子的点数、哪些点数算成功，以及成功个数。
/// 写法不对时返回 None。
pub fn explain_success(expr : String) -> String? {
  match parse_success(expr) {
    None => None
    Some((dice, op, target)) =>
      match success_rolls(dice) {
        None => None
        Some((rolls, counted, keep_text)) => {
          let hit : Array[Int32] = []
          for value in counted {
            if is_success(value, op, target) {
              hit.push(value)
            }
          }
          let mut text = expr + "：掷出 " + join_rolls(rolls)
          if keep_text != "" {
            text = text + "；" + keep_text
          }
          text = text +
            "；满足 " +
            op +
            target.to_string() +
            " 的有 " +
            hit.length().to_string() +
            " 个"
          if hit.length() > 0 {
            text = text + "（" + join_rolls(hit) + "）"
          }
          Some(text + "；成功 " + hit.length().to_string() + " 个")
        }
      }
  }
}

///|
/// 算出成功计数表达式里，每个成功个数各有多少种掷法。
/// 返回一组 (成功个数, 掷法数量)，按成功个数从小到大排列。
/// 例如 "2d6>=5" 一共 36 种掷法，成功 0 个有 16 种，成功 1 个有 16 种，成功 2 个有 4 种。
/// 做法是把每一种可能的掷法都列出来再统计。掷法超过 1000000 种、列不完时返回 None。
/// 写法不对时也返回 None。
pub fn distribution_success(expr : String) -> Array[(Int32, Int32)]? {
  match parse_success(expr) {
    None => None
    Some((dice, op, target)) => {
      let (count, sides, keep, highest) = match parse_ndm_keep(dice) {
        Some((count, sides, keep, highest)) => (count, sides, keep, highest)
        None =>
          match parse_ndm(dice) {
            Some((count, sides)) => (count, sides, count, true)
            None => return None
          }
      }
      let mut total_outcomes = 1
      for _ in 0..<count {
        total_outcomes = total_outcomes * sides
        if total_outcomes > 1000000 {
          return None
        }
      }
      let ways : Array[Int32] = []
      for _ in 0..<(keep + 1) {
        ways.push(0)
      }
      for outcome in 0..<total_outcomes {
        let rolls : Array[Int32] = []
        let mut rest = outcome
        for _ in 0..<count {
          rolls.push(rest % sides + 1)
          rest = rest / sides
        }
        sort_ascending(rolls)
        let mut successes = 0
        let start = if highest { count - keep } else { 0 }
        for i in start..<(start + keep) {
          if is_success(rolls[i], op, target) {
            successes = successes + 1
          }
        }
        ways[successes] = ways[successes] + 1
      }
      let result : Array[(Int32, Int32)] = []
      for successes in 0..<ways.length() {
        if ways[successes] != 0 {
          result.push((successes, ways[successes]))
        }
      }
      Some(result)
    }
  }
}

///|
/// 把成功计数的概率分布整理成一段可以直接打印的文字。
/// 每一行写出成功个数、有多少种掷法，以及大约占百分之多少。
/// 写法不对或掷法太多时返回 None。
pub fn format_success_distribution(expr : String) -> String? {
  match distribution_success(expr) {
    None => None
    Some(rows) => {
      let mut total = 0
      for row in rows {
        let (_successes, ways) = row
        total = total + ways
      }
      let mut text = expr +
        " 的成功个数分布，一共 " +
        total.to_string() +
        " 种掷法："
      for row in rows {
        let (successes, ways) = row
        let tenths = ways * 1000 / total
        let whole = tenths / 10
        let frac = tenths % 10
        text = text +
          "\n  成功 " +
          successes.to_string() +
          " 个：" +
          ways.to_string() +
          " 种，约 " +
          whole.to_string() +
          "." +
          frac.to_string() +
          "%"
      }
      Some(text)
    }
  }
}
