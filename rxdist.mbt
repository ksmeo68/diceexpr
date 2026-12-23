// 重掷和爆骰的精确概率分布。
// 在命令行最前面写 dist，就能看到重掷或爆骰表达式每种结果有多少种掷法。
// 例如：dist 4d6r1、dist "3d6!"
// 统计功能 stats 也用这里算出的分布。
//
// 算法：分两步。
// 1. 先算出一个骰子经过重掷和爆骰后，合计点数的分布。
//    每次基础掷骰有 sides 种可能。一个骰子最多用 rx_rolls_per_die 次基础掷骰，
//    所以统一按“每个骰子用满这么多次基础掷骰”来数，没用到的掷骰结果随便是多少都算进去。
//    这样每种结果的掷法数量都是整数。
// 2. 再把多个骰子合起来。
//    没有保留时，把每个骰子的分布卷积起来；有成功计数时，先算出一个骰子成功的概率，再按二项分布合并。
//    有保留时，按点数从高到低（kh）或从低到高（kl）依次考虑每个点数，
//    用状态（已经考虑过的骰子个数，留下的骰子的结果合计）做动态规划。
// 掷法数量用大整数，避免 32 位或 64 位整数溢出。

///|
/// 动态规划里一共保存多少个状态，超过就不算了。
const RxDistMaxStates : Int64 = 4000000L

///|
/// 动态规划里一共做多少次转移，超过就不算了。
const RxDistMaxSteps : Int64 = 30000000000L

///|
/// 最多输出多少行结果。
const RxDistMaxRows : Int64 = 200000L

///|
/// 重掷和爆骰分布的计算结果。
pub(all) enum RxDistResult {
  /// 不是重掷或爆骰表达式，或者写法不对
  NotRx
  /// 表达式太大，算不出分布
  TooBig
  /// 算出来了：(结果, 掷法数量)，按结果从小到大排列，还有是不是成功计数
  RxRows(Array[(Int32, BigInt)], Bool)
}

///|
/// 一个骰子决定一个点数时，最多用几次基础掷骰。
fn rx_rolls_per_face(spec : RxSpec) -> Int32 {
  if !spec.has_reroll {
    1
  } else if spec.reroll_repeat {
    RxMaxChain + 1
  } else {
    2
  }
}

///|
/// 大整数的幂，指数不小于 0。
fn rx_pow_big(base : BigInt, exp : Int32) -> BigInt {
  let mut result = BigInt::from_int(1)
  for _ in 0..<exp {
    result = result * base
  }
  result
}

///|
/// 算出一个点数经过重掷后，每个点数各有多少种掷法。
/// 返回的数组下标就是点数，按每个点数用满 rx_rolls_per_face 次基础掷骰来数。
fn rx_face_counts(spec : RxSpec) -> Array[BigInt] {
  let sides = spec.sides
  let counts : Array[BigInt] = []
  for _ in 0..<(sides + 1) {
    counts.push(BigInt::from_int(0))
  }
  if !spec.has_reroll {
    for face in 1..<(sides + 1) {
      counts[face] = BigInt::from_int(1)
    }
    return counts
  }
  // 满足重掷条件的点数有几个
  let mut triggers = 0
  for face in 1..<(sides + 1) {
    if is_success(face, spec.reroll_op, spec.reroll_target) {
      triggers = triggers + 1
    }
  }
  if !spec.reroll_repeat {
    // 只重掷一次：用满 2 次基础掷骰。
    // 第一次就不满足条件时，第二次随便掷，照样算进去。
    for face in 1..<(sides + 1) {
      if is_success(face, spec.reroll_op, spec.reroll_target) {
        // 只能是第一次满足条件，第二次掷出这个点数
        counts[face] = BigInt::from_int(triggers)
      } else {
        // 第一次就是这个点数，或者第一次满足条件、第二次掷出这个点数
        counts[face] = BigInt::from_int(sides + triggers)
      }
    }
    return counts
  }
  // 一直重掷：最多重掷 RxMaxChain 次，一共最多 RxMaxChain + 1 次基础掷骰。
  // 最后停在不满足条件的点数上：前面连续几次都满足条件，这一次不满足，后面没用到的掷骰随便。
  // 最后停在满足条件的点数上：每一次都满足条件。
  let last = RxMaxChain
  let mut stop_weight = BigInt::from_int(0)
  for k in 0..<(last + 1) {
    // k 次满足条件后，第 k + 1 次不满足，剩下 last - k 次没用到
    stop_weight = stop_weight +
      rx_pow_big(BigInt::from_int(triggers), k) *
      rx_pow_big(BigInt::from_int(sides), last - k)
  }
  let all_trigger = rx_pow_big(BigInt::from_int(triggers), last)
  for face in 1..<(sides + 1) {
    if is_success(face, spec.reroll_op, spec.reroll_target) {
      counts[face] = all_trigger
    } else {
      counts[face] = stop_weight
    }
  }
  counts
}

///|
/// 算出一个骰子的合计点数分布。
/// 返回的数组下标就是合计点数，按每个骰子用满 rx_rolls_per_die 次基础掷骰来数。
fn rx_die_counts(spec : RxSpec) -> Array[BigInt] {
  let faces = rx_face_counts(spec)
  let sides = spec.sides
  if !spec.has_explode {
    return faces
  }
  // 每个点数的掷法总数
  let per_face = rx_pow_big(BigInt::from_int(sides), rx_rolls_per_face(spec))
  // 预先算好没用到的点数的倍数 per_face^u，不用每次重新算
  let pad : Array[BigInt] = [BigInt::from_int(1)]
  for _ in 0..<RxMaxChain {
    pad.push(pad[pad.length() - 1] * per_face)
  }
  let max_total = sides * (RxMaxChain + 1)
  let done : Array[BigInt] = []
  let mut cont : Array[BigInt] = []
  for _ in 0..<(max_total + 1) {
    done.push(BigInt::from_int(0))
    cont.push(BigInt::from_int(0))
  }
  // cont[v]：已经掷了若干个点数，合计为 v，最后一个点数满足爆骰条件，还要继续爆
  for face in 1..<(sides + 1) {
    if is_success(face, spec.explode_op, spec.explode_target) {
      cont[face] = faces[face]
    } else {
      // 只用了 1 个点数，剩下 RxMaxChain 个点数没用到
      done[face] = faces[face] * pad[RxMaxChain]
    }
  }
  let mut top = sides
  for step in 1..<(RxMaxChain + 1) {
    let next : Array[BigInt] = []
    for _ in 0..<(max_total + 1) {
      next.push(BigInt::from_int(0))
    }
    let mut next_top = 0
    for total in 0..<(top + 1) {
      let c = cont[total]
      if !c.is_zero() {
        for face in 1..<(sides + 1) {
          let sum = total + face
          let add = c * faces[face]
          if step < RxMaxChain &&
            is_success(face, spec.explode_op, spec.explode_target) {
            next[sum] = next[sum] + add
            if sum > next_top {
              next_top = sum
            }
          } else {
            // 已经用了 step + 1 个点数，剩下的没用到
            let unused = RxMaxChain - step
            done[sum] = done[sum] + add * pad[unused]
          }
        }
      }
    }
    cont = next
    top = next_top
  }
  done
}

///|
/// 预先算好二项式系数 C(n, k)，n 不超过 count。
fn rx_binomials(count : Int32) -> Array[Array[BigInt]] {
  let table : Array[Array[BigInt]] = []
  for n in 0..<(count + 1) {
    let row : Array[BigInt] = []
    for k in 0..<(n + 1) {
      if k == 0 || k == n {
        row.push(BigInt::from_int(1))
      } else {
        row.push(table[n - 1][k - 1] + table[n - 1][k])
      }
    }
    table.push(row)
  }
  table
}

///|
/// 没有保留时，把多个骰子合起来。
/// 返回的数组下标就是结果。算不过来时返回 None。
fn rx_combine_plain(die : Array[BigInt], spec : RxSpec) -> Array[BigInt]? {
  let n = spec.count
  if spec.has_success {
    // 每个骰子要么成功要么失败，成功个数服从二项分布
    let mut yes = BigInt::from_int(0)
    let mut no = BigInt::from_int(0)
    for total in 0..<die.length() {
      if !die[total].is_zero() {
        if is_success(total, spec.success_op, spec.success_target) {
          yes = yes + die[total]
        } else {
          no = no + die[total]
        }
      }
    }
    let binom = rx_binomials(n)
    let rows : Array[BigInt] = []
    for k in 0..<(n + 1) {
      rows.push(binom[n][k] * rx_pow_big(yes, k) * rx_pow_big(no, n - k))
    }
    return Some(rows)
  }
  // 卷积：一个骰子一个骰子地加进去
  let nonzero : Array[Int32] = []
  for total in 0..<die.length() {
    if !die[total].is_zero() {
      nonzero.push(total)
    }
  }
  let mut max_die = 0
  if nonzero.length() > 0 {
    max_die = nonzero[nonzero.length() - 1]
  }
  let nl = n.to_int64()
  let max_sum = nl * max_die.to_int64()
  if max_sum + 1L > RxDistMaxRows {
    return None
  }
  if nl * max_sum * nonzero.length().to_int64() > RxDistMaxSteps * 4L {
    return None
  }
  let mut current : Array[BigInt] = [BigInt::from_int(1)]
  for _ in 0..<n {
    let next : Array[BigInt] = []
    for _ in 0..<(current.length() + max_die) {
      next.push(BigInt::from_int(0))
    }
    for sum in 0..<current.length() {
      let c = current[sum]
      if !c.is_zero() {
        for v in nonzero {
          next[sum + v] = next[sum + v] + c * die[v]
        }
      }
    }
    current = next
  }
  Some(current)
}

///|
/// 有保留时，把多个骰子合起来。
/// 返回的数组下标就是结果。算不过来时返回 None。
fn rx_combine_keep(die : Array[BigInt], spec : RxSpec) -> Array[BigInt]? {
  let n = spec.count
  let keep = spec.keep
  // 按考虑的先后顺序排列点数：kh 从高到低，kl 从低到高
  let values : Array[Int32] = []
  if spec.highest {
    let mut v = die.length() - 1
    while v >= 0 {
      if !die[v].is_zero() {
        values.push(v)
      }
      v = v - 1
    }
  } else {
    for v in 0..<die.length() {
      if !die[v].is_zero() {
        values.push(v)
      }
    }
  }
  let m = values.length()
  // 每个点数作为结果时贡献多少：成功计数时是 0 或 1，否则就是点数本身
  let contrib : Array[Int32] = values.map(fn(v) {
    if spec.has_success {
      if is_success(v, spec.success_op, spec.success_target) {
        1
      } else {
        0
      }
    } else {
      v
    }
  })
  // 结果的最大值
  let mut max_result = 0
  if spec.has_success {
    max_result = keep
  } else {
    let mut best = 0
    for c in contrib {
      if c > best {
        best = c
      }
    }
    if keep.to_int64() * best.to_int64() + 1L > RxDistMaxRows {
      return None
    }
    max_result = keep * best
  }
  let width = max_result + 1
  if (n + 1).to_int64() * width.to_int64() > RxDistMaxStates {
    return None
  }
  let binom = rx_binomials(n)
  // states[a]：已经有 a 个骰子的点数被考虑过的那些状态，下标是留下的骰子的结果合计
  let mut states : Array[Array[BigInt]] = []
  for _ in 0..<(n + 1) {
    let row : Array[BigInt] = []
    for _ in 0..<width {
      row.push(BigInt::from_int(0))
    }
    states.push(row)
  }
  states[0][0] = BigInt::from_int(1)
  let result : Array[BigInt] = []
  for _ in 0..<width {
    result.push(BigInt::from_int(0))
  }
  let mut steps = 0L
  for i in 0..<m {
    let w = die[values[i]]
    let next : Array[Array[BigInt]] = []
    for _ in 0..<(n + 1) {
      let row : Array[BigInt] = []
      for _ in 0..<width {
        row.push(BigInt::from_int(0))
      }
      next.push(row)
    }
    for a in 0..<(n + 1) {
      let remaining = n - a
      // 这个状态有没有内容
      let mut used = false
      for r in 0..<width {
        if !states[a][r].is_zero() {
          used = true
          break
        }
      }
      if used {
        for c in 0..<(remaining + 1) {
          steps = steps + width.to_int64()
          if steps > RxDistMaxSteps {
            return None
          }
          // 这些骰子里有几个会被留下：已经留下的个数是 min(a, keep)
          let already_kept = if a < keep { a } else { keep }
          let room = keep - already_kept
          let taken = if c < room { c } else { room }
          let add = taken * contrib[i]
          let weight = binom[remaining][c] * rx_pow_big(w, c)
          let b = a + c
          if b == n {
            // 所有骰子都考虑完了
            for r in 0..<width {
              let s = states[a][r]
              if !s.is_zero() {
                result[r + add] = result[r + add] + s * weight
              }
            }
          } else if c < remaining {
            // 还有骰子没考虑，它们的点数排在后面
            for r in 0..<width {
              let s = states[a][r]
              if !s.is_zero() {
                next[b][r + add] = next[b][r + add] + s * weight
              }
            }
          }
          // c == remaining 但 b != n 不会发生
        }
      }
    }
    states = next
    // 把还没算完的状态和已经算出的结果一起约分，比例不变，但大整数会小很多，算得更快
    if i + 1 < m {
      rx_reduce_keep(states, result)
    }
  }
  Some(result)
}

///|
/// 把保留的动态规划里所有状态和结果一起除以它们的最大公约数。
/// 所有数量都除以同一个数，最后各个结果之间的比例不变。
fn rx_reduce_keep(
  states : Array[Array[BigInt]],
  result : Array[BigInt],
) -> Unit {
  let mut g = BigInt::from_int(0)
  for x in result {
    if !x.is_zero() {
      g = rx_gcd(g, x)
      if g == BigInt::from_int(1) {
        return
      }
    }
  }
  for row in states {
    for x in row {
      if !x.is_zero() {
        g = rx_gcd(g, x)
        if g == BigInt::from_int(1) {
          return
        }
      }
    }
  }
  if g > BigInt::from_int(1) {
    for r in 0..<result.length() {
      if !result[r].is_zero() {
        result[r] = result[r] / g
      }
    }
    for row in states {
      for r in 0..<row.length() {
        if !row[r].is_zero() {
          row[r] = row[r] / g
        }
      }
    }
  }
}

///|
/// 有保留，并且一个骰子的掷法数量只有两种不同的值时，用这个方法把多个骰子合起来。
/// 比如一直重掷时，一种点数的掷法数量是 1，其他点数是一个很大的数。
/// 这时不直接用大整数算，而是把每个状态记成一个多项式：
/// 多项式里 x^j 的系数，表示这个状态里有 j 个骰子取了第二种掷法数量。
/// 这样中间只需要乘二项式系数，数字小得多。最后再把两种掷法数量代入多项式，得到真正的掷法数量。
/// 返回的数组下标就是结果。算不过来时返回 None。
fn rx_combine_keep_poly(
  die : Array[BigInt],
  spec : RxSpec,
  wa : BigInt,
  wb : BigInt,
) -> Array[BigInt]? {
  let n = spec.count
  let keep = spec.keep
  let values : Array[Int32] = []
  if spec.highest {
    let mut v = die.length() - 1
    while v >= 0 {
      if !die[v].is_zero() {
        values.push(v)
      }
      v = v - 1
    }
  } else {
    for v in 0..<die.length() {
      if !die[v].is_zero() {
        values.push(v)
      }
    }
  }
  let m = values.length()
  let contrib : Array[Int32] = values.map(fn(v) {
    if spec.has_success {
      if is_success(v, spec.success_op, spec.success_target) {
        1
      } else {
        0
      }
    } else {
      v
    }
  })
  let mut max_result = 0
  if spec.has_success {
    max_result = keep
  } else {
    let mut best = 0
    for c in contrib {
      if c > best {
        best = c
      }
    }
    if keep.to_int64() * best.to_int64() + 1L > RxDistMaxRows {
      return None
    }
    max_result = keep * best
  }
  let width = max_result + 1
  if (n + 1).to_int64() * width.to_int64() > RxDistMaxStates {
    return None
  }
  let binom = rx_binomials(n)
  let zero = BigInt::from_int(0)
  // 每个状态 (a, r) 存一个多项式，pdeg 是已经考虑过的骰子里取第二种掷法数量的最多个数。
  // 只保存用得到的系数，系数全是 0 的状态不保存，这样不用反复分配和检查大片的 0。
  let key = fn(a : Int32, r : Int32) -> Int32 { a * width + r }
  let size = (n + 1) * width
  let mut states : Array[Array[BigInt]] = []
  for _ in 0..<size {
    states.push([])
  }
  states[0] = [BigInt::from_int(1)]
  let result : Array[Array[BigInt]] = []
  for _ in 0..<width {
    result.push([])
  }
  // 把 poly 乘以 mult 后，按下标移动 shift，加到 target 里
  let add_poly = fn(
    target : Array[BigInt],
    poly : Array[BigInt],
    mult : BigInt,
    shift : Int32,
  ) -> Array[BigInt] {
    // 系数最多有 n + 1 个，一开始就准备好，避免反复复制
    let out = if target.length() > n {
      target
    } else {
      let bigger : Array[BigInt] = []
      for _ in 0..<(n + 1) {
        bigger.push(zero)
      }
      for j in 0..<target.length() {
        bigger[j] = target[j]
      }
      bigger
    }
    for j in 0..<poly.length() {
      let s = poly[j]
      if !s.is_zero() {
        out[j + shift] = out[j + shift] + s * mult
      }
    }
    out
  }
  let mut steps = 0L
  for i in 0..<m {
    // 这个点数的掷法数量是不是第二种
    let is_b = die[values[i]] == wb
    let next : Array[Array[BigInt]] = []
    for _ in 0..<size {
      next.push([])
    }
    for k0 in 0..<size {
      let poly = states[k0]
      if poly.length() > 0 {
        let a = k0 / width
        let r = k0 % width
        let remaining = n - a
        if true {
          for c in 0..<(remaining + 1) {
            steps = steps + poly.length().to_int64()
            if steps > RxDistMaxSteps {
              return None
            }
            let already_kept = if a < keep { a } else { keep }
            let room = keep - already_kept
            let taken = if c < room { c } else { room }
            let add = taken * contrib[i]
            let mult = binom[remaining][c]
            let shift = if is_b { c } else { 0 }
            let b = a + c
            if b == n {
              result[r + add] = add_poly(result[r + add], poly, mult, shift)
            } else if c < remaining {
              let k = key(b, r + add)
              next[k] = add_poly(next[k], poly, mult, shift)
            }
          }
        }
      }
    }
    states = next
  }
  // 代入两种掷法数量：一共 n 个骰子，其中 j 个取第二种
  let pow_a : Array[BigInt] = []
  let pow_b : Array[BigInt] = []
  for j in 0..<(n + 1) {
    pow_a.push(rx_pow_big(wa, j))
    pow_b.push(rx_pow_big(wb, j))
  }
  let out : Array[BigInt] = []
  for r in 0..<width {
    let mut sum = zero
    let poly = result[r]
    for j in 0..<poly.length() {
      if !poly[j].is_zero() {
        sum = sum + poly[j] * pow_a[n - j] * pow_b[j]
      }
    }
    out.push(sum)
  }
  Some(out)
}

///|
/// 有保留，并且只保留 1 个骰子时，把多个骰子合起来。
/// kh1 的结果是最大的点数，kl1 的结果是最小的点数。
/// 比如 kh1 时，最大点数是 v 的掷法数量 = (点数不超过 v 的掷法数量)^n - (点数小于 v 的掷法数量)^n。
/// 返回的数组下标就是结果。算不过来时返回 None。
fn rx_combine_keep_one(die : Array[BigInt], spec : RxSpec) -> Array[BigInt]? {
  let n = spec.count
  let len = die.length()
  let mut max_value = 0
  for v in 0..<len {
    if !die[v].is_zero() {
      max_value = v
    }
  }
  let mut max_result = max_value
  if spec.has_success {
    max_result = 1
  } else if max_result.to_int64() + 1L > RxDistMaxRows {
    return None
  }
  let out : Array[BigInt] = []
  for _ in 0..<(max_result + 1) {
    out.push(BigInt::from_int(0))
  }
  // prefix[v]：点数小于 v 的掷法数量之和（kh1 用）
  // suffix[v]：点数大于等于 v 的掷法数量之和（kl1 用）
  let prefix : Array[BigInt] = []
  let mut acc = BigInt::from_int(0)
  for v in 0..<(len + 1) {
    prefix.push(acc)
    if v < len {
      acc = acc + die[v]
    }
  }
  let suffix : Array[BigInt] = []
  for _ in 0..<(len + 1) {
    suffix.push(BigInt::from_int(0))
  }
  acc = BigInt::from_int(0)
  let mut v = len
  while v >= 0 {
    suffix[v] = acc
    if v > 0 {
      acc = acc + die[v - 1]
    }
    v = v - 1
  }
  for value in 0..<len {
    if !die[value].is_zero() {
      let ways = if spec.highest {
        rx_pow_big(prefix[value] + die[value], n) - rx_pow_big(prefix[value], n)
      } else {
        rx_pow_big(suffix[value], n) - rx_pow_big(suffix[value + 1], n)
      }
      let index = if spec.has_success {
        if is_success(value, spec.success_op, spec.success_target) {
          1
        } else {
          0
        }
      } else {
        value
      }
      out[index] = out[index] + ways
    }
  }
  Some(out)
}

///|
/// 求两个大整数的最大公约数。
fn rx_gcd(a : BigInt, b : BigInt) -> BigInt {
  let mut x = a
  let mut y = b
  while !y.is_zero() {
    let t = x % y
    x = y
    y = t
  }
  x
}

///|
/// 两个估计值相乘，太大时停在一个很大的数，避免溢出。
fn rx_est_mul(a : Int64, b : Int64) -> Int64 {
  if a == 0L || b == 0L {
    0L
  } else if a > 4000000000000000000L / b {
    4000000000000000000L
  } else {
    a * b
  }
}

///|
/// 估计一个骰子的掷法数量大约有多少位（二进制位）。
/// 一直重掷时每个点数最多用 101 次基础掷骰，爆骰时最多有 101 个点数，数字会非常大。
fn rx_est_die_bits(spec : RxSpec) -> Int64 {
  let points = if spec.has_explode { RxMaxChain + 1 } else { 1 }
  let rolls = rx_rolls_per_face(spec) * points
  let bits = BigInt::from_int(spec.sides).bit_length().to_int64()
  rolls.to_int64() * bits + 1L
}

///|
/// 估计一个骰子经过重掷和爆骰后，合计点数最多有多少种。
fn rx_est_die_values(spec : RxSpec) -> Int64 {
  let points = if spec.has_explode { RxMaxChain + 1 } else { 1 }
  spec.sides.to_int64() * points.to_int64()
}

///|
/// 爆骰时，有多少个点数会继续爆骰。没有爆骰时按 1 算。
fn rx_explode_fanout(spec : RxSpec) -> Int64 {
  if !spec.has_explode {
    return 1L
  }
  let mut c = 0
  for face in 1..<(spec.sides + 1) {
    if is_success(face, spec.explode_op, spec.explode_target) {
      c = c + 1
    }
  }
  if c < 1 {
    1L
  } else {
    c.to_int64()
  }
}

///|
/// 便宜地估计算这个表达式要做多少工作，数字越大越慢。
/// 只看表达式本身，不算真正的分布。估计得太大时，直接当作太大，不去算。
fn rx_est_work(spec : RxSpec) -> Int64 {
  let n = spec.count.to_int64()
  let bits = rx_est_die_bits(spec)
  let values = rx_est_die_values(spec)
  let keep_active = spec.has_keep && spec.keep < spec.count
  if !keep_active {
    if spec.has_success {
      // 成功计数：按二项分布合并，主要是算一个骰子的分布
      return rx_est_mul(values, bits) / 1000L + values / 10L
    }
    // 卷积：每个骰子要把已有的每个合计和骰子的每种点数组合一次
    let sums = n * values
    return rx_est_mul(
      rx_est_mul(rx_est_mul(rx_est_mul(n, sums), values), rx_est_mul(n, bits)) /
      1000000L,
      rx_explode_fanout(spec),
    )
  }
  if spec.keep == 1 {
    // 只保留 1 个：每种点数算一次 n 次方
    return rx_est_mul(
      rx_est_mul(rx_est_mul(values, rx_est_mul(n, bits)), rx_est_mul(n, bits)) /
      1000000L,
      rx_explode_fanout(spec),
    )
  }
  // 保留的动态规划
  let result_bits = if spec.has_success {
    n
  } else {
    spec.keep.to_int64() * bits
  }
  rx_est_mul(
    rx_est_mul(rx_est_mul(values, rx_est_mul(n, n)), result_bits) / 100L,
    rx_explode_fanout(spec),
  )
}

///|
/// 按合并的方式，给出工作量估计的上限，超过就当作太大。
/// 这些上限是按实际运行时间选的，让能算的写法在大约 3 秒内算完。
fn rx_work_limit(spec : RxSpec) -> Int64 {
  let keep_active = spec.has_keep && spec.keep < spec.count
  if !keep_active {
    if spec.has_success {
      30000L
    } else {
      21500L
    }
  } else if spec.keep == 1 {
    2200000L
  } else {
    185000L
  }
}

///|
/// 估计合并后大约有多少行结果。
fn rx_est_rows(spec : RxSpec) -> Int64 {
  let n = spec.count.to_int64()
  let values = rx_est_die_values(spec)
  let keep_active = spec.has_keep && spec.keep < spec.count
  if spec.has_success {
    if keep_active {
      spec.keep.to_int64() + 1L
    } else {
      n + 1L
    }
  } else if keep_active {
    spec.keep.to_int64() * values + 1L
  } else {
    n * values + 1L
  }
}

///|
/// 工作量估计太大，或者没有保留、骰子不止一个、结果行数很多时，当作太大。
fn rx_too_much_work(spec : RxSpec) -> Bool {
  if rx_est_work(spec) > rx_work_limit(spec) {
    return true
  }
  let keep_active = spec.has_keep && spec.keep < spec.count
  !keep_active &&
  !spec.has_success &&
  spec.count > 1 &&
  (
    rx_est_rows(spec) > 7000L ||
    rx_est_output_chars(spec) > RxDistMaxOutputChars
  )
}

///|
/// 估计 dist 输出的文字大约有多少个字符：每一行都要写出一个很大的掷法数量。
fn rx_est_output_chars(spec : RxSpec) -> Int64 {
  let n = spec.count.to_int64()
  let bits = rx_est_die_bits(spec)
  let values = rx_est_die_values(spec)
  let keep_active = spec.has_keep && spec.keep < spec.count
  let rows = if spec.has_success {
    if keep_active {
      spec.keep.to_int64() + 1L
    } else {
      n + 1L
    }
  } else if keep_active {
    spec.keep.to_int64() * values + 1L
  } else {
    n * values + 1L
  }
  let digits = (if keep_active { spec.keep.to_int64() } else { n }) *
    bits *
    3L /
    10L +
    1L
  rx_est_mul(rows, digits + 20L)
}

///|
/// dist 输出估计超过这么多个字符，就当作太大。
const RxDistMaxOutputChars : Int64 = 7000000L

///|
/// 算出重掷或爆骰表达式的精确概率分布。
/// 支持 parse_rx 能读懂的所有写法，包括和 kh、kl、成功计数一起用的写法。
/// 返回的掷法数量已经约分，比例不变。
pub fn distribution_reroll_explode(expr : String) -> RxDistResult {
  match parse_rx(expr) {
    None => NotRx
    Some(spec) =>
      if rx_too_much_work(spec) {
        TooBig
      } else {
        let die = rx_die_counts(spec)
        let combined = if spec.has_keep && spec.keep < spec.count {
          // 一个骰子的掷法数量有几种不同的值
          let distinct : Array[BigInt] = []
          for w in die {
            if !w.is_zero() && !distinct.contains(w) {
              distinct.push(w)
            }
          }
          if spec.keep == 1 {
            rx_combine_keep_one(die, spec)
          } else if distinct.length() == 2 {
            rx_combine_keep_poly(die, spec, distinct[0], distinct[1])
          } else {
            rx_combine_keep(die, spec)
          }
        } else {
          rx_combine_plain(die, spec)
        }
        match combined {
          None => TooBig
          Some(counts) => {
            let rows : Array[(Int32, BigInt)] = []
            let mut divisor = BigInt::from_int(0)
            for value in 0..<counts.length() {
              if !counts[value].is_zero() {
                rows.push((value, counts[value]))
                divisor = rx_gcd(divisor, counts[value])
              }
            }
            if rows.length() == 0 {
              TooBig
            } else {
              let reduced = if divisor > BigInt::from_int(1) {
                rows.map(fn(row) { (row.0, row.1 / divisor) })
              } else {
                rows
              }
              RxRows(reduced, spec.has_success)
            }
          }
        }
      }
  }
}

///|
/// 判断重掷或爆骰表达式的 dist 输出是不是太大。
/// 算不出分布，或者输出的文字估计超过上限时，返回 true。不是重掷或爆骰表达式时返回 false。
pub fn reroll_explode_dist_output_too_big(expr : String) -> Bool {
  match parse_rx(expr) {
    None => false
    Some(spec) =>
      rx_too_much_work(spec) || rx_est_output_chars(spec) > RxDistMaxOutputChars
  }
}

///|
/// 把大整数比例写成保留一位小数的百分数，直接截断，和原来的概率分布写法一样。
fn rx_percent_tenths(part : BigInt, total : BigInt) -> String {
  let tenths = part * BigInt::from_int(1000) / total
  let whole = tenths / BigInt::from_int(10)
  let frac = tenths % BigInt::from_int(10)
  whole.to_string() + "." + frac.to_string() + "%"
}

///|
/// 显示出来的掷法数量超过这么多位时，就不再写出掷法数量，只写百分比。
const RxDisplayMaxDigits : Int32 = 15

///|
/// 看一个大整数写成十进制有没有超过 RxDisplayMaxDigits 位。
fn rx_count_too_long(n : BigInt) -> Bool {
  n.to_string().length() > RxDisplayMaxDigits
}

///|
/// 把重掷或爆骰的概率分布整理成一段可以直接打印的文字。
/// 格式和原来的概率分布一样；带成功计数时，和成功计数的分布一样。
/// 不是重掷或爆骰表达式，或者算不出分布时，返回 None。
pub fn format_reroll_explode_distribution(expr : String) -> String? {
  if reroll_explode_dist_output_too_big(expr) {
    return None
  }
  match distribution_reroll_explode(expr) {
    RxRows(rows, success) => {
      let mut total = BigInt::from_int(0)
      for row in rows {
        total = total + row.1
      }
      // 为了让掷法数量保持整数，没用到的掷骰也算进去了，
      // 所以爆骰和一直重掷的掷法数量可能有几百位甚至几千位。
      // 只要有一个显示出来的掷法数量（包括总数）太长，就不写掷法数量，只写百分比。
      let mut hide_counts = rx_count_too_long(total)
      for row in rows {
        if rx_count_too_long(row.1) {
          hide_counts = true
        }
      }
      let title = if success {
        " 的成功个数分布"
      } else {
        " 的概率分布"
      }
      let mut text = if hide_counts {
        expr + title + "："
      } else {
        expr + title + "，一共 " + total.to_string() + " 种掷法："
      }
      for row in rows {
        let (value, ways) = row
        let label = if success {
          "\n  成功 " + value.to_string() + " 个："
        } else {
          "\n  总和 " + value.to_string() + "："
        }
        text = if hide_counts {
          text + label + "约 " + rx_percent_tenths(ways, total)
        } else {
          text +
          label +
          ways.to_string() +
          " 种，约 " +
          rx_percent_tenths(ways, total)
        }
      }
      Some(text)
    }
    _ => None
  }
}
