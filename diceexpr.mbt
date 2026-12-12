// 这是放库代码的主文件。
// 今天先写：读懂 NdM，比如 2d6。

///|
/// 把一段只含数字的文字变成正整数。
/// 空文字、含有数字以外的字符、或者结果是 0，都算失败，返回 None。
fn parse_positive(text : StringView) -> Int? {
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
pub fn parse_ndm(expr : String) -> (Int, Int)? {
  match expr.split_once("d") {
    None => None
    Some((left, right)) =>
      match (parse_positive(left), parse_positive(right)) {
        (Some(count), Some(sides)) => Some((count, sides))
        _ => None
      }
  }
}

///|
/// 掷一个 M 面骰，结果是 1 到 M。
fn roll_one(sides : Int) -> Int {
  @random.int32(limit=sides) + 1
}

///|
/// 读懂 NdM，并掷出这些骰子的点数总和。
/// 例如 "2d6" 会掷 2 个 6 面骰，把两个点数加起来。
/// 写法不对时返回 None。
pub fn roll_ndm(expr : String) -> Int? {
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
pub fn parse_ndm_mod(expr : String) -> (Int, Int, Int)? {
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
            (Some((count, sides)), Some(modifier)) => Some((count, sides, -modifier))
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
pub fn roll_ndm_mod(expr : String) -> Int? {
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