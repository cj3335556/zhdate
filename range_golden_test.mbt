///|
test "ranges: weekday shorthand" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  guard @zhdate.parse_range("下周一至周三", ctx) is Ok(r) else { panic() }
  assert_eq(r.from.year, 2026)
  assert_eq(r.from.month, 11)
  assert_eq(r.from.day, 23)
  assert_eq(r.to.month, 11)
  assert_eq(r.to.day, 25)
  assert_eq(r.text, "下周一至周三")
}

///|
test "ranges: day-of-month shorthand" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  guard @zhdate.parse_range("11月17日至19日", ctx) is Ok(r) else { panic() }
  assert_eq(r.from.day, 17)
  assert_eq(r.to.year, 2026)
  assert_eq(r.to.month, 11)
  assert_eq(r.to.day, 19)
  guard @zhdate.parse_range("十七日至十九日", ctx) is Ok(r2) else {
    panic()
  }
  assert_eq(r2.from.day, 17)
  assert_eq(r2.to.day, 19)
}

///|
test "ranges: full forms on both sides" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  guard @zhdate.parse_range("2026-11-17至2026-11-20", ctx) is Ok(r) else {
    panic()
  }
  assert_eq(r.from.day, 17)
  assert_eq(r.to.day, 20)
  guard @zhdate.parse_range("明天到下周五", ctx) is Ok(r2) else {
    panic()
  }
  assert_eq(r2.from.day, 18)
  assert_eq(r2.to.day, 27)
}

///|
test "ranges: connectors and spacing" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  guard @zhdate.parse_range("17日 ~ 19日", ctx) is Ok(r) else { panic() }
  assert_eq(r.from.day, 17)
  assert_eq(r.to.day, 19)
  guard @zhdate.parse_range("17日到19日", ctx) is Ok(r2) else { panic() }
  assert_eq(r2.to.day, 19)
}

///|
test "ranges: times inherit the day half" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  guard @zhdate.parse_range("下午三点至五点", ctx) is Ok(r) else {
    panic()
  }
  guard r.from.time is Some(t1) else { panic() }
  guard r.to.time is Some(t2) else { panic() }
  assert_eq(t1.hour, 15)
  assert_eq(t2.hour, 17)
  // Explicit day-parts are kept as written.
  guard @zhdate.parse_range("晚上11点至凌晨2点", ctx) is Ok(r2) else {
    panic()
  }
  guard r2.to.time is Some(t3) else { panic() }
  assert_eq(t3.hour, 2)
}

///|
test "ranges: datetime endpoint carries the time" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  guard @zhdate.parse_range("明天上午9点至11点", ctx) is Ok(r) else {
    panic()
  }
  assert_eq(r.from.day, 18)
  guard r.to.time is Some(t) else { panic() }
  assert_eq(t.hour, 11)
  assert_eq(r.to.day, 18)
}

///|
test "ranges: find_ranges and no-range text" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  let rs = @zhdate.find_ranges("11月17日至19日，下周三至周五", ctx)
  assert_eq(rs.length(), 2)
  assert_eq(rs[0].from.day, 17)
  assert_eq(rs[1].to.day, 27)
  assert_true(
    @zhdate.parse_range("明天开会", ctx) is Err(@zhdate.ParseError::NoMatch),
  )
}

///|
test "ranges: invalid endpoints are reported, never silently skipped" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  // The first range has an invalid left endpoint; the later valid
  // range must not be returned in its place.
  match @zhdate.parse_range("2月30日至3月5日，11月17日至19日", ctx) {
    Err(@zhdate.ParseError::InvalidDate(y, mo, d)) => {
      assert_eq(y, 2026)
      assert_eq(mo, 2)
      assert_eq(d, 30)
    }
    _ => panic()
  }
  // Without a later range the error must surface, not NoMatch.
  match @zhdate.parse_range("2月30日至3月5日", ctx) {
    Err(@zhdate.ParseError::InvalidDate(_, _, _)) => ()
    _ => panic()
  }
  // Invalid right endpoint.
  match @zhdate.parse_range("11月17日至2月30日", ctx) {
    Err(@zhdate.ParseError::InvalidDate(y2, mo2, d2)) => {
      assert_eq(y2, 2026)
      assert_eq(mo2, 2)
      assert_eq(d2, 30)
    }
    _ => panic()
  }
}

///|
test "ranges: invalid time endpoints are reported" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  match @zhdate.parse_range("25:00至26:00", ctx) {
    Err(@zhdate.ParseError::InvalidTime(h, mi, s)) => {
      assert_eq(h, 25)
      assert_eq(mi, 0)
      assert_eq(s, 0)
    }
    _ => panic()
  }
  match @zhdate.parse_range("下午三点至25:00", ctx) {
    Err(@zhdate.ParseError::InvalidTime(h2, _, _)) => assert_eq(h2, 25)
    _ => panic()
  }
}

///|
test "ranges: invalid standalone candidate before a range is reported" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  match @zhdate.parse_range("2月30日 11月17日至19日", ctx) {
    Err(@zhdate.ParseError::InvalidDate(y, mo, d)) => {
      assert_eq(y, 2026)
      assert_eq(mo, 2)
      assert_eq(d, 30)
    }
    _ => panic()
  }
  match @zhdate.parse_range("25:00 11月17日至19日", ctx) {
    Err(@zhdate.ParseError::InvalidTime(h, _, _)) => assert_eq(h, 25)
    _ => panic()
  }
}

///|
test "ranges: strictness keeps valid paths unchanged" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  // A valid first range wins even if garbage follows.
  guard @zhdate.parse_range("11月17日至19日 2月30日", ctx) is Ok(r) else {
    panic()
  }
  assert_eq(r.from.day, 17)
  assert_eq(r.to.day, 19)
  // Text without any range and without invalid values is still NoMatch.
  assert_true(
    @zhdate.parse_range("明天 后天", ctx)
    is Err(@zhdate.ParseError::NoMatch),
  )
  // find_ranges keeps its documented tolerant behavior.
  let rs = @zhdate.find_ranges("2月30日至19日，11月17日至19日", ctx)
  assert_eq(rs.length(), 1)
  assert_eq(rs[0].from.day, 17)
}

///|
test "ranges: reversed endpoints are reported" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  assert_true(
    @zhdate.parse_range("11月19日至17日", ctx)
    is Err(@zhdate.ParseError::InvalidRange),
  )
  assert_true(
    @zhdate.parse_range("明天至昨天", ctx)
    is Err(@zhdate.ParseError::InvalidRange),
  )
  assert_true(
    @zhdate.parse_range("下午五点至三点", ctx)
    is Err(@zhdate.ParseError::InvalidRange),
  )
  assert_true(
    @zhdate.parse_range("15:30至14:00", ctx)
    is Err(@zhdate.ParseError::InvalidRange),
  )
  // A later valid range must not mask the reversal.
  assert_true(
    @zhdate.parse_range("11月19日至17日，11月17日至19日", ctx)
    is Err(@zhdate.ParseError::InvalidRange),
  )
  // Equal endpoints are a degenerate but valid range.
  guard @zhdate.parse_range("11月17日至17日", ctx) is Ok(_r) else {
    panic()
  }
}

///|
test "ranges: cross-midnight shapes are kept as written" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  guard @zhdate.parse_range("晚上11点至凌晨2点", ctx) is Ok(r) else {
    panic()
  }
  guard r.from.time is Some(t1) else { panic() }
  guard r.to.time is Some(t2) else { panic() }
  assert_eq(t1.hour, 23)
  assert_eq(t2.hour, 2)
  guard @zhdate.parse_range("23:00至1:00", ctx) is Ok(r2) else { panic() }
  guard r2.to.time is Some(t3) else { panic() }
  assert_eq(t3.hour, 1)
  // find_ranges skips reversed pairs but keeps cross-midnight ones.
  let rs = @zhdate.find_ranges(
    "下午五点至三点，晚上11点至凌晨2点", ctx,
  )
  assert_eq(rs.length(), 1)
  assert_true(rs[0].text == "晚上11点至凌晨2点")
}

///|
test "ranges: huge years compare exactly" {
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17, }
  // Ordered range with Int32-max years is fine.
  guard @zhdate.parse_range(
      "2147483647年1月1日至2147483647年1月2日", ctx,
    )
    is Ok(r) else {
    panic()
  }
  assert_eq(r.from.year, 2147483647)
  // Mixed magnitudes still order correctly.
  assert_true(
    @zhdate.parse_range("2147483647年1月2日至2147483647年1月1日", ctx)
    is Err(@zhdate.ParseError::InvalidRange),
  )
  assert_true(
    @zhdate.parse_range("2147483647年1月1日至99999年1月2日", ctx)
    is Err(@zhdate.ParseError::InvalidRange),
  )
  guard @zhdate.parse_range("99999年1月1日至2147483647年1月2日", ctx)
    is Ok(r2) else {
    panic()
  }
  assert_eq(r2.from.year, 99999)
}
