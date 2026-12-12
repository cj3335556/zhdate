///|
/// Value of a Chinese digit character (〇/零/一..九), or `None`.
fn cn_digit_value(c : Char) -> Int32? {
  match c {
    '〇' | '零' => Some(0)
    '一' => Some(1)
    '二' | '两' => Some(2)
    '三' => Some(3)
    '四' => Some(4)
    '五' => Some(5)
    '六' => Some(6)
    '七' => Some(7)
    '八' => Some(8)
    '九' => Some(9)
    _ => None
  }
}

///|
/// Value of an ASCII digit character ('0'..'9'), or `None`.
fn ascii_digit_value(c : Char) -> Int32? {
  match c {
    '0' => Some(0)
    '1' => Some(1)
    '2' => Some(2)
    '3' => Some(3)
    '4' => Some(4)
    '5' => Some(5)
    '6' => Some(6)
    '7' => Some(7)
    '8' => Some(8)
    '9' => Some(9)
    _ => None
  }
}

///|
/// Fold a string of digit characters into an integer using `digit_of`.
/// Returns `None` for empty input, any non-digit character, or when the
/// value would overflow Int32 (so oversized literals are rejected instead
/// of silently wrapping around).
fn digits_fold(s : String, digit_of : (Char) -> Int32?) -> Int32? {
  if s.length() == 0 {
    return None
  }
  let mut result = 0
  for c in s {
    guard digit_of(c) is Some(v) else { return None }
    // Overflow guard: reject before result * 10 + v wraps.
    if result > (2147483647 - v) / 10 {
      return None
    }
    result = result * 10 + v
  }
  Some(result)
}

///|
/// Parse a Chinese numeral written digit by digit, e.g. "二〇二六" -> 2026.
/// This is the form used for years in date expressions.
pub fn parse_cn_digits(s : String) -> Int32? {
  digits_fold(s, cn_digit_value)
}

///|
/// Parse a Chinese numeral in multiplicative form, e.g. "十" -> 10,
/// "二十三" -> 23, "一百零五" -> 105, "九万九千九百九十九" -> 999999,
/// "九亿九千九百九十九万九千九百九十九" (rejected: overflows Int32).
/// Digit-wise years like "二〇二六" are rejected here; use `parse_cn_digits`.
/// Returns `None` for malformed input or values that overflow Int32.
pub fn parse_cn_number(s : String) -> Int32? {
  let mut total = 0
  let mut section = 0
  let mut pending = 0
  // Rank of the last small unit seen (十=10 百=100 千=1000); units must
  // strictly decrease inside a section ("十百" is malformed).
  let mut last_small = 9999
  // Whether 百/千/万/亿 has been seen; a zero digit is only allowed
  // after such a unit ("一百零五") or as the sole character ("零").
  let mut seen_big = false
  // Whether a zero digit is pending as a separator.
  let mut zero_seen = false
  let mut count = 0
  for c in s {
    count = count + 1
    if c == '〇' || c == '零' {
      if pending != 0 {
        return None
      }
      if !seen_big && count > 1 {
        return None
      }
      pending = 0
      zero_seen = true
    } else {
      guard cn_digit_value(c) is Some(d) else {
        // Not a digit: must be a unit.
        if c == '十' || c == '百' || c == '千' {
          let u = if c == '十' { 10 } else if c == '百' { 100 } else { 1000 }
          if u >= last_small {
            return None
          }
          let val = if pending != 0 {
            pending
          } else {
            if zero_seen {
              return None
            }
            1
          }
          guard checked_mul(val, u) is Some(prod) else { return None }
          guard checked_add(section, prod) is Some(sec2) else { return None }
          section = sec2
          pending = 0
          zero_seen = false
          last_small = u
          if u >= 100 {
            seen_big = true
          }
        } else if c == '万' {
          let val = section + pending
          if val == 0 {
            return None
          }
          guard checked_mul(val, 10000) is Some(prod) else { return None }
          guard checked_add(total, prod) is Some(t2) else { return None }
          total = t2
          section = 0
          pending = 0
          zero_seen = false
          last_small = 9999
          seen_big = true
        } else if c == '亿' {
          let val = section + pending
          if val == 0 {
            return None
          }
          guard checked_add(total, val) is Some(t0) else { return None }
          guard checked_mul(t0, 100000000) is Some(t2) else { return None }
          total = t2
          section = 0
          pending = 0
          zero_seen = false
          last_small = 9999
          seen_big = true
        } else {
          return None
        }
        continue
      }
      if d == 0 {
        if pending != 0 {
          return None
        }
        if !seen_big && count > 1 {
          return None
        }
        pending = 0
        zero_seen = true
      } else {
        if pending != 0 {
          // Two significant digits in a row without a unit: this is a
          // digit-wise literal like "二〇二六", not a multiplicative one.
          return None
        }
        if zero_seen && !seen_big {
          // "零五" is digit-wise, not multiplicative.
          return None
        }
        pending = d
        zero_seen = false
      }
    }
  }
  if count == 0 {
    return None
  }
  // A trailing zero separator ("一百零") is malformed.
  if zero_seen && count > 1 {
    return None
  }
  guard checked_add(section, pending) is Some(sec) else { return None }
  guard checked_add(total, sec) is Some(res) else { return None }
  Some(res)
}

///|
/// Checked Int32 addition; `None` on overflow.
fn checked_add(a : Int32, b : Int32) -> Int32? {
  if b > 0 && a > 2147483647 - b {
    return None
  }
  if b < 0 && a < -2147483648 - b {
    return None
  }
  Some(a + b)
}

///|
/// Checked Int32 multiplication; `None` on overflow.
fn checked_mul(a : Int32, b : Int32) -> Int32? {
  if a == 0 || b == 0 {
    return Some(0)
  }
  if a > 0 {
    if b > 0 {
      if a > 2147483647 / b {
        return None
      }
    } else if b < -2147483648 / a {
      return None
    }
  } else if b > 0 {
    if a < -2147483648 / b {
      return None
    }
  } else if a < 2147483647 / b {
    return None
  }
  Some(a * b)
}

///|
/// Parse a string of ASCII digits into an integer, e.g. "17" -> 17.
/// Returns `None` for empty input or any non-digit character.
pub fn parse_ascii_int(s : String) -> Int32? {
  digits_fold(s, ascii_digit_value)
}
