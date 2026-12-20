// 重掷和爆骰。
// 重掷：比如 4d6r1 表示掷 4 个 6 面骰，掷出 1 的骰子重新掷一次。
// 爆骰：比如 3d6! 表示掷 3 个 6 面骰，掷出最大点数 6 的骰子再掷一次，把新点数加上去。

///|
/// 一个骰子最多重掷多少次、最多爆骰多少次。
/// 有了这个上限，就算条件一直满足（比如 1d1!），也不会一直掷下去。
const RxMaxChain : Int32 = 100

///|
/// 一个重掷或爆骰的骰子表达式。
/// 写法是：NdM，后面可以按任意顺序跟上重掷、爆骰、保留（kh 或 kl）、成功计数。
priv struct RxSpec {
  count : Int32
  sides : Int32
  has_reroll : Bool
  // true 表示一直重掷，直到不再满足条件；false 表示只重掷一次
  reroll_repeat : Bool
  reroll_op : String
  reroll_target : Int32
  has_explode : Bool
  explode_op : String
  explode_target : Int32
  has_keep : Bool
  keep : Int32
  highest : Bool
  has_success : Bool
  success_op : String
  success_target : Int32
}

///|
/// 判断编号是不是数字 0 到 9。
fn rx_is_digit(code : Int32) -> Bool {
  code >= 48 && code <= 57
}

///|
/// 从 start 开始读一串数字，allow_zero 表示能不能是 0。
/// 返回 (数值, 读完后的位置)。没有数字或超过 100000 时返回 None。
fn rx_read_number(
  text : String,
  start : Int32,
  allow_zero : Bool,
) -> (Int32, Int32)? {
  let len = text.length()
  let mut i = start
  let mut value = 0
  while i < len && rx_is_digit(text[i].to_int()) {
    value = value * 10 + (text[i].to_int() - 48)
    if value > 100000 {
      return None
    }
    i = i + 1
  }
  if i == start || (value == 0 && !allow_zero) {
    None
  } else {
    Some((value, i))
  }
}

///|
/// 从 start 开始读一个条件：可选的比较符号 >=、>、<=、<、= 或 ==，后面跟数字。
/// 没写比较符号时，按 = 处理，所以 r1 就是“等于 1”。
/// 返回 (比较方式, 目标点数, 读完后的位置)。写法不对时返回 None。
fn rx_read_condition(text : String, start : Int32) -> (String, Int32, Int32)? {
  let len = text.length()
  let mut i = start
  let code = if i < len { text[i].to_int() } else { 0 }
  let mut op = "="
  if code == 62 || code == 60 || code == 61 {
    // >、 < 或 =
    i = i + 1
    if code == 62 {
      op = ">"
    } else if code == 60 {
      op = "<"
    }
    if i < len && text[i].to_int() == 61 {
      // 第二个符号是 =，组成 >=、<= 或 ==
      if code == 62 {
        op = ">="
      } else if code == 60 {
        op = "<="
      }
      i = i + 1
    }
  }
  match rx_read_number(text, i, true) {
    Some((value, next)) => Some((op, value, next))
    None => None
  }
}

///|
/// 读懂重掷或爆骰的骰子表达式。
/// 例如 "4d6r1"、"4d6rr<3"、"3d6!"、"3d6!>=5"、"4d6r1kh3"、"4d6r1>=4"。
/// 必须带有重掷或爆骰，否则返回 None，交给原来的写法处理。
/// 写法不对、同一种后缀写了两次、保留个数太多、骰子太多时也返回 None。
fn parse_rx(expr : String) -> RxSpec? {
  // 去掉空格和 Tab，大写换成小写
  let text = expr
    .replace_all(old=" ", new="")
    .replace_all(old="	", new="")
    .to_lower()
  let len = text.length()
  let count = match rx_read_number(text, 0, false) {
    Some((value, next)) => {
      if next >= len || text[next].to_int() != 100 {
        return None
      }
      value
    }
    None => return None
  }
  let d_pos = {
    // 找到 d 的位置：个数后面就是 d
    let mut p = 0
    while p < len && rx_is_digit(text[p].to_int()) {
      p = p + 1
    }
    p
  }
  let (sides, after_sides) = match rx_read_number(text, d_pos + 1, false) {
    Some(pair) => pair
    None => return None
  }
  if count > 100 || sides > 1000 {
    return None
  }
  let mut has_reroll = false
  let mut reroll_repeat = false
  let mut reroll_op = "="
  let mut reroll_target = 0
  let mut has_explode = false
  let mut explode_op = ">="
  let mut explode_target = sides
  let mut has_keep = false
  let mut keep = count
  let mut highest = true
  let mut has_success = false
  let mut success_op = ">="
  let mut success_target = 0
  let mut i = after_sides
  while i < len {
    let code = text[i].to_int()
    if code == 114 {
      // r：重掷
      if has_reroll {
        return None
      }
      has_reroll = true
      i = i + 1
      if i < len && text[i].to_int() == 114 {
        // rr：一直重掷
        reroll_repeat = true
        i = i + 1
      } else if i < len && text[i].to_int() == 111 {
        // ro：只重掷一次，和只写 r 一样
        i = i + 1
      }
      match rx_read_condition(text, i) {
        Some((op, target, next)) => {
          reroll_op = op
          reroll_target = target
          i = next
        }
        None => return None
      }
    } else if code == 33 {
      // !：爆骰
      if has_explode {
        return None
      }
      has_explode = true
      i = i + 1
      let next_code = if i < len { text[i].to_int() } else { 0 }
      if rx_is_digit(next_code) ||
        next_code == 60 ||
        next_code == 62 ||
        next_code == 61 {
        // 后面跟了条件，按条件爆骰
        match rx_read_condition(text, i) {
          Some((op, target, next)) => {
            explode_op = op
            explode_target = target
            i = next
          }
          None => return None
        }
      }
      // 否则按默认条件爆骰：掷出最大点数
    } else if code == 107 &&
      i + 1 < len &&
      (text[i + 1].to_int() == 104 || text[i + 1].to_int() == 108) {
      // kh 或 kl：保留
      if has_keep {
        return None
      }
      has_keep = true
      highest = text[i + 1].to_int() == 104
      match rx_read_number(text, i + 2, false) {
        Some((value, next)) => {
          if value > count {
            return None
          }
          keep = value
          i = next
        }
        None => return None
      }
    } else if code == 60 || code == 62 || code == 61 {
      // 比较符号：成功计数
      if has_success {
        return None
      }
      has_success = true
      match rx_read_condition(text, i) {
        Some((op, target, next)) => {
          success_op = op
          success_target = target
          i = next
        }
        None => return None
      }
    } else {
      return None
    }
  }
  if !has_reroll && !has_explode {
    return None
  }
  Some({
    count,
    sides,
    has_reroll,
    reroll_repeat,
    reroll_op,
    reroll_target,
    has_explode,
    explode_op,
    explode_target,
    has_keep,
    keep,
    highest,
    has_success,
    success_op,
    success_target,
  })
}

///|
/// 一个骰子的掷骰过程。
priv struct RxDie {
  // 第一次掷出的点数
  first : Int32
  // 每次重掷后的新点数，按顺序
  rerolls : Array[Int32]
  // 重掷次数达到上限，被迫停下
  reroll_capped : Bool
  // 爆骰加上的点数，每次爆骰一个，已经算上那一次的重掷
  explosions : Array[Int32]
  // 这个骰子的合计点数：重掷后的点数加上所有爆骰点数
  total : Int32
  // 爆骰次数达到上限，被迫停下
  explode_capped : Bool
  // 是否被保留下来参与计算
  mut kept : Bool
}

///|
/// 掷一次，并按重掷规则重掷。
/// 返回 (第一次点数, 每次重掷的新点数, 最后的点数, 是否达到上限)。
fn rx_roll_face(
  sides : Int32,
  spec : RxSpec,
) -> (Int32, Array[Int32], Int32, Bool) {
  let first = roll_one(sides)
  let rerolls : Array[Int32] = []
  let mut face = first
  let mut capped = false
  if spec.has_reroll && is_success(face, spec.reroll_op, spec.reroll_target) {
    if spec.reroll_repeat {
      // 一直重掷，直到不再满足条件，或者达到上限
      while is_success(face, spec.reroll_op, spec.reroll_target) &&
            rerolls.length() < RxMaxChain {
        face = roll_one(sides)
        rerolls.push(face)
      }
      if is_success(face, spec.reroll_op, spec.reroll_target) {
        capped = true
      }
    } else {
      // 只重掷一次，新点数就算还满足条件也照用
      face = roll_one(sides)
      rerolls.push(face)
    }
  }
  (first, rerolls, face, capped)
}

///|
/// 掷一个骰子，处理重掷和爆骰。
fn rx_roll_die(spec : RxSpec) -> RxDie {
  let (first, rerolls, face, reroll_capped) = rx_roll_face(spec.sides, spec)
  let explosions : Array[Int32] = []
  let mut total = face
  let mut explode_capped = false
  if spec.has_explode {
    // 看最后一次掷出的点数是否满足爆骰条件，满足就再掷一次加上去，可以连续爆
    let mut last = face
    while is_success(last, spec.explode_op, spec.explode_target) &&
          explosions.length() < RxMaxChain {
      let (_, _, extra, _) = rx_roll_face(spec.sides, spec)
      explosions.push(extra)
      total = total + extra
      last = extra
    }
    if is_success(last, spec.explode_op, spec.explode_target) {
      explode_capped = true
    }
  }
  {
    first,
    rerolls,
    reroll_capped,
    explosions,
    total,
    explode_capped,
    kept: true,
  }
}

///|
/// 掷出全部骰子，如果有保留，再按合计点数决定留下哪些。
fn rx_roll_all(spec : RxSpec) -> Array[RxDie] {
  let dice : Array[RxDie] = []
  for _ in 0..<spec.count {
    dice.push(rx_roll_die(spec))
  }
  if spec.has_keep && spec.keep < spec.count {
    // 按合计点数从小到大排出骰子的编号
    let order : Array[Int32] = []
    for i in 0..<dice.length() {
      order.push(i)
    }
    for i in 0..<order.length() {
      for j in (i + 1)..<order.length() {
        if dice[order[i]].total > dice[order[j]].total {
          let tmp = order[i]
          order[i] = order[j]
          order[j] = tmp
        }
      }
    }
    for k in 0..<order.length() {
      let drop = if spec.highest {
        k < spec.count - spec.keep
      } else {
        k >= spec.keep
      }
      if drop {
        dice[order[k]].kept = false
      }
    }
  }
  dice
}

///|
/// 算出留下的骰子的结果。
/// 没有成功计数时，是留下的骰子合计点数之和；有成功计数时，是留下的骰子里满足条件的个数。
fn rx_result(dice : Array[RxDie], spec : RxSpec) -> Int32 {
  let mut result = 0
  for die in dice {
    if die.kept {
      if spec.has_success {
        if is_success(die.total, spec.success_op, spec.success_target) {
          result = result + 1
        }
      } else {
        result = result + die.total
      }
    }
  }
  result
}

///|
/// 掷重掷或爆骰的骰子表达式，返回结果。
/// 例如 "4d6r1" 掷 4 个 6 面骰，掷出 1 的重掷一次，返回点数总和。
/// "3d6!" 掷 3 个 6 面骰，掷出 6 的再掷一次并加上去，返回总和。
/// 带成功计数时，返回成功的骰子个数。
/// 没有重掷或爆骰，或者写法不对时，返回 None。
pub fn roll_reroll_explode(expr : String) -> Int32? {
  match parse_rx(expr) {
    None => None
    Some(spec) => Some(rx_result(rx_roll_all(spec), spec))
  }
}

///|
/// 判断表达式是不是写法正确的重掷或爆骰表达式。
/// 空格和大写字母不影响判断。
pub fn is_reroll_explode(expr : String) -> Bool {
  parse_rx(expr) is Some(_)
}

///|
/// 把比较条件写成文字，比如 ">=4"。
fn rx_condition_text(op : String, target : Int32) -> String {
  op + target.to_string()
}

///|
/// 把一个骰子的过程写成文字。
/// 例如 "1→4"（掷出 1，重掷成 4），"6+6+2"（掷出 6，爆骰两次得到 6 和 2）。
fn rx_die_text(die : RxDie, spec : RxSpec) -> String {
  let mut text = die.first.to_string()
  for value in die.rerolls {
    text = text + "→" + value.to_string()
  }
  for value in die.explosions {
    // 爆骰加上的点数如果是负数，写成 - 号，免得出现 +-
    if value < 0 {
      text = text + value.to_string()
    } else {
      text = text + "+" + value.to_string()
    }
  }
  // 经过重掷或爆骰后，点数不止一个，就把合计写在括号里
  if die.rerolls.length() > 0 || die.explosions.length() > 0 {
    text = if die.rerolls.length() > 0 && die.explosions.length() > 0 {
      "(" + text + "=" + die.total.to_string() + ")"
    } else if die.explosions.length() > 0 {
      text + "=" + die.total.to_string()
    } else {
      text
    }
  }
  if spec.has_keep && !die.kept {
    text = text + "(丢)"
  }
  text
}

///|
/// 掷重掷或爆骰的骰子表达式，并把过程写成一段说明。
/// 说明里写出每个骰子的点数、重掷和爆骰的过程、保留的情况，以及最后的结果。
/// 没有重掷或爆骰，或者写法不对时，返回 None。
pub fn explain_reroll_explode(expr : String) -> String? {
  match parse_rx(expr) {
    None => None
    Some(spec) => {
      let dice = rx_roll_all(spec)
      let shown : Array[String] = []
      let mut rerolled = 0
      let mut exploded = 0
      let mut capped = false
      for die in dice {
        shown.push(rx_die_text(die, spec))
        if die.rerolls.length() > 0 {
          rerolled = rerolled + 1
        }
        if die.explosions.length() > 0 {
          exploded = exploded + 1
        }
        if die.reroll_capped || die.explode_capped {
          capped = true
        }
      }
      let mut text = expr + "：掷出 "
      for i in 0..<shown.length() {
        if i > 0 {
          text = text + ", "
        }
        text = text + shown[i]
      }
      if spec.has_reroll {
        let word = if spec.reroll_repeat {
          "一直重掷"
        } else {
          "重掷一次"
        }
        text = text +
          "；" +
          word +
          "满足 " +
          rx_condition_text(spec.reroll_op, spec.reroll_target) +
          " 的骰子，有 " +
          rerolled.to_string() +
          " 个重掷了（→ 后面是重掷出的点数）"
      }
      if spec.has_explode {
        text = text +
          "；满足 " +
          rx_condition_text(spec.explode_op, spec.explode_target) +
          " 就爆骰，有 " +
          exploded.to_string() +
          " 个爆骰了（+ 后面是爆骰加上的点数）"
      }
      if capped {
        text = text +
          "；达到上限 " +
          RxMaxChain.to_string() +
          " 次，停止继续掷"
      }
      if spec.has_keep {
        let word = if spec.highest { "保留最高" } else { "保留最低" }
        let kept : Array[Int32] = []
        for die in dice {
          if die.kept {
            kept.push(die.total)
          }
        }
        sort_ascending(kept)
        text = text +
          "；" +
          word +
          " " +
          spec.keep.to_string() +
          " 个，留下 " +
          join_rolls(kept)
      }
      let result = rx_result(dice, spec)
      if spec.has_success {
        let hit : Array[Int32] = []
        for die in dice {
          if die.kept &&
            is_success(die.total, spec.success_op, spec.success_target) {
            hit.push(die.total)
          }
        }
        text = text +
          "；满足 " +
          rx_condition_text(spec.success_op, spec.success_target) +
          " 的有 " +
          hit.length().to_string() +
          " 个"
        if hit.length() > 0 {
          text = text + "（" + join_rolls(hit) + "）"
        }
        text = text + "；成功 " + result.to_string() + " 个"
      } else {
        text = text + "；总和 " + result.to_string()
      }
      Some(text)
    }
  }
}
