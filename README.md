# zhdate

中文自然语言日期解析库（MoonBit）。把中文文本里的日期、时间和区间表达式解析为结构化数据。

```moonbit
let ctx : Context = { year: 2026, month: 11, day: 17 }
guard parse("会议在下周三下午三点开始", ctx) is Ok(m) else {
  panic()
}
// m.text = "下周三下午三点", m.year = 2026, m.month = 11, m.day = 25
// m.time = Some({ hour: 15, minute: 0, second: 0 }), kind = DateTime
```

## 功能

- **绝对日期**：`2026年11月17日`、`二〇二六年十一月十七日`、`2026-11-17`、`11月17日`
- **相对日期**：`明天`、`三天后`、`下周三`、`月底`、`下个月17日`
- **时间**：`下午三点`、`15:30`、`9点半`、`中午`
- **日期+时间**：`下周三下午三点`（自动合并为一个匹配）
- **区间**：`下周一至周三`、`11月17日至19日`、`下午三点至五点`（右侧省略式自动继承左侧范围）
- 从文本中批量抽取（`find_all` / `find_ranges`），非法值明确报错（`InvalidDate` / `InvalidTime` / `InvalidRange`）
- 纯计算、无 I/O、多后端可用（wasm / native / js）

### 支持的写法

| 类别 | 示例 | 结果（上下文 2026-11-17 星期二） |
|---|---|---|
| 年月日 + 单位 | `2026年11月17日`、`2026年11月17号` | 2026-11-17 |
| 中文数字全式 | `二〇二六年十一月十七日` | 2026-11-17 |
| 分隔符式 | `2026-11-17`、`2026/11/17`、`2026.11.17` | 2026-11-17 |
| 年月 / 分隔符年月 | `2026年11月`、`2026-11` | 2026-11-01 |
| 月日（推断年份） | `11月17日`、`十月一日` | 2026-11-17 / 2026-10-01 |
| 相对日 | `今天`/`明天`/`昨天`/`后天`/`前天`/`大后天`/`大前天` | ±0..3 天 |
| 天数偏移 | `三天后`、`3天前`、`两天后` | ±N 天 |
| 周偏移 | `两周后`、`一周前`、`三星期后` | ±7N 天 |
| 星期 | `下周三`、`上周一`、`本周三`、`周三`、`星期日`、`下下周一` | 对应星期的日期 |
| 月/年偏移 | `三个月后`、`两个月前`、`两年后`、`三月后` | 月/年平移 |
| 月末月初 | `月底`、`下月底`、`上个月初`、`11月底`、`三月初` | 月末/月初日期 |
| 年末年初 | `年底`、`下年底`、`2026年底`、`二〇二七年初` | 年末/年初日期 |
| 月+日 | `下个月17日`、`上月15号` | 平移月份 + 指定日 |
| 时刻 | `15:30`、`15:30:45`、`15点30分`、`15点30分45秒` | 15:30[:45] |
| 半点 | `9点半`、`三点半` | 09:30 |
| 时段 + 时刻 | `下午三点`、`上午9点20分`、`晚上8点`、`凌晨2点`、`中午` | 24 小时制时刻 |
| 日期 + 时刻 | `下周三下午三点`、`明天15:30`、`2026年11月17日上午9点` | DateTime 合并匹配 |
| 区间 | `下周一至周三`、`11月17日至19日`、`17日 ~ 19日`、`下午三点至五点` | 起止两个 Match |

### 解析语义

- **年份推断**：省略年份的表达式取上下文 `Context` 的年份，不做跨年推断。
- **年月形式**：`2026年11月` 解析为该月 1 日。
- **星期规则**：`下周X`/`上周X`/`本周X` 严格按周一为起点的自然周计算；省略修饰的 `周X` 解析为最近的未来该星期（今天命中则为今天）。
- **时段规则**：`下午/晚上 + 1..12` 转 24 小时制（`下午三点` → 15:00，`晚上12点` → 0:00，`上午12点` → 0:00，`中午/下午12点` → 12:00）；大于 12 的数字视为 24 小时制原样保留；省略时段的小时按字面解析。裸分钟只接受两位数写法（`9点30` = 9:30，`9点3分` = 9:03，`9点3刻` 只匹配到 `9点`）。
- **区间右侧省略式**：`11月17日至19日` 的 `19日`、`下周一至周三` 的 `周三`、`下午三点至五点` 的 `五点` 分别继承左侧的月份、周范围和昼夜时段；右侧为完整表达式（`明天`、`下周三`、`2026-11-20`）时按上下文正常解析。冒号写法（`23:00至1:00`）按字面值解析，不做时段继承。
- **跨零点区间**：晚到早形态的时间区间（`晚上11点至凌晨2点`、`23:00至1:00`）读作跨零点区间，端点按原文保留；其余同日倒置的时间（`下午五点至三点`）报 `Err(InvalidRange)`。
- **非法值**：`parse` 对首个候选严格校验，日期/时间形状但不合法时报 `Err(InvalidDate)`（如 `2月30日`）或 `Err(InvalidTime)`（如 `25:00`），不猜测、不静默修正；超出 Int32 范围的数字视为非法数字（拒绝而非回绕）。相对偏移的数字也有文法上限（天/周/月 ≤ 999999，年 ≤ 999），超出即不匹配——`2147483647天后` 返回 `NoMatch` 而不是回绕出垃圾日期。`parse_range` 同样严格校验**区间**——首个区间的端点非法时报错（即使后文还有合法区间），区间倒置时报 `Err(InvalidRange)`（如 `11月19日至17日`、`下午五点至三点`，不静默交换端点），首个区间之前的孤立非法日期/时间也直接报错；`find_all` / `find_ranges` 为容错批量提取，跳过非法值。
- **无匹配**：`Err(NoMatch)`。
- **字符偏移**：`Match.start` / `Match.end` 为按字符计数的区间，`Match.text` 为原文切片。

## 安装

```bash
moon add cj3335556/zhdate
```

## API

| 名称 | 说明 |
|---|---|
| `parse(text, ctx) -> Result[Match, ParseError]` | 解析第一个日期/时间表达式 |
| `find_all(text, ctx) -> Array[Match]` | 提取所有合法日期/时间表达式 |
| `parse_range(text, ctx) -> Result[Range, ParseError]` | 解析第一个区间（端点非法时报 InvalidDate/InvalidTime，端点倒置时报 InvalidRange，均不跳到后续区间） |
| `find_ranges(text, ctx) -> Array[Range]` | 提取所有区间 |
| `Context { year, month, day }` | 解析上下文（参考日期） |
| `Match { text, start, end, year, month, day, time, kind }` | 解析结果 |
| `TimeOfDay { hour, minute, second }` | 时刻 |
| `Range { text, start, end, from, to }` | 区间（两端为 Match） |
| `MatchKind` | `FullDate` / `YearMonth` / `MonthDay` / `Relative` / `Time` / `DateTime` |
| `ParseError` | `NoMatch` / `InvalidDate(y, m, d)` / `InvalidTime(h, m, s)` / `InvalidRange` |
| `tokenize(text) -> Array[Token]` | 分词器（数字/关键词/分隔符/其他） |
| `parse_cn_number` / `parse_cn_digits` / `parse_ascii_int` | 数字解析工具 |
| `is_leap_year` / `days_in_month` / `is_valid_date` | 公历校验 |
| `days_from_civil` / `civil_from_days` / `add_days` / `shift_months` / `weekday` | 公历运算 |

## 使用示例

### 库调用

```moonbit
///|
fn main {
  // 解析上下文：省略年份的表达式以它为参考日期
  let ctx : @zhdate.Context = { year: 2026, month: 11, day: 17 }

  // 1. 解析单个日期/时间表达式
  match @zhdate.parse("下周三下午三点", ctx) {
    Ok(m) =>
      // => 2026-11-25 15:00:00，kind = DateTime，m.text/m.start/m.end 给出原文位置
      println(m.year.to_string() + "-" + m.month.to_string() + "-" + m.day.to_string())
    Err(_) => ()
  }

  // 2. 从长文本批量抽取（跳过非法值）
  let ms = @zhdate.find_all("11月17日截止，2月30日无效", ctx)
  // => [11月17日 -> 2026-11-17]

  // 3. 解析区间（端点非法/倒置会报错，不猜测）
  match @zhdate.parse_range("11月17日至19日", ctx) {
    Ok(r) => println(r.from.day.to_string() + ".." + r.to.day.to_string())
    // => 17..19
    Err(_) => ()
  }
}
```

### 命令行演示

```bash
moon run cmd/main
```

输出摘录：

```text
absolute dates:
  [2026-11-17] "二〇二六年十一月十七日"
  [invalid 2026-02-30] "2026年2月30日"
relative dates:
  [2026-11-25] "下周三"
  [2026-11-30] "月底"
datetimes:
  [2026-11-25 15:00:00] "下周三下午三点"
ranges:
  [2026-11-23 .. 2026-11-25] "下周一至周三"
  [invalid range: reversed endpoints]
```

## 暂不支持

- 农历日期（历法计算可配合 [tyme4mb](https://mooncakes.io/docs/justinwongcn/tyme4mb)）
- 英文日期表达式（可配合 dateutil 等）
- 时区数据库与跨时区推断（可配合 chrono_tz）
- 模糊限定词（"大约月底"）与整句 NLP
- 全角数字（`２０２６年１１月１７日`）；数字超出 Int32 范围时整体表达式不匹配，若其中片段仍是合法表达式则按子串匹配（如 `2147483648年1月1日` 匹配出 `1月1日`）

## 参考

日期表达式的语法设计与测试用例思路参考了以下项目（均为独立实现，未复制代码）：

- [dateparser](https://github.com/scrapinghub/dateparser)（BSD-3-Clause）— 多语言日期解析的语法覆盖
- [chrono](https://github.com/wanasit/chrono)（MIT）— 中文/英文日期表达式的识别规则

## 开发

要求 MoonBit 工具链 moonc ≥ 1.0.0-rc1（[安装](https://www.moonbitlang.cn/download)）。

```bash
moon check   # 类型检查
moon test    # 运行测试
moon fmt     # 格式化
```

## License

Apache-2.0
