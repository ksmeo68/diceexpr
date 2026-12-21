// 优势和劣势。
// 优势：比如 d20adv 表示掷两次 d20，取较高的一次。
// 劣势：比如 d20dis 表示掷两次 d20，取较低的一次。
// 前面的骰子个数可以不写，不写就当作 1 个，比如 d20adv 和 1d20adv 一样。
// 后面可以带修正值，比如 d20adv+5、2d6dis-1。

///|
/// 一个优势或劣势的骰子表达式。
priv struct AdvSpec {
  count : Int32
  sides : Int32
  // true 表示优势，取较高的一次；false 表示劣势，取较低的一次
  advantage : Bool
  modifier : Int32
}

///|
/// 判断编号是不是数字 0 到 9。
fn adv_is_digit(code : Int32) -> Bool {
  code >= 48 && code <= 57
}

///|
/// 去掉表达式里的空格，并把大写字母换成小写。
fn adv_clean(expr : String) -> String {
  let mut text = ""
  for i in 0..<expr.length() {
    let code = expr[i].to_int()
    if code == 32 || code == 9 {
      continue
    }
    // 大写字母的编号比对应的小写字母小 32
    if code >= 65 && code <= 90 {
      text = text + (code + 32).unsafe_to_char().to_string()
    } else {
      // 直接取出这一个字符，不能用 to_string，否则会变成字符编号
      text = text + expr[i:i + 1].to_owned()
    }
  }
  text
}

///|
/// 从 start 开始读一串数字，返回 (数值, 读完后的位置)。
/// 没有数字或超过 100000 时返回 None。
fn adv_read_number(text : String, start : Int32) -> (Int32, Int32)? {
  let len = text.length()
  let mut i = start
  let mut value = 0
  while i < len && adv_is_digit(text[i].to_int()) {
    value = value * 10 + (text[i].to_int() - 48)
    if value > 100000 {
      return None
    }
    i = i + 1
  }
  if i == start {
    None
  } else {
    Some((value, i))
  }
}

///|
/// 读懂优势或劣势的写法，比如 d20adv、1d20adv、2d6dis-1、d20adv+5。
/// 返回骰子个数、面数、是不是优势，以及修正值。
/// 不是优势或劣势的写法，或者写法不对时，返回 None。
fn parse_adv(expr : String) -> AdvSpec? {
  let text = adv_clean(expr)
  let len = text.length()
  let mut i = 0
  // 骰子个数可以不写
  let mut count = 1
  match adv_read_number(text, 0) {
    Some((value, after)) => {
      count = value
      i = after
    }
    None => ()
  }
  if count <= 0 || count > 100 {
    return None
  }
  if i >= len || text[i].to_int() != 100 {
    return None
  }
  i = i + 1
  let sides = match adv_read_number(text, i) {
    Some((value, after)) => {
      i = after
      value
    }
    None => return None
  }
  if sides <= 0 || sides > 1000 {
    return None
  }
  // 后面必须是 adv 或 dis
  if i + 3 > len {
    return None
  }
  let word = text[i:i + 3].to_owned()
  let advantage = if word == "adv" {
    true
  } else if word == "dis" {
    false
  } else {
    return None
  }
  i = i + 3
  // 可选的修正值 +N 或 -N
  let mut modifier = 0
  if i < len {
    let sign = text[i].to_int()
    if sign != 43 && sign != 45 {
      return None
    }
    match adv_read_number(text, i + 1) {
      Some((value, after)) => {
        if after != len {
          return None
        }
        modifier = if sign == 45 { -value } else { value }
      }
      None => return None
    }
  }
  Some({ count, sides, advantage, modifier, })
}

///|
/// 判断表达式是不是写法正确的优势或劣势表达式。
/// 空格和大写字母不影响判断。
pub fn is_advantage(expr : String) -> Bool {
  parse_adv(expr) is Some(_)
}

///|
/// 掷一组骰子，返回 (每个点数, 总和)。
fn adv_roll_pool(spec : AdvSpec) -> (Array[Int32], Int32) {
  let rolls : Array[Int32] = []
  let mut total = 0
  for _ in 0..<spec.count {
    let value = roll_one(spec.sides)
    rolls.push(value)
    total = total + value
  }
  (rolls, total)
}

///|
/// 从两次掷骰的总和里，按优势或劣势选出一次。两次相同时选第一次。
fn adv_pick(spec : AdvSpec, first : Int32, second : Int32) -> Int32 {
  if spec.advantage {
    if first >= second {
      first
    } else {
      second
    }
  } else if first <= second {
    first
  } else {
    second
  }
}

///|
/// 掷优势或劣势的骰子表达式，返回结果。
/// 例如 "d20adv" 掷两次 d20，返回较高的一次。
/// 不是优势或劣势的写法，或者写法不对时，返回 None。
pub fn roll_advantage(expr : String) -> Int32? {
  match parse_adv(expr) {
    None => None
    Some(spec) => {
      let (_, first) = adv_roll_pool(spec)
      let (_, second) = adv_roll_pool(spec)
      Some(adv_pick(spec, first, second) + spec.modifier)
    }
  }
}

///|
/// 掷优势或劣势的骰子表达式，并把过程写成一段说明。
/// 说明里写出两次各自掷出的点数和总和，选出了哪一次，以及最后的结果。
/// 不是优势或劣势的写法，或者写法不对时，返回 None。
pub fn explain_advantage(expr : String) -> String? {
  match parse_adv(expr) {
    None => None
    Some(spec) => {
      let (rolls1, first) = adv_roll_pool(spec)
      let (rolls2, second) = adv_roll_pool(spec)
      let picked = adv_pick(spec, first, second)
      let word = if spec.advantage { "优势" } else { "劣势" }
      let choice = if spec.advantage { "较高" } else { "较低" }
      let mut text = expr +
        "：" +
        word +
        "掷两次，第一次掷出 " +
        join_rolls(rolls1)
      if spec.count > 1 {
        text = text + "（合计 " + first.to_string() + "）"
      }
      text = text + "，第二次掷出 " + join_rolls(rolls2)
      if spec.count > 1 {
        text = text + "（合计 " + second.to_string() + "）"
      }
      if first == second {
        text = text + "；两次相同，取 " + picked.to_string()
      } else {
        let which = if picked == first { "第一次" } else { "第二次" }
        text = text +
          "；" +
          word +
          "取" +
          choice +
          "的" +
          which +
          "，得到 " +
          picked.to_string()
      }
      if spec.modifier != 0 {
        let sign = if spec.modifier > 0 { "+" } else { "" }
        text = text + "；修正 " + sign + spec.modifier.to_string()
      }
      text = text + "；结果 " + (picked + spec.modifier).to_string()
      Some(text)
    }
  }
}

///|
/// 算出优势或劣势的骰子表达式，每个结果各有多少种掷法。
/// 返回一组 (结果, 掷法数量)，按结果从小到大排列。
/// 一次掷骰有 a 种，两次合起来就有 a × a 种掷法。
/// 不是优势或劣势的写法、写法不对，或者两次合起来超过 100 万种掷法时，返回 None。
pub fn distribution_advantage(expr : String) -> Array[(Int64, Int64)]? {
  match parse_adv(expr) {
    None => None
    Some(spec) => {
      // 先按没有修正的 NdM 算出一次掷骰的分布
      let dice = spec.count.to_string() + "d" + spec.sides.to_string()
      match distribution_ndm(dice) {
        None => None
        Some(ways32) => {
          let ways : Array[Int64] = ways32.map(fn(w) { w.to_int64() })
          let mut total = 0L
          for w in ways {
            total = total + w
          }
          if total * total > 1000000L {
            return None
          }
          let size = ways.length()
          // result[s] 记录选出的总和为 s 的掷法有多少种
          let result : Array[Int64] = []
          for _ in 0..<size {
            result.push(0L)
          }
          // 比 s 小的总和、以及不超过 s 的总和，各有多少种掷法
          let mut below = 0L
          for s in 0..<size {
            let upto = below + ways[s]
            if ways[s] != 0L {
              if spec.advantage {
                // 较高的一次是 s：两次都不超过 s，减去两次都比 s 小
                result[s] = upto * upto - below * below
              } else {
                // 较低的一次是 s：两次都不比 s 小，减去两次都比 s 大
                let atleast = total - below
                let above = total - upto
                result[s] = atleast * atleast - above * above
              }
            }
            below = upto
          }
          let rows : Array[(Int64, Int64)] = []
          for s in 0..<size {
            if result[s] != 0L {
              rows.push((s.to_int64() + spec.modifier.to_int64(), result[s]))
            }
          }
          Some(rows)
        }
      }
    }
  }
}

///|
/// 把优势或劣势的概率分布整理成一段可以直接打印的文字。
/// 每一行写出结果、有多少种掷法，以及大约占百分之多少。
/// 算不出分布时返回 None。
pub fn format_advantage_distribution(expr : String) -> String? {
  match distribution_advantage(expr) {
    None => None
    Some(rows) => {
      let mut total = 0L
      for row in rows {
        let (_, ways) = row
        total = total + ways
      }
      let mut text = expr +
        " 的概率分布，一共 " +
        total.to_string() +
        " 种掷法："
      for row in rows {
        let (sum, ways) = row
        // 先放大 1000 倍再除，得到保留一位小数的百分比
        let tenths = ways * 1000L / total
        let whole = tenths / 10L
        let frac = tenths % 10L
        text = text +
          "\n  总和 " +
          sum.to_string() +
          "：" +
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
