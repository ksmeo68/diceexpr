// 这是放库代码的主文件。
// 今天先写：读懂 NdM，比如 2d6。

///|
/// 把一段只含数字的文字变成正整数。
/// 空文字、含有数字以外的字符、或者结果是 0，都算失败，返回 None。
fn parse_positive(text : StringView) -> Int32? {
  if text.length() == 0 {
    return None
  }
  let mut value = 0
  for i in 0..<text.length() {
    let code = text.at(i).to_int()
    // 字符 '0' 到 '9' 的编号是 48 到 57
    if code < 48 || code > 57 {
      return None
    }
    value = value * 10 + (code - 48)
    // 数字太大时直接失败，避免后面掷太多骰子或把内存用光
    if value > 100000 {
      return None
    }
  }
  if value <= 0 {
    None
  } else {
    Some(value)
  }
}

///|
/// 读懂 NdM。N 是骰子个数，M 是每个骰子的面数。
/// 例如 "2d6" 会得到 Some((2, 6))。
/// 写法不对时返回 None。
pub fn parse_ndm(expr : String) -> (Int32, Int32)? {
  match expr.split_once("d") {
    None => None
    Some((left, right)) =>
      match (parse_positive(left), parse_positive(right)) {
        (Some(count), Some(sides)) =>
          // 骰子个数最多 100，每个骰子最多 1000 面
          if count > 100 || sides > 1000 {
            None
          } else {
            Some((count, sides))
          }
        _ => None
      }
  }
}

///|
/// 掷一个 M 面骰，结果是 1 到 M。
fn roll_one(sides : Int32) -> Int32 {
  @random.int32(limit=sides) + 1
}

///|
/// 读懂 NdM，并掷出这些骰子的点数总和。
/// 例如 "2d6" 会掷 2 个 6 面骰，把两个点数加起来。
/// 写法不对时返回 None。
pub fn roll_ndm(expr : String) -> Int32? {
  match parse_ndm(expr) {
    None => None
    Some((count, sides)) => {
      let mut total = 0
      for _ in 0..<count {
        total = total + roll_one(sides)
      }
      Some(total)
    }
  }
}

///|
/// 读懂 NdM、NdM+K 或 NdM-K。
/// 返回 (个数, 面数, 修正值)。没有加减时，修正值是 0。
/// 例如 "2d6+3" 得到 Some((2, 6, 3))，"2d6-1" 得到 Some((2, 6, -1))。
/// 写法不对时返回 None。
pub fn parse_ndm_mod(expr : String) -> (Int32, Int32, Int32)? {
  match expr.split_once("+") {
    Some((dice, mod_text)) =>
      match (parse_ndm(dice.to_owned()), parse_positive(mod_text)) {
        (Some((count, sides)), Some(modifier)) => Some((count, sides, modifier))
        _ => None
      }
    None =>
      match expr.split_once("-") {
        Some((dice, mod_text)) =>
          match (parse_ndm(dice.to_owned()), parse_positive(mod_text)) {
            (Some((count, sides)), Some(modifier)) =>
              Some((count, sides, -modifier))
            _ => None
          }
        None =>
          match parse_ndm(expr) {
            Some((count, sides)) => Some((count, sides, 0))
            None => None
          }
      }
  }
}

///|
/// 读懂 NdM、NdM+K 或 NdM-K，掷骰后加上修正值。
/// 例如 "2d6+3" 先掷 2 个 6 面骰，把点数加起来，再加 3。
/// "2d6-1" 是掷完以后减 1。
/// 写法不对时返回 None。
pub fn roll_ndm_mod(expr : String) -> Int32? {
  match parse_ndm_mod(expr) {
    None => None
    Some((count, sides, modifier)) => {
      let mut total = 0
      for _ in 0..<count {
        total = total + roll_one(sides)
      }
      Some(total + modifier)
    }
  }
}

///|
/// 读懂 NdMkhK 或 NdMklK。
/// 返回 (个数, 面数, 保留几个, 是否保留最高)。
/// kh 表示保留最高的几个，这一项是 true；kl 表示保留最低的几个，这一项是 false。
/// 例如 "4d6kh3" 得到 Some((4, 6, 3, true))，"4d6kl1" 得到 Some((4, 6, 1, false))。
/// 保留的个数比骰子个数还多，或者写法不对时，返回 None。
pub fn parse_ndm_keep(expr : String) -> (Int32, Int32, Int32, Bool)? {
  match expr.split_once("kh") {
    Some((dice, keep_text)) =>
      match (parse_ndm(dice.to_owned()), parse_positive(keep_text)) {
        (Some((count, sides)), Some(keep)) =>
          if keep > count {
            None
          } else {
            Some((count, sides, keep, true))
          }
        _ => None
      }
    None =>
      match expr.split_once("kl") {
        Some((dice, keep_text)) =>
          match (parse_ndm(dice.to_owned()), parse_positive(keep_text)) {
            (Some((count, sides)), Some(keep)) =>
              if keep > count {
                None
              } else {
                Some((count, sides, keep, false))
              }
            _ => None
          }
        None => None
      }
  }
}

///|
/// 把一组点数从小到大排好。
/// 做法是从左到右看，如果前面的比后面的大，就交换位置。
fn sort_ascending(values : Array[Int32]) -> Unit {
  for i in 0..<values.length() {
    for j in (i + 1)..<values.length() {
      if values[i] > values[j] {
        let tmp = values[i]
        values[i] = values[j]
        values[j] = tmp
      }
    }
  }
}

///|
/// 读懂 NdMkhK 或 NdMklK，掷骰后只把留下的点数加起来。
/// 例如 "4d6kh3" 掷 4 个 6 面骰，留下最高的 3 个再相加。
/// "4d6kl1" 掷 4 个 6 面骰，只留下最低的 1 个。
/// 写法不对时返回 None。
pub fn roll_ndm_keep(expr : String) -> Int32? {
  match parse_ndm_keep(expr) {
    None => None
    Some((count, sides, keep, highest)) => {
      let rolls : Array[Int32] = []
      for _ in 0..<count {
        rolls.push(roll_one(sides))
      }
      sort_ascending(rolls)
      let mut total = 0
      if highest {
        // 从小到大排好后，最高的 keep 个在最后面
        for i in (count - keep)..<count {
          total = total + rolls[i]
        }
      } else {
        // 最低的 keep 个在最前面
        for i in 0..<keep {
          total = total + rolls[i]
        }
      }
      Some(total)
    }
  }
}

///|
/// 把一组点数连成一段文字，中间用逗号隔开。
/// 例如 [2, 6, 4] 会变成 "2, 6, 4"。
fn join_rolls(values : Array[Int32]) -> String {
  let mut text = ""
  for i in 0..<values.length() {
    if i > 0 {
      text = text + ", "
    }
    text = text + values[i].to_string()
  }
  text
}

///|
/// 读懂骰子表达式并掷骰，再把掷骰过程写成一段说明。
/// 支持 "2d6"、"2d6+3"、"2d6-1"、"4d6kh3"、"4d6kl1"。
/// 说明里会写出每个骰子掷出的点数；有保留时，还会写出留下和丢掉的点数；最后写出总和。
/// 写法不对时返回 None。
pub fn explain(expr : String) -> String? {
  match parse_ndm_keep(expr) {
    Some((count, sides, keep, highest)) => {
      // 先按掷出的先后顺序记下每个点数
      let rolls : Array[Int32] = []
      for _ in 0..<count {
        rolls.push(roll_one(sides))
      }
      // 另存一份，从小到大排好，用来分出留下和丢掉的点数
      let ordered = rolls.copy()
      sort_ascending(ordered)
      let kept : Array[Int32] = []
      let dropped : Array[Int32] = []
      if highest {
        // 保留最高：排好后前面的是丢掉的，后面的是留下的
        for i in 0..<ordered.length() {
          if i < count - keep {
            dropped.push(ordered[i])
          } else {
            kept.push(ordered[i])
          }
        }
      } else {
        // 保留最低：排好后前面的是留下的，后面的是丢掉的
        for i in 0..<ordered.length() {
          if i < keep {
            kept.push(ordered[i])
          } else {
            dropped.push(ordered[i])
          }
        }
      }
      let mut total = 0
      for value in kept {
        total = total + value
      }
      let keep_word = if highest { "保留最高" } else { "保留最低" }
      Some(
        expr +
        "：掷出 " +
        join_rolls(rolls) +
        "；" +
        keep_word +
        " " +
        keep.to_string() +
        " 个，留下 " +
        join_rolls(kept) +
        "，丢掉 " +
        join_rolls(dropped) +
        "；总和 " +
        total.to_string(),
      )
    }
    None =>
      match parse_ndm_mod(expr) {
        None => None
        Some((count, sides, modifier)) => {
          let rolls : Array[Int32] = []
          let mut dice_total = 0
          for _ in 0..<count {
            let value = roll_one(sides)
            rolls.push(value)
            dice_total = dice_total + value
          }
          let total = dice_total + modifier
          if modifier == 0 {
            Some(
              expr +
              "：掷出 " +
              join_rolls(rolls) +
              "；总和 " +
              total.to_string(),
            )
          } else {
            // 正的修正值前面补一个加号，负的本身就带减号
            let sign = if modifier > 0 { "+" } else { "" }
            Some(
              expr +
              "：掷出 " +
              join_rolls(rolls) +
              "；修正 " +
              sign +
              modifier.to_string() +
              "；总和 " +
              total.to_string(),
            )
          }
        }
      }
  }
}

///|
/// 算出 NdM 的每个总和各有多少种掷法。
/// 返回的数组里，下标就是总和，里面的数是这种总和有多少种掷法。
/// 例如 "2d6" 时，下标 7 的值是 6，因为两个骰子凑成 7 有 6 种。
/// 这一步只支持 NdM。写法不对时返回 None。
pub fn distribution_ndm(expr : String) -> Array[Int32]? {
  match parse_ndm(expr) {
    None => None
    Some((count, sides)) => {
      let max_sum = count * sides
      // current[s] 表示：目前已经算进去的骰子，总和为 s 的掷法有多少种
      let mut current : Array[Int32] = []
      for _ in 0..<(max_sum + 1) {
        current.push(0)
      }
      // 还没掷任何骰子时，总和 0 只有 1 种情况
      current[0] = 1
      for _ in 0..<count {
        let next : Array[Int32] = []
        for _ in 0..<(max_sum + 1) {
          next.push(0)
        }
        for sum in 0..<(max_sum + 1) {
          if current[sum] != 0 {
            // 再掷一个骰子，点数可以是 1 到 sides
            for face in 1..<(sides + 1) {
              let target = sum + face
              if target <= max_sum {
                next[target] = next[target] + current[sum]
              }
            }
          }
        }
        current = next
      }
      Some(current)
    }
  }
}

///|
/// 算出骰子表达式每个总和各有多少种掷法。
/// 支持 "2d6"、"2d6+3"、"2d6-1"、"4d6kh3"、"4d6kl1"。
/// 返回一组 (总和, 掷法数量)，按总和从小到大排列。
/// 加减修正只是把每个总和整体移动，不会改变各自有多少种掷法。
/// 例如 "2d6+3" 的总和从 5 到 15，其中 10 有 6 种。
/// 写法不对时返回 None。
pub fn distribution(expr : String) -> Array[(Int32, Int32)]? {
  match parse_ndm_keep(expr) {
    Some((count, sides, keep, highest)) =>
      distribution_keep(count, sides, keep, highest)
    None => distribution_plain(expr)
  }
}

///|
/// 算出不带保留的骰子表达式，每个总和各有多少种掷法。
/// 支持 "2d6"、"2d6+3"、"2d6-1"。
fn distribution_plain(expr : String) -> Array[(Int32, Int32)]? {
  match parse_ndm_mod(expr) {
    None => None
    Some((count, sides, modifier)) => {
      // 先按没有修正的 NdM 算出分布，再用个数和面数重新拼回表达式
      let dice = count.to_string() + "d" + sides.to_string()
      match distribution_ndm(dice) {
        None => None
        Some(ways) => {
          let result : Array[(Int32, Int32)] = []
          for sum in 0..<ways.length() {
            if ways[sum] != 0 {
              result.push((sum + modifier, ways[sum]))
            }
          }
          Some(result)
        }
      }
    }
  }
}

///|
/// 算出带保留的骰子表达式，每个总和各有多少种掷法。
/// 支持 "4d6kh3"、"4d6kl1" 这类写法。
/// 做法是把每一种可能的掷法都列出来，按保留规则算出总和，再统计每个总和出现了几次。
/// 骰子太多、列不完时返回 None，避免算得太久。
fn distribution_keep(
  count : Int32,
  sides : Int32,
  keep : Int32,
  highest : Bool,
) -> Array[(Int32, Int32)]? {
  // 所有掷法的数量是 sides 的 count 次方
  let mut total_outcomes = 1
  for _ in 0..<count {
    total_outcomes = total_outcomes * sides
    if total_outcomes > 1000000 {
      return None
    }
  }
  // ways[s] 记录总和为 s 的掷法有多少种。保留的点数最多是 keep * sides
  let max_sum = keep * sides
  let ways : Array[Int32] = []
  for _ in 0..<(max_sum + 1) {
    ways.push(0)
  }
  for outcome in 0..<total_outcomes {
    // 把编号 outcome 拆成每个骰子的点数，每个点数在 1 到 sides 之间
    let rolls : Array[Int32] = []
    let mut rest = outcome
    for _ in 0..<count {
      rolls.push(rest % sides + 1)
      rest = rest / sides
    }
    sort_ascending(rolls)
    let mut sum = 0
    if highest {
      // 保留最高：排好后取最后 keep 个
      for i in (count - keep)..<count {
        sum = sum + rolls[i]
      }
    } else {
      // 保留最低：排好后取最前 keep 个
      for i in 0..<keep {
        sum = sum + rolls[i]
      }
    }
    ways[sum] = ways[sum] + 1
  }
  let result : Array[(Int32, Int32)] = []
  for sum in 0..<ways.length() {
    if ways[sum] != 0 {
      result.push((sum, ways[sum]))
    }
  }
  Some(result)
}

///|
/// 用大整数算出 NdM 的每个总和各有多少种掷法。
/// 骰子很多时，掷法数量会超过普通整数能存的范围，所以这里用大整数。
/// 用前缀和来算，避免每个总和都把各个面数重新加一遍。
fn distribution_ndm_big(count : Int32, sides : Int32) -> Array[BigInt] {
  let max_sum = count * sides
  let mut current : Array[BigInt] = []
  for _ in 0..<(max_sum + 1) {
    current.push(BigInt::from_int(0))
  }
  current[0] = BigInt::from_int(1)
  for _ in 0..<count {
    // prefix[i] 是 current[0] 到 current[i] 的总和
    let prefix : Array[BigInt] = []
    let mut running = BigInt::from_int(0)
    for sum in 0..<(max_sum + 1) {
      running = running + current[sum]
      prefix.push(running)
    }
    let next : Array[BigInt] = []
    for sum in 0..<(max_sum + 1) {
      // 新掷出的点数在 1 到 sides 之间，所以看前面 sides 个位置
      let right = sum - 1
      let left = sum - sides - 1
      let mut ways = BigInt::from_int(0)
      if right >= 0 {
        ways = prefix[right]
        if left >= 0 {
          ways = ways - prefix[left]
        }
      }
      next.push(ways)
    }
    current = next
  }
  current
}

///|
/// 算出不带保留的骰子表达式，每个总和各有多少种掷法，数量用大整数。
/// 支持 "2d6"、"2d6+3"、"2d6-1"。写法不对时返回 None。
fn distribution_plain_big(expr : String) -> Array[(Int32, BigInt)]? {
  match parse_ndm_mod(expr) {
    None => None
    Some((count, sides, modifier)) => {
      let ways = distribution_ndm_big(count, sides)
      let result : Array[(Int32, BigInt)] = []
      for sum in 0..<ways.length() {
        if !ways[sum].is_zero() {
          result.push((sum + modifier, ways[sum]))
        }
      }
      Some(result)
    }
  }
}

///|
/// 算出普通写法或保留写法的概率分布，数量用大整数。
/// 保留写法的掷法不会超过 100 万种，所以直接把原来的数量转成大整数。
fn distribution_big(expr : String) -> Array[(Int32, BigInt)]? {
  match parse_ndm_keep(expr) {
    Some((count, sides, keep, highest)) =>
      match distribution_keep(count, sides, keep, highest) {
        None => None
        Some(rows) =>
          Some(rows.map(fn(row) { (row.0, BigInt::from_int(row.1)) }))
      }
    None => distribution_plain_big(expr)
  }
}

///|
/// 把概率分布整理成一段可以直接打印的文字。
/// 每一行写出总和、有多少种掷法，以及大约占百分之多少。
/// 写法不对时返回 None。
pub fn format_distribution(expr : String) -> String? {
  match distribution_big(expr) {
    None => None
    Some(rows) => {
      let mut total = BigInt::from_int(0)
      for row in rows {
        let (_sum, ways) = row
        total = total + ways
      }
      // 掷法数量超过 15 位时，不再写出掷法数量，只写百分比
      let mut hide_counts = rx_count_too_long(total)
      for row in rows {
        if rx_count_too_long(row.1) {
          hide_counts = true
        }
      }
      let text = StringBuilder()
      if hide_counts {
        text.write_string(expr + " 的概率分布：")
      } else {
        text.write_string(
          expr +
          " 的概率分布，一共 " +
          total.to_string() +
          " 种掷法：",
        )
      }
      for row in rows {
        let (sum, ways) = row
        text.write_string("\n  总和 " + sum.to_string() + "：")
        if !hide_counts {
          text.write_string(ways.to_string() + " 种，")
        }
        text.write_string("约 " + rx_percent_tenths(ways, total))
      }
      Some(text.to_string())
    }
  }
}
