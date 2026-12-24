///|
/// 混合运算表达式里的一个记号。
priv enum ExprToken {
  ExNum(Int32)
  ExDice(String)
  ExPlus
  ExMinus
  ExStar
  ExSlash
  ExLParen
  ExRParen
}

///|
/// 取出字符串第 i 个字符的编号。
fn expr_code(text : String, i : Int32) -> Int32 {
  text[i].to_int()
}

///|
/// 判断编号是不是数字 0 到 9。
fn expr_is_digit(code : Int32) -> Bool {
  code >= 48 && code <= 57
}

///|
/// 从 start 开始读一串数字，返回 (数值, 读完后的位置)。
/// 没有数字、或者数字超过 100000 时返回 None。
fn expr_read_number(text : String, start : Int32) -> (Int32, Int32)? {
  let len = text.length()
  let mut i = start
  let mut value = 0
  while i < len && expr_is_digit(expr_code(text, i)) {
    value = value * 10 + (expr_code(text, i) - 48)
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
/// 把混合运算表达式拆成记号。
/// 支持空格、大写 D、整数、骰子、成功计数、加、减、乘、除和括号。
/// 遇到不认识的字符时返回 None。
fn expr_tokenize(expr : String) -> Array[ExprToken]? {
  let tokens : Array[ExprToken] = []
  let len = expr.length()
  let mut i = 0
  while i < len {
    let code = expr_code(expr, i)
    if code == 32 || code == 9 {
      // 空格和 Tab 直接跳过
      i = i + 1
    } else if expr_is_digit(code) {
      match expr_read_number(expr, i) {
        None => return None
        Some((_, after_count)) => {
          let mut j = after_count
          if j < len && (expr_code(expr, j) == 100 || expr_code(expr, j) == 68) {
            // 后面跟着 d 或 D，说明这是骰子
            j = j + 1
            match expr_read_number(expr, j) {
              None => return None
              Some((_, after_sides)) => {
                j = after_sides
                // 可选的 kh 或 kl，后面再跟保留个数
                let keep_mark = if j < len { expr_code(expr, j) } else { 0 }
                let keep_side = if j + 1 < len {
                  expr_code(expr, j + 1)
                } else {
                  0
                }
                if j + 1 < len &&
                  (keep_mark == 107 || keep_mark == 75) &&
                  (
                    keep_side == 104 ||
                    keep_side == 72 ||
                    keep_side == 108 ||
                    keep_side == 76
                  ) {
                  match expr_read_number(expr, j + 2) {
                    None => return None
                    Some((_, after_keep)) => j = after_keep
                  }
                }
                // 可选的成功计数：比较符号 >=、>、<=、<、= 或 ==，后面跟目标点数
                // 比较符号前面可以有空格。先往后看，不急着跳过空格，
                // 这样没有成功计数时，骰子记号后面的空格不会被算进骰子里
                let mut k = j
                while k < len &&
                      (expr_code(expr, k) == 32 || expr_code(expr, k) == 9) {
                  k = k + 1
                }
                let cmp = if k < len { expr_code(expr, k) } else { 0 }
                if cmp == 60 || cmp == 62 || cmp == 61 {
                  j = k
                }
                if cmp == 60 || cmp == 62 || cmp == 61 {
                  j = j + 1
                  if j < len && expr_code(expr, j) == 61 {
                    // >=、<= 或 == 的第二个符号
                    j = j + 1
                  }
                  // 目标点数前面也可以有空格
                  while j < len &&
                        (expr_code(expr, j) == 32 || expr_code(expr, j) == 9) {
                    j = j + 1
                  }
                  match expr_read_target(expr, j) {
                    None => return None
                    Some((_, after_target)) => j = after_target
                  }
                }
                // 可选的重掷 r、ro、rr 和爆骰 !，它们和 kh、kl、成功计数可以按任意顺序出现。
                // 这里只负责把这些后缀算进骰子记号，写得对不对交给后面的解析。
                // 后缀前面可以有空格，先往后看，不急着跳过空格
                let mut scanning = true
                while scanning {
                  let mut k = j
                  while k < len &&
                        (expr_code(expr, k) == 32 || expr_code(expr, k) == 9) {
                    k = k + 1
                  }
                  let c = if k < len { expr_code(expr, k) } else { 0 }
                  let c1 = if k + 1 < len { expr_code(expr, k + 1) } else { 0 }
                  if c == 114 || c == 82 {
                    // r、ro 或 rr，后面是条件
                    j = k + 1
                    if c1 == 114 || c1 == 82 || c1 == 111 || c1 == 79 {
                      j = j + 1
                    }
                    match expr_scan_condition(expr, j) {
                      None => return None
                      Some(after) => j = after
                    }
                  } else if c == 33 {
                    // !，后面可以跟条件
                    j = k + 1
                    let n = if j < len { expr_code(expr, j) } else { 0 }
                    if expr_is_digit(n) || n == 60 || n == 62 || n == 61 {
                      match expr_scan_condition(expr, j) {
                        None => return None
                        Some(after) => j = after
                      }
                    }
                  } else if (c == 107 || c == 75) &&
                    (c1 == 104 || c1 == 72 || c1 == 108 || c1 == 76) {
                    // 写在后面的 kh 或 kl
                    match expr_read_number(expr, k + 2) {
                      None => return None
                      Some((_, after_keep)) => j = after_keep
                    }
                  } else if (c == 97 || c == 65 || c == 100 || c == 68) &&
                    k + 2 < len &&
                    (
                      (
                        (c == 97 || c == 65) &&
                        (c1 == 100 || c1 == 68) &&
                        (
                          expr_code(expr, k + 2) == 118 ||
                          expr_code(expr, k + 2) == 86
                        )
                      ) ||
                      (
                        (c == 100 || c == 68) &&
                        (c1 == 105 || c1 == 73) &&
                        (
                          expr_code(expr, k + 2) == 115 ||
                          expr_code(expr, k + 2) == 83
                        )
                      )
                    ) {
                    // 优势 adv 或劣势 dis
                    j = k + 3
                  } else if c == 60 || c == 62 || c == 61 {
                    // 写在后面的成功计数
                    match expr_scan_condition(expr, k) {
                      None => return None
                      Some(after) => j = after
                    }
                  } else {
                    scanning = false
                  }
                }
                let dice = expr[i:j]
                  .to_owned()
                  .replace_all(old="D", new="d")
                  .replace_all(old="K", new="k")
                  .replace_all(old="H", new="h")
                  .replace_all(old="L", new="l")
                  .replace_all(old="R", new="r")
                  .replace_all(old="O", new="o")
                tokens.push(ExDice(dice))
                i = j
              }
            }
          } else {
            match expr_read_number(expr, i) {
              None => return None
              Some((value, _)) => tokens.push(ExNum(value))
            }
            i = j
          }
        }
      }
    } else if (code == 100 || code == 68) &&
      i + 1 < len &&
      expr_is_digit(expr_code(expr, i + 1)) {
      // 省略骰子个数的写法，比如 d20adv，当作 1 个骰子
      let mut j = i + 1
      match expr_read_number(expr, j) {
        None => return None
        Some((_, after_sides)) => j = after_sides
      }
      let mut k = j
      while k < len && (expr_code(expr, k) == 32 || expr_code(expr, k) == 9) {
        k = k + 1
      }
      let c = if k < len { expr_code(expr, k) } else { 0 }
      let c1 = if k + 1 < len { expr_code(expr, k + 1) } else { 0 }
      let c2 = if k + 2 < len { expr_code(expr, k + 2) } else { 0 }
      let is_adv = (c == 97 || c == 65) &&
        (c1 == 100 || c1 == 68) &&
        (c2 == 118 || c2 == 86)
      let is_dis = (c == 100 || c == 68) &&
        (c1 == 105 || c1 == 73) &&
        (c2 == 115 || c2 == 83)
      if is_adv || is_dis {
        j = k + 3
        let dice = "1" + expr[i:j].to_owned().replace_all(old="D", new="d")
        tokens.push(ExDice(dice))
        i = j
      } else {
        return None
      }
    } else if code == 43 {
      tokens.push(ExPlus)
      i = i + 1
    } else if code == 45 {
      tokens.push(ExMinus)
      i = i + 1
    } else if code == 42 {
      tokens.push(ExStar)
      i = i + 1
    } else if code == 47 {
      tokens.push(ExSlash)
      i = i + 1
    } else if code == 40 {
      tokens.push(ExLParen)
      i = i + 1
    } else if code == 41 {
      tokens.push(ExRParen)
      i = i + 1
    } else {
      return None
    }
  }
  Some(tokens)
}

///|
/// 从 start 开始读成功计数的目标点数，返回 (数值, 读完后的位置)。
/// 和普通数字不同，目标点数可以是 0。没有数字或超过 100000 时返回 None。
fn expr_read_target(text : String, start : Int32) -> (Int32, Int32)? {
  let len = text.length()
  let mut i = start
  let mut value = 0
  while i < len && expr_is_digit(expr_code(text, i)) {
    value = value * 10 + (expr_code(text, i) - 48)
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
/// 从 start 开始扫过一个条件：可选的比较符号，后面跟数字，中间可以有空格。
/// 返回读完后的位置。没有数字时返回 None。
fn expr_scan_condition(text : String, start : Int32) -> Int32? {
  let len = text.length()
  let mut j = start
  if j < len &&
    (
      expr_code(text, j) == 60 ||
      expr_code(text, j) == 62 ||
      expr_code(text, j) == 61
    ) {
    j = j + 1
    if j < len && expr_code(text, j) == 61 {
      j = j + 1
    }
  }
  while j < len && (expr_code(text, j) == 32 || expr_code(text, j) == 9) {
    j = j + 1
  }
  match expr_read_target(text, j) {
    None => None
    Some((_, after)) => Some(after)
  }
}

///|
/// 掷一个骰子记号，比如 2d6、4d6kh3 或 6d6>=4。
/// 带成功计数时，结果是成功的骰子个数。
fn expr_roll_dice(dice : String) -> Int32? {
  match roll_advantage(dice) {
    Some(value) => return Some(value)
    None => ()
  }
  match roll_success(dice) {
    Some(successes) => return Some(successes)
    None => ()
  }
  match roll_reroll_explode(dice) {
    Some(value) => return Some(value)
    None => ()
  }
  match parse_ndm_keep(dice) {
    Some(_) => roll_ndm_keep(dice)
    None => roll_ndm(dice)
  }
}

///|
/// 计算混合运算时，一步计算的结果。
priv enum ExprStep {
  /// 算出了结果，第二个数是算完后的位置
  StepOk(Int64, Int32)
  /// 写法不对、括号不配对，或者除以 0
  StepBad
  /// 某一步的结果超出了 32 位整数能存的范围
  StepOverflow
}

///|
/// 判断一个结果是不是在 32 位整数的范围内。
fn expr_fits_int32(value : Int64) -> Bool {
  value >= -2147483648L && value <= 2147483647L
}

///|
/// 读一个基本部分：整数、骰子、括号里的表达式，或者前面带正负号的部分。
fn expr_primary(
  tokens : Array[ExprToken],
  pos : Int32,
  depth : Int32,
) -> ExprStep {
  if depth > 32 || pos >= tokens.length() {
    return StepBad
  }
  match tokens[pos] {
    ExNum(value) => StepOk(value.to_int64(), pos + 1)
    ExDice(dice) =>
      match expr_roll_dice(dice) {
        Some(value) => StepOk(value.to_int64(), pos + 1)
        None => StepBad
      }
    ExPlus => expr_primary(tokens, pos + 1, depth + 1)
    ExMinus =>
      match expr_primary(tokens, pos + 1, depth + 1) {
        StepOk(value, next) =>
          // 先在 64 位整数里取相反数，再检查有没有超出范围
          if expr_fits_int32(-value) {
            StepOk(-value, next)
          } else {
            StepOverflow
          }
        other => other
      }
    ExLParen =>
      match expr_sum(tokens, pos + 1, depth + 1) {
        StepOk(value, next) =>
          if next < tokens.length() && tokens[next] is ExRParen {
            StepOk(value, next + 1)
          } else {
            StepBad
          }
        other => other
      }
    _ => StepBad
  }
}

///|
/// 读乘法和除法。除法是整数除法，除以 0 时失败。
/// 用 64 位整数计算，乘出来的结果超出 32 位整数范围时返回 StepOverflow。
fn expr_product(
  tokens : Array[ExprToken],
  pos : Int32,
  depth : Int32,
) -> ExprStep {
  match expr_primary(tokens, pos, depth) {
    StepOk(first, next) => {
      let mut value = first
      let mut i = next
      let mut failed = StepOk(0L, 0)
      let mut stopped = false
      while !stopped &&
            i < tokens.length() &&
            (tokens[i] is ExStar || tokens[i] is ExSlash) {
        let is_mul = tokens[i] is ExStar
        match expr_primary(tokens, i + 1, depth) {
          StepOk(rhs, after) =>
            if is_mul {
              let product = value * rhs
              if expr_fits_int32(product) {
                value = product
                i = after
              } else {
                failed = StepOverflow
                stopped = true
              }
            } else if rhs == 0L {
              failed = StepBad
              stopped = true
            } else if value == -2147483648L && rhs == -1L {
              // 最小的 32 位整数除以 -1，结果会超出范围
              failed = StepOverflow
              stopped = true
            } else {
              value = value / rhs
              i = after
            }
          other => {
            failed = other
            stopped = true
          }
        }
      }
      if stopped {
        failed
      } else {
        StepOk(value, i)
      }
    }
    other => other
  }
}

///|
/// 读加法和减法。
/// 用 64 位整数计算，加出来或减出来的结果超出 32 位整数范围时返回 StepOverflow。
fn expr_sum(tokens : Array[ExprToken], pos : Int32, depth : Int32) -> ExprStep {
  match expr_product(tokens, pos, depth) {
    StepOk(first, next) => {
      let mut value = first
      let mut i = next
      let mut failed = StepOk(0L, 0)
      let mut stopped = false
      while !stopped &&
            i < tokens.length() &&
            (tokens[i] is ExPlus || tokens[i] is ExMinus) {
        let is_add = tokens[i] is ExPlus
        match expr_product(tokens, i + 1, depth) {
          StepOk(rhs, after) => {
            let result = if is_add { value + rhs } else { value - rhs }
            if expr_fits_int32(result) {
              value = result
              i = after
            } else {
              failed = StepOverflow
              stopped = true
            }
          }
          other => {
            failed = other
            stopped = true
          }
        }
      }
      if stopped {
        failed
      } else {
        StepOk(value, i)
      }
    }
    other => other
  }
}

///|
/// 计算混合运算表达式，并区分算出结果、写法不对和结果超出范围三种情况。
fn expr_eval_step(expr : String) -> ExprStep {
  match expr_tokenize(expr) {
    None => StepBad
    Some(tokens) =>
      if tokens.length() == 0 {
        StepBad
      } else {
        match expr_sum(tokens, 0, 0) {
          StepOk(value, next) =>
            if next == tokens.length() {
              StepOk(value, next)
            } else {
              StepBad
            }
          other => other
        }
      }
  }
}

///|
/// 计算混合运算表达式，比如 "(4d6kh3 + 2) * 2 - 1d4"。
/// 也支持成功计数，比如 "6d6>=4 + 1" 或 "(6d6>=4) * 2"。
/// 支持括号、加、减、乘、除，乘除优先于加减，括号最优先。
/// 除法只保留整数部分。写法不对、括号不配对或除以 0 时返回 None。
/// 计算过程中某一步的结果超出 32 位整数范围时，也返回 None，不会给出错误的数字。
pub fn eval_expr(expr : String) -> Int32? {
  match expr_eval_step(expr) {
    StepOk(value, _) => Some(value.to_int())
    _ => None
  }
}

///|
/// 计算混合运算表达式，一次计算同时给出结果和是不是超出范围。
/// 返回 (结果, 是否因为某一步超出 32 位整数范围而算不出)。
/// 写法不对时结果是 None，第二个值是 false。
pub fn eval_expr_checked(expr : String) -> (Int32?, Bool) {
  match expr_eval_step(expr) {
    StepOk(value, _) => (Some(value.to_int()), false)
    StepOverflow => (None, true)
    StepBad => (None, false)
  }
}
