# TickTick Swift/ObjC API surface

Generated with `nm` + `swift-demangle`. This is a behavior-discovery aid, not source code.

## TTRecurrenceKit

Raw Swift symbols: 720

```swift
static TTRecurrenceKit.SolarTerms.tryGetSolarTerm(year: Swift.Int, month: Swift.Int, dayOfMonth: Swift.Int) -> Swift.String?
type metadata for TTRecurrenceKit.SolarTerms
static TTRecurrenceKit.RepeatUtils.isOfficialRestDayRepeat(TTRecurrenceKit.TickRRule?, Swift.String?) -> Swift.Bool
static TTRecurrenceKit.RepeatUtils.isOfficialWorkDayRepeat(TTRecurrenceKit.TickRRule?, Swift.String?) -> Swift.Bool
static TTRecurrenceKit.RepeatUtils.isRepeatDaysInWeek(_: Swift.Int, byDays: [TTiCalKit.WeekdayNum]) -> Swift.Bool
static TTRecurrenceKit.RepeatUtils.isRepeatTask(repeatFlag: Swift.String?, startDate: TTBaseKit.TTCalendar?, repeatFrom: Swift.String?, completedTime: TTBaseKit.TTCalendar?, exDates: [TTBaseKit.TTCalendar], timeZoneId: Swift.String?) -> Swift.Bool
static TTRecurrenceKit.RepeatUtils.getRepeatCount(Swift.String) -> Swift.Int
static TTRecurrenceKit.RepeatUtils.getRepeatUntil(Swift.String) -> Swift.String
static TTRecurrenceKit.RepeatUtils.setRepeatUntilReplaceCount(Swift.String?, TTBaseKit.TTCalendar?) -> Swift.String?
static TTRecurrenceKit.RepeatUtils.setRepeatCount(Swift.String, Swift.Int) -> Swift.String
static TTRecurrenceKit.RepeatUtils.isCustomRepeatRule(TTRecurrenceKit.TickRRule?, Swift.String) -> Swift.Bool
static TTRecurrenceKit.RepeatUtils.getWeekDay(Swift.Int) -> TTiCalKit.Weekday
static TTRecurrenceKit.RepeatUtils.getUtilDate(TTRecurrenceKit.TickRRule?) -> TTBaseKit.TTCalendar?
static TTRecurrenceKit.RepeatUtils.getUtilDate(TTRecurrenceKit.TickRRule?, TTBaseKit.TTCalendar?, Swift.String) -> TTBaseKit.TTCalendar?
static TTRecurrenceKit.RepeatUtils.cloneCalendar(TTBaseKit.TTCalendar?) -> TTBaseKit.TTCalendar?
static TTRecurrenceKit.RepeatUtils.getCycleCount(Swift.String) -> Swift.Int
static TTRecurrenceKit.RepeatUtils.setCycleCount(Swift.String, Swift.Int) -> Swift.String
static TTRecurrenceKit.RepeatUtils.getIntFromRRule(Swift.String, Swift.String, Swift.Int) -> Swift.Int
static TTRecurrenceKit.RepeatUtils.isRRuleWeekdays([TTiCalKit.WeekdayNum]?) -> Swift.Bool
static TTRecurrenceKit.RepeatUtils.isRRuleWeekends([TTiCalKit.WeekdayNum]?) -> Swift.Bool
static TTRecurrenceKit.RepeatUtils.createWeekdayNum(TTBaseKit.TTCalendar) -> TTiCalKit.WeekdayNum
static TTRecurrenceKit.RepeatUtils.isRRuleWeekOnDay(TTRecurrenceKit.TickRRule) -> Swift.Bool
static TTRecurrenceKit.RepeatUtils.noNeedSkipWeekend(TTRecurrenceKit.TickRRule, Swift.String?) -> Swift.Bool
static TTRecurrenceKit.RepeatUtils.getStringFromRRule(Swift.String, Swift.String) -> Swift.String
static TTRecurrenceKit.RepeatUtils.createMonthWeekdayNum(TTBaseKit.TTCalendar) -> TTiCalKit.WeekdayNum
static TTRecurrenceKit.RepeatUtils.removeKeyValueFromRRule(key: Swift.String, calString: Swift.String) -> Swift.String
static TTRecurrenceKit.RepeatUtils.convertEveyYearsToYearly(Swift.String?) -> Swift.String?
static TTRecurrenceKit.RepeatUtils.updateRRuleWhenDateChanged(TTRecurrenceKit.TickRRule?, TTBaseKit.TTCalendar?, Swift.String?) -> TTRecurrenceKit.TickRRule?
static TTRecurrenceKit.RepeatUtils.getRecursionCountFromStartToNow(recurringObject: TTRecurrenceKit.RecurringObject?, toDate: TTBaseKit.TTCalendar?) -> Swift.Int
static TTRecurrenceKit.RepeatUtils.getRecursionCountFromStartToNow(Swift.String, TTBaseKit.TTCalendar, Swift.String, [TTBaseKit.TTCalendar], TTBaseKit.TTCalendar?, TTBaseKit.TTCalendar?, TTBaseKit.TTCalendar?, Swift.Int, Swift.String) -> Swift.Int
TTRecurrenceKit.RepeatUtils.WEEKDAYS.unsafeMutableAddressor : [TTiCalKit.Weekday]
static TTRecurrenceKit.RepeatUtils.WEEKDAYS.getter : [TTiCalKit.Weekday]
static TTRecurrenceKit.RepeatUtils.WEEKDAYS : [TTiCalKit.Weekday]
type metadata for TTRecurrenceKit.RepeatUtils
TTRecurrenceKit.HolidayRRule.getDateByYear(Swift.Int) -> TTBaseKit.TTCalendar
TTRecurrenceKit.HolidayRRule.__allocating_init(key: Swift.String, date: Swift.Int, rrule: Swift.String, isLunar: Swift.Bool) -> TTRecurrenceKit.HolidayRRule
TTRecurrenceKit.HolidayRRule.init(key: Swift.String, date: Swift.Int, rrule: Swift.String, isLunar: Swift.Bool) -> TTRecurrenceKit.HolidayRRule
TTRecurrenceKit.HolidayRRule.key.getter : Swift.String
TTRecurrenceKit.HolidayRRule.date.getter : Swift.Int
TTRecurrenceKit.HolidayRRule.rrule.getter : Swift.String
TTRecurrenceKit.HolidayRRule.isLunar.getter : Swift.Bool
type metadata for TTRecurrenceKit.HolidayRRule
TTRecurrenceKit.HolidayRRule.__deallocating_deinit
TTRecurrenceKit.HolidayRRule.deinit
static TTRecurrenceKit.LunarDateYMD.isDateInt(Swift.Int) -> Swift.Bool
TTRecurrenceKit.LunarDateYMD.toDateInt() -> Swift.Int
TTRecurrenceKit.LunarDateYMD.toDateString() -> Swift.String
static TTRecurrenceKit.LunarDateYMD.parseDateInt(Swift.Int) -> TTRecurrenceKit.LunarDateYMD
TTRecurrenceKit.LunarDateYMD.toCalendar() -> TTBaseKit.TTCalendar
TTRecurrenceKit.LunarDateYMD.toYMString() -> Swift.String
static TTRecurrenceKit.LunarDateYMD.convertFromCalendar(TTBaseKit.TTCalendar) -> TTRecurrenceKit.LunarDateYMD
static TTRecurrenceKit.LunarDateYMD.< infix(TTRecurrenceKit.LunarDateYMD, TTRecurrenceKit.LunarDateYMD) -> Swift.Bool
static TTRecurrenceKit.LunarDateYMD.- infix(TTRecurrenceKit.LunarDateYMD, Swift.Int) -> TTRecurrenceKit.LunarDateYMD
static TTRecurrenceKit.LunarDateYMD.== infix(TTRecurrenceKit.LunarDateYMD, TTRecurrenceKit.LunarDateYMD) -> Swift.Bool
TTRecurrenceKit.LunarDateYMD.day.getter : Swift.Int
TTRecurrenceKit.LunarDateYMD.hash(into: inout Swift.Hasher) -> ()
TTRecurrenceKit.LunarDateYMD.__allocating_init(year: Swift.Int, month: Swift.Int, day: Swift.Int) -> TTRecurrenceKit.LunarDateYMD
TTRecurrenceKit.LunarDateYMD.init(year: Swift.Int, month: Swift.Int, day: Swift.Int) -> TTRecurrenceKit.LunarDateYMD
TTRecurrenceKit.LunarDateYMD.year.getter : Swift.Int
TTRecurrenceKit.LunarDateYMD.month.getter : Swift.Int
TTRecurrenceKit.LunarDateYMD.hashValue.getter : Swift.Int
type metadata for TTRecurrenceKit.LunarDateYMD
TTRecurrenceKit.LunarDateYMD.__deallocating_deinit
TTRecurrenceKit.LunarDateYMD.deinit
TTRecurrenceKit.HijriIterator.tryGetNextDueDate(TTBaseKit.TTCalendar, TTRecurrenceKit.TickRRule) -> TTBaseKit.TTCalendar?
TTRecurrenceKit.HijriIterator.__allocating_init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule, hijriVariant: Swift.String) -> TTRecurrenceKit.HijriIterator
TTRecurrenceKit.HijriIterator.init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule, hijriVariant: Swift.String) -> TTRecurrenceKit.HijriIterator
TTRecurrenceKit.HijriIterator.__allocating_init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.HijriIterator
TTRecurrenceKit.HijriIterator.init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.HijriIterator
type metadata for TTRecurrenceKit.HijriIterator
TTRecurrenceKit.HijriIterator.__deallocating_deinit
TTRecurrenceKit.HijriIterator.deinit
static TTRecurrenceKit.HolidayRRules.getModernHolidays() -> [TTRecurrenceKit.HolidayRRule]
static TTRecurrenceKit.HolidayRRules.getTraditionalHolidays() -> [TTRecurrenceKit.HolidayRRule]
type metadata for TTRecurrenceKit.HolidayRRules
TTRecurrenceKit.LunarIterator.next() -> TTBaseKit.TTCalendar
TTRecurrenceKit.LunarIterator.hasNext() -> Swift.Bool
TTRecurrenceKit.LunarIterator.advanceTo(TTBaseKit.TTCalendar?) -> ()
TTRecurrenceKit.LunarIterator.__allocating_init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule, isLunarLeapMonthRepeat: Swift.Bool, wallClockTimeZoneId: Swift.String?, fixedWallClockHour: Swift.Int?, fixedWallClockMinute: Swift.Int?) -> TTRecurrenceKit.LunarIterator
TTRecurrenceKit.LunarIterator.init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule, isLunarLeapMonthRepeat: Swift.Bool, wallClockTimeZoneId: Swift.String?, fixedWallClockHour: Swift.Int?, fixedWallClockMinute: Swift.Int?) -> TTRecurrenceKit.LunarIterator
type metadata for TTRecurrenceKit.LunarIterator
TTRecurrenceKit.LunarIterator.__deallocating_deinit
TTRecurrenceKit.LunarIterator.deinit
TTRecurrenceKit.ShakaIterator.tryGetNextDueDate(TTBaseKit.TTCalendar, TTRecurrenceKit.TickRRule) -> TTBaseKit.TTCalendar?
TTRecurrenceKit.ShakaIterator.__allocating_init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.ShakaIterator
TTRecurrenceKit.ShakaIterator.init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.ShakaIterator
type metadata for TTRecurrenceKit.ShakaIterator
TTRecurrenceKit.ShakaIterator.__deallocating_deinit
TTRecurrenceKit.ShakaIterator.deinit
TTRecurrenceKit.HebcalIterator.tryGetNextDueDate(TTBaseKit.TTCalendar, TTRecurrenceKit.TickRRule) -> TTBaseKit.TTCalendar?
TTRecurrenceKit.HebcalIterator.__allocating_init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.HebcalIterator
TTRecurrenceKit.HebcalIterator.init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.HebcalIterator
type metadata for TTRecurrenceKit.HebcalIterator
TTRecurrenceKit.HebcalIterator.__deallocating_deinit
TTRecurrenceKit.HebcalIterator.deinit
TTRecurrenceKit.KoreanIterator.next() -> TTBaseKit.TTCalendar
TTRecurrenceKit.KoreanIterator.hasNext() -> Swift.Bool
TTRecurrenceKit.KoreanIterator.advanceTo(TTBaseKit.TTCalendar?) -> ()
TTRecurrenceKit.KoreanIterator.__allocating_init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.KoreanIterator
TTRecurrenceKit.KoreanIterator.init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.KoreanIterator
type metadata for TTRecurrenceKit.KoreanIterator
TTRecurrenceKit.KoreanIterator.__deallocating_deinit
TTRecurrenceKit.KoreanIterator.deinit
TTRecurrenceKit.PersianIterator.tryGetNextDueDate(TTBaseKit.TTCalendar, TTRecurrenceKit.TickRRule) -> TTBaseKit.TTCalendar?
TTRecurrenceKit.PersianIterator.__allocating_init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.PersianIterator
TTRecurrenceKit.PersianIterator.init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.PersianIterator
type metadata for TTRecurrenceKit.PersianIterator
TTRecurrenceKit.PersianIterator.__deallocating_deinit
TTRecurrenceKit.PersianIterator.deinit
protocol descriptor for TTRecurrenceKit.RecurringObject
(extension in TTRecurrenceKit):TTRecurrenceKit.RecurringObject.repeatFrom.getter : Swift.String
(extension in TTRecurrenceKit):TTRecurrenceKit.RecurringObject.completedTime.getter : TTBaseKit.TTCalendar?
(extension in TTRecurrenceKit):TTRecurrenceKit.RecurringObject.exDates.getter : [TTBaseKit.TTCalendar]
protocol requirements base descriptor for TTRecurrenceKit.RecurringObject
TTRecurrenceKit.VietnamIterator.next() -> TTBaseKit.TTCalendar
TTRecurrenceKit.VietnamIterator.hasNext() -> Swift.Bool
TTRecurrenceKit.VietnamIterator.advanceTo(TTBaseKit.TTCalendar?) -> ()
TTRecurrenceKit.VietnamIterator.__allocating_init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.VietnamIterator
TTRecurrenceKit.VietnamIterator.init(startDate: TTBaseKit.TTCalendar, rrule: TTRecurrenceKit.TickRRule) -> TTRecurrenceKit.VietnamIterator
type metadata for TTRecurrenceKit.VietnamIterator
```

## TTCalendarKit

Raw Swift symbols: 510

```swift
protocol descriptor for TTCalendarKit.TTCalendarType
protocol requirements base descriptor for TTCalendarKit.TTCalendarType
TTCalendarKit.TTPlainDate.toDate() -> Foundation.Date?
TTCalendarKit.TTPlainDate.getDayOfMonth() -> Swift.Int
static TTCalendarKit.TTPlainDate.< infix(TTCalendarKit.TTPlainDate, TTCalendarKit.TTPlainDate) -> Swift.Bool
static TTCalendarKit.TTPlainDate.== infix(TTCalendarKit.TTPlainDate, TTCalendarKit.TTPlainDate) -> Swift.Bool
static TTCalendarKit.TTPlainDate.of(Swift.Int, Swift.Int, Swift.Int) -> TTCalendarKit.TTPlainDate
TTCalendarKit.TTPlainDate.day.getter : Swift.Int
static TTCalendarKit.TTPlainDate.from(date: Foundation.Date, calendar: Foundation.Calendar) -> TTCalendarKit.TTPlainDate
TTCalendarKit.TTPlainDate.__allocating_init(year: Swift.Int, month: Swift.Int, day: Swift.Int) -> TTCalendarKit.TTPlainDate
TTCalendarKit.TTPlainDate.init(year: Swift.Int, month: Swift.Int, day: Swift.Int) -> TTCalendarKit.TTPlainDate
TTCalendarKit.TTPlainDate.year.getter : Swift.Int
TTCalendarKit.TTPlainDate.month.getter : Swift.Int
TTCalendarKit.TTPlainDate.getYear() -> Swift.Int
TTCalendarKit.TTPlainDate.isAfter(TTCalendarKit.TTPlainDate) -> Swift.Bool
TTCalendarKit.TTPlainDate.getMonth() -> Swift.Int
TTCalendarKit.TTPlainDate.isBefore(TTCalendarKit.TTPlainDate) -> Swift.Bool
TTCalendarKit.TTPlainDate.transform<A where A: TTCalendarKit.TTCalendarType>(_: A.Type, variant: Swift.String) -> A
TTCalendarKit.TTPlainDate.transform<A where A: TTCalendarKit.TTCalendarType>(A.Type) -> A
type metadata for TTCalendarKit.TTPlainDate
TTCalendarKit.TTPlainDate.__deallocating_deinit
TTCalendarKit.TTPlainDate.deinit
TTCalendarKit.TTHijriMonth.value.getter : Swift.Int
static TTCalendarKit.TTHijriMonth.valueOf(Swift.Int) -> TTCalendarKit.TTHijriMonth
TTCalendarKit.TTHijriMonth.init(rawValue: Swift.Int) -> TTCalendarKit.TTHijriMonth?
TTCalendarKit.TTHijriMonth.rawValue.getter : Swift.Int
type metadata for TTCalendarKit.TTHijriMonth
TTCalendarKit.TTHebrewMonth.NISAN.unsafeMutableAddressor : TTCalendarKit.TTHebrewMonth
static TTCalendarKit.TTHebrewMonth.NISAN.getter : TTCalendarKit.TTHebrewMonth
static TTCalendarKit.TTHebrewMonth.NISAN : TTCalendarKit.TTHebrewMonth
TTCalendarKit.TTHebrewMonth.value.getter : Swift.Int
TTCalendarKit.TTHebrewMonth.ADAR_I.unsafeMutableAddressor : TTCalendarKit.TTHebrewMonth
static TTCalendarKit.TTHebrewMonth.ADAR_I.getter : TTCalendarKit.TTHebrewMonth
static TTCalendarKit.TTHebrewMonth.ADAR_I : TTCalendarKit.TTHebrewMonth
TTCalendarKit.TTHebrewMonth.ADAR_II.unsafeMutableAddressor : TTCalendarKit.TTHebrewMonth
static TTCalendarKit.TTHebrewMonth.ADAR_II.getter : TTCalendarKit.TTHebrewMonth
static TTCalendarKit.TTHebrewMonth.ADAR_II : TTCalendarKit.TTHebrewMonth
static TTCalendarKit.TTHebrewMonth.valueOf(Swift.Int) -> TTCalendarKit.TTHebrewMonth
TTCalendarKit.TTHebrewMonth.init(rawValue: Swift.Int) -> TTCalendarKit.TTHebrewMonth?
TTCalendarKit.TTHebrewMonth.rawValue.getter : Swift.Int
type metadata for TTCalendarKit.TTHebrewMonth
TTCalendarKit.TTIndianMonth.value.getter : Swift.Int
static TTCalendarKit.TTIndianMonth.valueOf(Swift.Int) -> TTCalendarKit.TTIndianMonth
TTCalendarKit.TTIndianMonth.init(rawValue: Swift.Int) -> TTCalendarKit.TTIndianMonth?
TTCalendarKit.TTIndianMonth.rawValue.getter : Swift.Int
type metadata for TTCalendarKit.TTIndianMonth
TTCalendarKit.TTPersianMonth.value.getter : Swift.Int
static TTCalendarKit.TTPersianMonth.valueOf(Swift.Int) -> TTCalendarKit.TTPersianMonth
TTCalendarKit.TTPersianMonth.init(rawValue: Swift.Int) -> TTCalendarKit.TTPersianMonth?
TTCalendarKit.TTPersianMonth.rawValue.getter : Swift.Int
type metadata for TTCalendarKit.TTPersianMonth
static TTCalendarKit.TTCommonElement.__derived_enum_equals(TTCalendarKit.TTCommonElement, TTCalendarKit.TTCommonElement) -> Swift.Bool
TTCalendarKit.TTCommonElement.hash(into: inout Swift.Hasher) -> ()
TTCalendarKit.TTCommonElement.hashValue.getter : Swift.Int
type metadata for TTCalendarKit.TTCommonElement
TTCalendarKit.TTEastAsianYear.gregorianYear.getter : Swift.Int
type metadata for TTCalendarKit.TTEastAsianYear
TTCalendarKit.TTHijriCalendar.dayOfMonth.getter : Swift.Int
TTCalendarKit.TTHijriCalendar.getMaximum(Any) -> Swift.Int
static TTCalendarKit.TTHijriCalendar.fromGregorian(year: Swift.Int, month: Swift.Int, day: Swift.Int, variant: Swift.String) -> TTCalendarKit.TTHijriCalendar
static TTCalendarKit.TTHijriCalendar.fromGregorian(year: Swift.Int, month: Swift.Int, day: Swift.Int) -> TTCalendarKit.TTHijriCalendar
TTCalendarKit.TTHijriCalendar.VARIANT_UMALQURA.unsafeMutableAddressor : Swift.String
static TTCalendarKit.TTHijriCalendar.VARIANT_UMALQURA.getter : Swift.String
static TTCalendarKit.TTHijriCalendar.VARIANT_UMALQURA : Swift.String
static TTCalendarKit.TTHijriCalendar.of(Swift.String, Swift.Int, Swift.Int, Swift.Int) -> TTCalendarKit.TTHijriCalendar
TTCalendarKit.TTHijriCalendar.plus(Swift.Int, TTCalendarKit.TTHijriCalendarUnit) -> TTCalendarKit.TTHijriCalendar
TTCalendarKit.TTHijriCalendar.with(Any, Any) -> TTCalendarKit.TTHijriCalendar
TTCalendarKit.TTHijriCalendar.year.getter : Swift.Int
TTCalendarKit.TTHijriCalendar.month.getter : TTCalendarKit.TTHijriMonth
TTCalendarKit.TTHijriCalendar.variant.getter : Swift.String
TTCalendarKit.TTHijriCalendar.transform() -> TTCalendarKit.TTPlainDate
type metadata for TTCalendarKit.TTHijriCalendar
TTCalendarKit.TTHijriCalendar.__deallocating_deinit
TTCalendarKit.TTHijriCalendar.deinit
static TTCalendarKit.TTOtherCalendar.gregorianToCalendar(type: Swift.String, year: Swift.Int, month: Swift.Int, day: Swift.Int) -> [Any]
static TTCalendarKit.TTOtherCalendar.calendarToOtherCalendar(type: Swift.String, date: TTBaseKit.TTCalendar) -> [Any]
static TTCalendarKit.TTOtherCalendar.formatCalendar(type: Swift.String, year: Swift.Int, month: Swift.Int, day: Swift.Int, leap: Swift.Bool, locale: Swift.String) -> [Swift.String]
TTCalendarKit.TTOtherCalendar.CalendarType.init(rawValue: Swift.String) -> TTCalendarKit.TTOtherCalendar.CalendarType?
TTCalendarKit.TTOtherCalendar.CalendarType.rawValue.getter : Swift.String
type metadata for TTCalendarKit.TTOtherCalendar.CalendarType
static TTCalendarKit.TTOtherCalendar.fetchStringAtIndex(array: [Swift.String], index: Swift.Int) -> Swift.String
TTCalendarKit.TTOtherCalendar.Locale.init(rawValue: Swift.String) -> TTCalendarKit.TTOtherCalendar.Locale?
TTCalendarKit.TTOtherCalendar.Locale.rawValue.getter : Swift.String
type metadata for TTCalendarKit.TTOtherCalendar.Locale
type metadata for TTCalendarKit.TTOtherCalendar
TTCalendarKit.TTEastAsianMonth.withoutLeap() -> TTCalendarKit.TTEastAsianMonth
static TTCalendarKit.TTEastAsianMonth.== infix(TTCalendarKit.TTEastAsianMonth, TTCalendarKit.TTEastAsianMonth) -> Swift.Bool
TTCalendarKit.TTEastAsianMonth.isLeap.getter : Swift.Bool
TTCalendarKit.TTEastAsianMonth.__allocating_init(number: Swift.Int, isLeap: Swift.Bool) -> TTCalendarKit.TTEastAsianMonth
TTCalendarKit.TTEastAsianMonth.init(number: Swift.Int, isLeap: Swift.Bool) -> TTCalendarKit.TTEastAsianMonth
TTCalendarKit.TTEastAsianMonth.number.getter : Swift.Int
static TTCalendarKit.TTEastAsianMonth.valueOf(_: Swift.Int, leap: Swift.Bool) -> TTCalendarKit.TTEastAsianMonth
static TTCalendarKit.TTEastAsianMonth.valueOf(Swift.Int) -> TTCalendarKit.TTEastAsianMonth
TTCalendarKit.TTEastAsianMonth.withLeap() -> TTCalendarKit.TTEastAsianMonth
type metadata for TTCalendarKit.TTEastAsianMonth
TTCalendarKit.TTEastAsianMonth.__deallocating_deinit
TTCalendarKit.TTEastAsianMonth.deinit
TTCalendarKit.TTHebrewCalendar.dayOfMonth.getter : Swift.Int
TTCalendarKit.TTHebrewCalendar.getMaximum(Any) -> Swift.Int
static TTCalendarKit.TTHebrewCalendar.isLeapYear(Swift.Int) -> Swift.Bool
static TTCalendarKit.TTHebrewCalendar.ofBiblical(Swift.Int, Swift.Int, Swift.Int) -> TTCalendarKit.TTHebrewCalendar
static TTCalendarKit.TTHebrewCalendar.fromGregorian(year: Swift.Int, month: Swift.Int, day: Swift.Int, variant: Swift.String) -> TTCalendarKit.TTHebrewCalendar
static TTCalendarKit.TTHebrewCalendar.fromGregorian(year: Swift.Int, month: Swift.Int, day: Swift.Int) -> TTCalendarKit.TTHebrewCalendar
TTCalendarKit.TTHebrewCalendar.plus(Swift.Int, TTCalendarKit.TTHebrewCalendarUnit) -> TTCalendarKit.TTHebrewCalendar
TTCalendarKit.TTHebrewCalendar.with(Any, Any) -> TTCalendarKit.TTHebrewCalendar
TTCalendarKit.TTHebrewCalendar.year.getter : Swift.Int
TTCalendarKit.TTHebrewCalendar.month.getter : TTCalendarKit.TTHebrewMonth
TTCalendarKit.TTHebrewCalendar.transform() -> TTCalendarKit.TTPlainDate
type metadata for TTCalendarKit.TTHebrewCalendar
TTCalendarKit.TTHebrewCalendar.__deallocating_deinit
TTCalendarKit.TTHebrewCalendar.deinit
TTCalendarKit.TTHijriAlgorithm.getVariant() -> Swift.String
TTCalendarKit.TTHijriAlgorithm.toFoundationCalendarIdentifier() -> Foundation.Calendar.Identifier
TTCalendarKit.TTHijriAlgorithm.init(rawValue: Swift.String) -> TTCalendarKit.TTHijriAlgorithm?
TTCalendarKit.TTHijriAlgorithm.rawValue.getter : Swift.String
type metadata for TTCalendarKit.TTHijriAlgorithm
TTCalendarKit.TTIndianCalendar.dayOfMonth.getter : Swift.Int
TTCalendarKit.TTIndianCalendar.getMaximum(Any) -> Swift.Int
static TTCalendarKit.TTIndianCalendar.fromGregorian(year: Swift.Int, month: Swift.Int, day: Swift.Int, variant: Swift.String) -> TTCalendarKit.TTIndianCalendar
static TTCalendarKit.TTIndianCalendar.fromGregorian(year: Swift.Int, month: Swift.Int, day: Swift.Int) -> TTCalendarKit.TTIndianCalendar
```

## TTFilterKit

Raw Swift symbols: 2542

```swift
TTFilterKit.TTFilterParseUtils.NOTAG_FLAG.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.NOTAG_FLAG.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.NOTAG_FLAG : Swift.String
TTFilterKit.TTFilterParseUtils.OffsetUnit.DAY.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.OffsetUnit.DAY.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.OffsetUnit.DAY : Swift.String
TTFilterKit.TTFilterParseUtils.OffsetUnit.WEEK.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.OffsetUnit.WEEK.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.OffsetUnit.WEEK : Swift.String
TTFilterKit.TTFilterParseUtils.OffsetUnit.MONTH.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.OffsetUnit.MONTH.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.OffsetUnit.MONTH : Swift.String
type metadata for TTFilterKit.TTFilterParseUtils.OffsetUnit
static TTFilterKit.TTFilterParseUtils.checkInSpan(_: TTBaseKit.TTCalendar, duration: Swift.Int64, rule: Swift.String) -> Swift.Bool
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_TAG.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_TAG.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_TAG : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_LIST.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_LIST.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_LIST : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_TEAM.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_TEAM.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_TEAM : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_GROUP.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_GROUP.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_GROUP : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_STATUS.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_STATUS.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_STATUS : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_DUEDATE.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_DUEDATE.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_DUEDATE : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_ASSIGNEE.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_ASSIGNEE.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_ASSIGNEE : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_CALENDAR.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_CALENDAR.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_CALENDAR : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_KEYWORDS.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_KEYWORDS.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_KEYWORDS : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_PRIORITY.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_PRIORITY.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_PRIORITY : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_SHOW_ITEM.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_SHOW_ITEM.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_SHOW_ITEM : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_TASK_TYPE.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_TASK_TYPE.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_TASK_TYPE : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_LIST_OR_GROUP.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_LIST_OR_GROUP.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_LIST_OR_GROUP : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_COMPLETED_TIME.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_COMPLETED_TIME.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_COMPLETED_TIME : Swift.String
TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_CALENDAR_ACCOUNT.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_CALENDAR_ACCOUNT.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.CategoryType.CATEGORY_CALENDAR_ACCOUNT : Swift.String
type metadata for TTFilterKit.TTFilterParseUtils.CategoryType
static TTFilterKit.TTFilterParseUtils.filterModels([TTFilterKit.FilterConditionModel]) -> [TTFilterKit.FilterConditionModel]
static TTFilterKit.TTFilterParseUtils.matchDueDate(TTBaseKit.TTCalendar?, Swift.Int64, [TTFilterKit.FilterRule]) -> Swift.Bool
static TTFilterKit.TTFilterParseUtils.matchDueDate(TTFilterKit.Filter?, TTBaseKit.TTCalendar?, Swift.Int64) -> Swift.Bool
TTFilterKit.TTFilterParseUtils.WITH_TAG_FLAG.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.WITH_TAG_FLAG.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.WITH_TAG_FLAG : Swift.String
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_TASK_TYPE.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_TASK_TYPE.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_TASK_TYPE : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_ASSIGN.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_ASSIGN.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_ASSIGN : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_STATUS.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_STATUS.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_STATUS : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_DUEDATE.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_DUEDATE.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_DUEDATE : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_KEYWORDS.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_KEYWORDS.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_KEYWORDS : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_PRIORITY.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_PRIORITY.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_PRIORITY : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_SHOW_ITEM.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_SHOW_ITEM.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_SHOW_ITEM : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_CANNOT_EDIT.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_CANNOT_EDIT.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_CANNOT_EDIT : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_COMPLETED_TIME.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_COMPLETED_TIME.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_COMPLETED_TIME : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_TAG.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_TAG.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_TAG : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_DATE.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_DATE.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_DATE : Swift.Int
TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_LIST.unsafeMutableAddressor : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_LIST.getter : Swift.Int
static TTFilterKit.TTFilterParseUtils.FilterEditType.TYPE_LIST : Swift.Int
type metadata for TTFilterKit.TTFilterParseUtils.FilterEditType
TTFilterKit.TTFilterParseUtils.FilterTaskType.TYPE_NOTE.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.FilterTaskType.TYPE_NOTE.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.FilterTaskType.TYPE_NOTE : Swift.String
TTFilterKit.TTFilterParseUtils.FilterTaskType.TYPE_TASK.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.FilterTaskType.TYPE_TASK.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.FilterTaskType.TYPE_TASK : Swift.String
type metadata for TTFilterKit.TTFilterParseUtils.FilterTaskType
TTFilterKit.TTFilterParseUtils.FilterTeamType.TYPE_PERSONAL_TEAM.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.FilterTeamType.TYPE_PERSONAL_TEAM.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.FilterTeamType.TYPE_PERSONAL_TEAM : Swift.String
type metadata for TTFilterKit.TTFilterParseUtils.FilterTeamType
static TTFilterKit.TTFilterParseUtils.checkInTimeSpan(Swift.Int64, Swift.Int64, Swift.Int64, Swift.Int64) -> Swift.Bool
static TTFilterKit.TTFilterParseUtils.parsePriorities(Swift.String) -> [Swift.Int]
TTFilterKit.TTFilterParseUtils.FilterAssignType.TYPE_OTHER.unsafeMutableAddressor : Swift.String
static TTFilterKit.TTFilterParseUtils.FilterAssignType.TYPE_OTHER.getter : Swift.String
static TTFilterKit.TTFilterParseUtils.FilterAssignType.TYPE_OTHER : Swift.String
TTFilterKit.TTFilterParseUtils.FilterAssignType.TYPE_ANYONE.unsafeMutableAddressor : Swift.String
```

## TTModelsPod

Raw Swift symbols: 10016

```swift
TTModelsPod.TTCalColorConfigColorType.init(rawValue: Swift.String) -> TTModelsPod.TTCalColorConfigColorType?
TTModelsPod.TTCalColorConfigColorType.rawValue.getter : Swift.String
type metadata for TTModelsPod.TTCalColorConfigColorType
static TTModelsPod.TTDateTime.dateWithoutTime(from: Foundation.Date, calendar: Foundation.Calendar?) -> TTModelsPod.TTDateTime
TTModelsPod.TTDateTime.hasTime.getter : Swift.Bool
static TTModelsPod.TTDateTime.dateTime(with: Foundation.Date, hasTime: Swift.Bool, calendar: Foundation.Calendar?) -> TTModelsPod.TTDateTime
static TTModelsPod.TTDateTime.dateTime(with: Foundation.Date, calendar: Foundation.Calendar?) -> TTModelsPod.TTDateTime
TTModelsPod.TTDateTime.clearTime() -> ()
TTModelsPod.TTDateTime.updateTime(Foundation.Date?) -> ()
TTModelsPod.TTDateTime.dateAndTime.getter : Foundation.Date?
TTModelsPod.TTDateTime.dateAndTime(with: Foundation.Calendar) -> Foundation.Date?
TTModelsPod.TTDateTime.updateDate(Foundation.Date?) -> ()
TTModelsPod.TTDateTime.description.getter : Swift.String
static TTModelsPod.TTDateTime.__derived_struct_equals(TTModelsPod.TTDateTime, TTModelsPod.TTDateTime) -> Swift.Bool
TTModelsPod.TTDateTime.day.modify : Swift.Int
TTModelsPod.TTDateTime.day.getter : Swift.Int
TTModelsPod.TTDateTime.day.setter : Swift.Int
TTModelsPod.TTDateTime.copy() -> TTModelsPod.TTDateTime
TTModelsPod.TTDateTime.init(date: Foundation.Date, hasTime: Swift.Bool, calendar: Foundation.Calendar?) -> TTModelsPod.TTDateTime
TTModelsPod.TTDateTime.date.getter : Foundation.Date?
TTModelsPod.TTDateTime.init(date: Foundation.Date?, time: Foundation.Date?, calendar: Foundation.Calendar?) -> TTModelsPod.TTDateTime
TTModelsPod.TTDateTime.date(with: Foundation.Calendar) -> Foundation.Date?
TTModelsPod.TTDateTime.hash(into: inout Swift.Hasher) -> ()
TTModelsPod.TTDateTime.hour.modify : Swift.Int
TTModelsPod.TTDateTime.hour.getter : Swift.Int
TTModelsPod.TTDateTime.hour.setter : Swift.Int
TTModelsPod.TTDateTime.time.getter : Foundation.Date?
TTModelsPod.TTDateTime.init(year: Swift.Int, month: Swift.Int, day: Swift.Int, hour: Swift.Int, minute: Swift.Int, calendar: Foundation.Calendar?) -> TTModelsPod.TTDateTime
TTModelsPod.TTDateTime.year.modify : Swift.Int
TTModelsPod.TTDateTime.year.getter : Swift.Int
TTModelsPod.TTDateTime.year.setter : Swift.Int
TTModelsPod.TTDateTime.clear() -> ()
TTModelsPod.TTDateTime.month.modify : Swift.Int
TTModelsPod.TTDateTime.month.getter : Swift.Int
TTModelsPod.TTDateTime.month.setter : Swift.Int
TTModelsPod.TTDateTime.minute.modify : Swift.Int
TTModelsPod.TTDateTime.minute.getter : Swift.Int
TTModelsPod.TTDateTime.minute.setter : Swift.Int
TTModelsPod.TTDateTime.hasDate.getter : Swift.Bool
TTModelsPod.TTDateTime.calendar.modify : Foundation.Calendar?
TTModelsPod.TTDateTime.calendar.getter : Foundation.Calendar?
TTModelsPod.TTDateTime.calendar.setter : Foundation.Calendar?
TTModelsPod.TTDateTime.isAllDay.getter : Swift.Bool
TTModelsPod.TTDateTime.clearDate() -> ()
TTModelsPod.TTDateTime.hashValue.getter : Swift.Int
TTModelsPod.TTDateTime.setAllDay() -> ()
TTModelsPod.TTDateTime.init() -> TTModelsPod.TTDateTime
type metadata for TTModelsPod.TTDateTime
static TTModelsPod.TTFileUtils.writeImagesToUploadImagesFolder(with: [__C.NSImage]) -> [Foundation.URL]
static TTModelsPod.TTFileUtils.valueInInGroupDefaults(forKey: Swift.String) -> Any?
static TTModelsPod.TTFileUtils.groupContainer.getter : Foundation.URL
static TTModelsPod.TTFileUtils.groupUserDefaults.getter : __C.NSUserDefaults
static TTModelsPod.TTFileUtils.writeFileToCacheFolder(with: Foundation.Data, fileExtension: Swift.String) -> Foundation.URL?
static TTModelsPod.TTFileUtils.setValueInGroupDefaults(_: Any?, forKey: Swift.String, sync: Swift.Bool) -> ()
TTModelsPod.TTFileUtils.__allocating_init() -> TTModelsPod.TTFileUtils
TTModelsPod.TTFileUtils.init() -> TTModelsPod.TTFileUtils
type metadata for TTModelsPod.TTFileUtils
TTModelsPod.TTFileUtils.__deallocating_deinit
TTModelsPod.TTHabitIcon.init(rawValue: Swift.Int) -> TTModelsPod.TTHabitIcon?
TTModelsPod.TTHabitIcon.rawValue.getter : Swift.Int
type metadata for TTModelsPod.TTHabitIcon
TTModelsPod.TTHabitStep.init(rawValue: Swift.Int) -> TTModelsPod.TTHabitStep?
TTModelsPod.TTHabitStep.rawValue.getter : Swift.Int
type metadata for TTModelsPod.TTHabitStep
TTModelsPod.TTTagEntity.migrateSortTypeToSortOptionIfNeeded() -> ()
TTModelsPod.TTTagEntity.parentName.modify : Swift.String?
TTModelsPod.TTTagEntity.parentName.getter : Swift.String?
TTModelsPod.TTTagEntity.parentName.setter : Swift.String?
TTModelsPod.TTTagEntity.sortOption.modify : TTModelsPod.TTSortOptionTransformableEntity?
TTModelsPod.TTTagEntity.sortOption.getter : TTModelsPod.TTSortOptionTransformableEntity?
TTModelsPod.TTTagEntity.sortOption.setter : TTModelsPod.TTSortOptionTransformableEntity?
TTModelsPod.TTTagEntity.syncStatus.modify : TTModelsPod.TTSyncStatus
TTModelsPod.TTTagEntity.syncStatus.getter : TTModelsPod.TTSyncStatus
TTModelsPod.TTTagEntity.syncStatus.setter : TTModelsPod.TTSyncStatus
TTModelsPod.TTTagEntity.updateName(Swift.String) -> Swift.Bool
TTModelsPod.TTTagEntity.displayName.getter : Swift.String
TTModelsPod.TTTagEntity.updateColor(Swift.String?) -> Swift.Bool
TTModelsPod.TTTagEntity.updateLabel(Swift.String?) -> Swift.Bool
TTModelsPod.TTTagEntity.isInListMode.getter : Swift.Bool
TTModelsPod.TTTagEntity.updateParent(Swift.String?) -> Swift.Bool
TTModelsPod.TTTagEntity.isInKanbanMode.getter : Swift.Bool
static TTModelsPod.TTTagEntity.sortedTagNames(_: Swift.Set<Swift.String>, by: [TTModelsPod.TTTagEntity]) -> [Swift.String]
TTModelsPod.TTTagEntity.updateCollapse(Swift.Bool) -> Swift.Bool
TTModelsPod.TTTagEntity.updateExpanded(Swift.Bool) -> Swift.Bool
TTModelsPod.TTTagEntity.updateSortType(__C.TTTaskSortType) -> Swift.Bool
TTModelsPod.TTTagEntity.updateTimeline(TTModelsPod.TTProjectTimelineConfigurationTransformableEntity?) -> Swift.Bool
TTModelsPod.TTTagEntity.updateViewMode(__C.TTProjectViewMode) -> Swift.Bool
TTModelsPod.TTTagEntity.updateSortOrder(Swift.Int64) -> Swift.Bool
TTModelsPod.TTTagEntity.isInTimelineMode.getter : Swift.Bool
TTModelsPod.TTTagEntity.synchronizableID.getter : Swift.String
TTModelsPod.TTTagEntity.updateSortOption(TTModelsPod.TTSortOptionTransformableEntity?) -> Swift.Bool
static TTModelsPod.TTTagEntity.sortedByDisplayOrder([TTModelsPod.TTTagEntity]) -> [TTModelsPod.TTTagEntity]
static TTModelsPod.TTTagEntity.__derived_struct_equals(TTModelsPod.TTTagEntity, TTModelsPod.TTTagEntity) -> Swift.Bool
TTModelsPod.TTTagEntity.hash(into: inout Swift.Hasher) -> ()
TTModelsPod.TTTagEntity.name.modify : Swift.String
TTModelsPod.TTTagEntity.name.getter : Swift.String
TTModelsPod.TTTagEntity.name.setter : Swift.String
TTModelsPod.TTTagEntity.color.modify : Swift.String?
TTModelsPod.TTTagEntity.color.getter : Swift.String?
TTModelsPod.TTTagEntity.color.setter : Swift.String?
TTModelsPod.TTTagEntity.label.modify : Swift.String?
TTModelsPod.TTTagEntity.label.getter : Swift.String?
TTModelsPod.TTTagEntity.label.setter : Swift.String?
static TTModelsPod.TTTagEntity.create(entityID: Swift.String, accountID: Swift.String, name: Swift.String) -> TTModelsPod.TTTagEntity
TTModelsPod.TTTagEntity.expand() -> Swift.Bool
TTModelsPod.TTTagEntity.collapse() -> Swift.Bool
TTModelsPod.TTTagEntity.init(entityID: Swift.String, accountID: Swift.String, name: Swift.String, parentName: Swift.String?, color: Swift.String?, label: Swift.String?, sortOrder: Swift.Int64, sortType: __C.TTTaskSortType, sortOption: TTModelsPod.TTSortOptionTransformableEntity?, collapsed: Swift.Bool, viewMode: __C.TTProjectViewMode?, zoomLevel: Swift.Int16, timeline: TTModelsPod.TTProjectTimelineConfigurationTransformableEntity?, syncStatus: TTModelsPod.TTSyncStatus) -> TTModelsPod.TTTagEntity
TTModelsPod.TTTagEntity.init(entityID: Swift.String, accountID: Swift.String, name: Swift.String, parentName: Swift.String?, color: Swift.String?) -> TTModelsPod.TTTagEntity
TTModelsPod.TTTagEntity.entityID.modify : Swift.String
TTModelsPod.TTTagEntity.entityID.getter : Swift.String
TTModelsPod.TTTagEntity.entityID.setter : Swift.String
TTModelsPod.TTTagEntity.sortType.modify : __C.TTTaskSortType
TTModelsPod.TTTagEntity.sortType.getter : __C.TTTaskSortType
TTModelsPod.TTTagEntity.sortType.setter : __C.TTTaskSortType
TTModelsPod.TTTagEntity.timeline.modify : TTModelsPod.TTProjectTimelineConfigurationTransformableEntity?
TTModelsPod.TTTagEntity.timeline.getter : TTModelsPod.TTProjectTimelineConfigurationTransformableEntity?
TTModelsPod.TTTagEntity.timeline.setter : TTModelsPod.TTProjectTimelineConfigurationTransformableEntity?
TTModelsPod.TTTagEntity.viewMode.modify : __C.TTProjectViewMode?
TTModelsPod.TTTagEntity.viewMode.getter : __C.TTProjectViewMode?
TTModelsPod.TTTagEntity.viewMode.setter : __C.TTProjectViewMode?
```

## TickTickKit

Raw Swift symbols: 9565

```swift
TickTickKit.TTFocusSyncOperationSyncManager.tempDisableStateChangeNotifierWhenSync.getter : Swift.Bool
TickTickKit.TTFocusSyncOperationSyncManager.batchSyncFocusOptionModel(force: Swift.Bool, fromWebSocket: Swift.Bool, expectedAccountID: Swift.String, completion: ((Swift.Bool) -> ())?) -> ()
TickTickKit.TTFocusSyncOperationSyncManager.focusModelLastCheckPoint.modify : Swift.Int64
TickTickKit.TTFocusSyncOperationSyncManager.focusModelLastCheckPoint.getter : Swift.Int64
TickTickKit.TTFocusSyncOperationSyncManager.focusModelLastCheckPoint.setter : Swift.Int64
TickTickKit.TTFocusSyncOperationSyncManager.shared.unsafeMutableAddressor : TickTickKit.TTFocusSyncOperationSyncManager
static TickTickKit.TTFocusSyncOperationSyncManager.shared.getter : TickTickKit.TTFocusSyncOperationSyncManager
static TickTickKit.TTFocusSyncOperationSyncManager.shared : TickTickKit.TTFocusSyncOperationSyncManager
type metadata for TickTickKit.TTFocusSyncOperationSyncManager
TickTickKit.TTFocusSyncOperationSyncManager.__deallocating_deinit
type metadata for TickTickKit.TTCalSubscriptionEventEvent
TickTickKit.TTHabitSectionCategorySection.habitSectionID.getter : Swift.String
TickTickKit.TTHabitSectionCategorySection.isOthers.getter : Swift.Bool
type metadata for TickTickKit.TTHabitSectionCategorySection
TickTickKit.TTHabitSectionCategorySection.__allocating_init(_: Swift.String, name: Swift.String) -> TickTickKit.TTHabitSectionCategorySection
TickTickKit.TTHabitSectionCategorySection.init(_: Swift.String, name: Swift.String) -> TickTickKit.TTHabitSectionCategorySection
TickTickKit.TTHabitSectionCategorySection.__deallocating_deinit
static TickTickKit.TTEventBus.unregister(target: Swift.AnyObject) -> ()
static TickTickKit.TTEventBus.unregister(_: Swift.String, target: Swift.AnyObject) -> ()
static TickTickKit.TTEventBus.post(_: Swift.String, sender: Swift.AnyObject, userInfo: [Swift.String : Swift.AnyObject]) -> ()
static TickTickKit.TTEventBus.post(_: Swift.String, sender: Swift.AnyObject) -> ()
static TickTickKit.TTEventBus.post(Swift.String) -> ()
static TickTickKit.TTEventBus.register(_: Swift.String, target: Swift.AnyObject, handler: ((Swift.AnyObject?, [Swift.String : Swift.AnyObject]?) -> ())?) -> ()
TickTickKit.TTEventBus.__allocating_init() -> TickTickKit.TTEventBus
TickTickKit.TTEventBus.init() -> TickTickKit.TTEventBus
type metadata for TickTickKit.TTEventBus
TickTickKit.TTEventBus.__deallocating_deinit
static TickTickKit.TTTagCache.sharedCache.getter : TickTickKit.TTTagCache
TickTickKit.TTTagCache.name2index.getter : [Swift.String : __C.NSNumber]
TickTickKit.TTTagCache.sortedTags(in: Swift.Set<Swift.String>) -> [TTModelsPod.TTTagEntity]
TickTickKit.TTTagCache.sortedTagNames(Swift.Set<Swift.String>) -> [Swift.String]
TickTickKit.TTTagCache.name2tagDictionary.getter : [Swift.String : TTModelsPod.TTTagEntity]
TickTickKit.TTTagCache.name2indexDictionary.getter : [Swift.String : __C.NSNumber]
TickTickKit.TTTagCache.sortedTagDisplayNames(Swift.Set<Swift.String>) -> [Swift.String]
TickTickKit.TTTagCache.parentName2childNamesDictionary.getter : [Swift.String : [Swift.String]]
TickTickKit.TTTagCache.tags.getter : [TTModelsPod.TTTagEntity]
TickTickKit.TTTagCache.color(forName: Swift.String) -> __C.NSColor?
TickTickKit.TTTagCache.shared.unsafeMutableAddressor : TickTickKit.TTTagCache
static TickTickKit.TTTagCache.shared.getter : TickTickKit.TTTagCache
static TickTickKit.TTTagCache.shared : TickTickKit.TTTagCache
TickTickKit.TTTagCache.update() -> ()
TickTickKit.TTTagCache.tagNames.getter : [Swift.String]
type metadata for TickTickKit.TTTagCache
TickTickKit.TTTagCache.__deallocating_deinit
type metadata for TickTickKit.TTTagEvent
TickTickKit.DarwinUtils.convert.modify : TTBaseKit.TTConvertUtils?
TickTickKit.DarwinUtils.convert.getter : TTBaseKit.TTConvertUtils?
TickTickKit.DarwinUtils.convert.setter : TTBaseKit.TTConvertUtils?
TickTickKit.DarwinUtils.__allocating_init() -> TickTickKit.DarwinUtils
TickTickKit.DarwinUtils.init() -> TickTickKit.DarwinUtils
type metadata for TickTickKit.DarwinUtils
TickTickKit.DarwinUtils.__deallocating_deinit
TickTickKit.DarwinUtils.deinit
static TickTickKit.TTABTesting.Newuser202406.pullConfigure(((Swift.Bool) -> ())?) -> ()
static TickTickKit.TTABTesting.Newuser202406.recordEventIfNeeded() -> ()
TickTickKit.TTABTesting.Newuser202406.code.unsafeMutableAddressor : Swift.String
static TickTickKit.TTABTesting.Newuser202406.code.getter : Swift.String
static TickTickKit.TTABTesting.Newuser202406.code : Swift.String
TickTickKit.TTABTesting.Newuser202406.Group.id.getter : Swift.String
TickTickKit.TTABTesting.Newuser202406.Group.init(rawValue: Swift.String) -> TickTickKit.TTABTesting.Newuser202406.Group?
TickTickKit.TTABTesting.Newuser202406.Group.rawValue.getter : Swift.String
type metadata for TickTickKit.TTABTesting.Newuser202406.Group
static TickTickKit.TTABTesting.Newuser202406.group.modify : TickTickKit.TTABTesting.Newuser202406.Group
static TickTickKit.TTABTesting.Newuser202406.group.getter : TickTickKit.TTABTesting.Newuser202406.Group
static TickTickKit.TTABTesting.Newuser202406.group.setter : TickTickKit.TTABTesting.Newuser202406.Group
static TickTickKit.TTABTesting.Newuser202406.update(with: Swift.String) -> ()
type metadata for TickTickKit.TTABTesting.Newuser202406
static TickTickKit.TTABTesting.Premium202403.pullConfigure(((Swift.Bool) -> ())?) -> ()
TickTickKit.TTABTesting.Premium202403.code.unsafeMutableAddressor : Swift.String
static TickTickKit.TTABTesting.Premium202403.code.getter : Swift.String
static TickTickKit.TTABTesting.Premium202403.code : Swift.String
TickTickKit.TTABTesting.Premium202403.Group.id.getter : Swift.String
TickTickKit.TTABTesting.Premium202403.Group.init(rawValue: Swift.String) -> TickTickKit.TTABTesting.Premium202403.Group?
TickTickKit.TTABTesting.Premium202403.Group.rawValue.getter : Swift.String
type metadata for TickTickKit.TTABTesting.Premium202403.Group
static TickTickKit.TTABTesting.Premium202403.group.modify : TickTickKit.TTABTesting.Premium202403.Group
static TickTickKit.TTABTesting.Premium202403.group.getter : TickTickKit.TTABTesting.Premium202403.Group
static TickTickKit.TTABTesting.Premium202403.group.setter : TickTickKit.TTABTesting.Premium202403.Group
static TickTickKit.TTABTesting.Premium202403.update(with: Swift.String) -> ()
type metadata for TickTickKit.TTABTesting.Premium202403
static TickTickKit.TTABTesting.allGroupString.modify : Swift.String
static TickTickKit.TTABTesting.allGroupString.getter : Swift.String
static TickTickKit.TTABTesting.allGroupString.setter : Swift.String
static TickTickKit.TTABTesting.cacheOtherBestCodeAndPlan(Swift.String, Swift.String) -> ()
static TickTickKit.TTABTesting.allGroup.modify : [Swift.String]
static TickTickKit.TTABTesting.allGroup.getter : [Swift.String]
static TickTickKit.TTABTesting.allGroup.setter : [Swift.String]
type metadata for TickTickKit.TTABTesting
static TickTickKit.TTAnalytics.notifyError(Swift.Error) -> ()
static TickTickKit.TTAnalytics.recordEvent(_: TickTickKit.TTAnalytics.Category, _: Swift.String, _: Swift.String, sortOption: TTModelsPod.TTSortOptionTransformableEntity?) -> ()
static TickTickKit.TTAnalytics.recordEvent(TickTickKit.TTAnalytics.Category, Swift.String, Swift.String, [Swift.String : Any]?) -> ()
static TickTickKit.TTAnalytics.recordEvent(Swift.String, Swift.String, Swift.String, [Swift.String : Any]?) -> ()
static TickTickKit.TTAnalytics.leaveBreadcrumb(Swift.String) -> ()
static TickTickKit.TTAnalytics.notifyException(__C.NSException) -> ()
static TickTickKit.TTAnalytics.recordUpgradeDataEvent(Swift.String, Swift.String, Swift.String?) -> ()
static TickTickKit.TTAnalytics.applicationWillBecomeActive() -> ()
static TickTickKit.TTAnalytics.applicationDidFinishLaunching(Foundation.Notification) -> ()
static TickTickKit.TTAnalytics.applicationWillFinishLaunching(Foundation.Notification) -> ()
static TickTickKit.TTAnalytics.start() -> ()
TickTickKit.TTAnalytics.Category.init(rawValue: Swift.String) -> TickTickKit.TTAnalytics.Category?
TickTickKit.TTAnalytics.Category.rawValue.getter : Swift.String
type metadata for TickTickKit.TTAnalytics.Category
static TickTickKit.TTAnalytics.setUserId(_: Swift.String, name: Swift.String?) -> ()
TickTickKit.TTAnalytics.__allocating_init() -> TickTickKit.TTAnalytics
TickTickKit.TTAnalytics.init() -> TickTickKit.TTAnalytics
type metadata for TickTickKit.TTAnalytics
TickTickKit.TTAnalytics.__deallocating_deinit
type metadata for TickTickKit.TTTaskEvent
static TickTickKit.TTTaskMover.linkToParent(_: TTModelsPod.TTTaskEntity, allTasks: [TTModelsPod.TTTaskEntity], tasksByParentID: [Swift.String : [TTModelsPod.TTTaskEntity]], descendantsByParentID: [Swift.String : [TTModelsPod.TTTaskEntity]], storage: TickTickKit.TTStorageScope) -> Swift.Bool
static TickTickKit.TTTaskMover.DestinationError.__derived_enum_equals(TickTickKit.TTTaskMover.DestinationError, TickTickKit.TTTaskMover.DestinationError) -> Swift.Bool
TickTickKit.TTTaskMover.DestinationError.hash(into: inout Swift.Hasher) -> ()
TickTickKit.TTTaskMover.DestinationError.hashValue.getter : Swift.Int
type metadata for TickTickKit.TTTaskMover.DestinationError
static TickTickKit.TTTaskMover.moveNotBuildTree(_: [TTModelsPod.TTTaskEntity], toProjectID: Swift.String, columnID: Swift.String?, storage: TickTickKit.TTStorageScope) -> Swift.Bool
static TickTickKit.TTTaskMover.move(_: [TTModelsPod.TTTaskEntity], toProjectID: Swift.String, columnID: Swift.String?, storage: TickTickKit.TTStorageScope) -> Swift.Bool
static TickTickKit.TTTaskMover.move(_: [TTModelsPod.TTTaskEntity], to: TickTickKit.TTTaskMoveDestination, storage: TickTickKit.TTStorageScope) throws -> Swift.Bool
static TickTickKit.TTTaskMover.move(_: TTModelsPod.TTTaskEntity, to: Swift.String, columnID: Swift.String?, storage: TickTickKit.TTStorageScope) -> Swift.Bool
type metadata for TickTickKit.TTTaskMover
TickTickKit.ParseOptions.all.unsafeMutableAddressor : TickTickKit.ParseOptions
static TickTickKit.ParseOptions.all.getter : TickTickKit.ParseOptions
```

## TTGRDBPod

Raw Swift symbols: 544

```swift
TTGRDBPod.SchemaDiff.description.getter : Swift.String
type metadata for TTGRDBPod.SchemaDiff
TTGRDBPod.TTGRDBTargetType.init(rawValue: Swift.String) -> TTGRDBPod.TTGRDBTargetType?
TTGRDBPod.TTGRDBTargetType.rawValue.getter : Swift.String
type metadata for TTGRDBPod.TTGRDBTargetType
static TTGRDBPod.TTGRDBRouteResult.__derived_enum_equals(TTGRDBPod.TTGRDBRouteResult, TTGRDBPod.TTGRDBRouteResult) -> Swift.Bool
TTGRDBPod.TTGRDBRouteResult.hash(into: inout Swift.Hasher) -> ()
TTGRDBPod.TTGRDBRouteResult.hashValue.getter : Swift.Int
type metadata for TTGRDBPod.TTGRDBRouteResult
type metadata for TTGRDBPod.TTGRDBWriteOutcome
TTGRDBPod.TTGRDBBootstrapLock.tryAcquire() throws -> ()
TTGRDBPod.TTGRDBBootstrapLock.__allocating_init(lockFilePath: Swift.String) -> TTGRDBPod.TTGRDBBootstrapLock
TTGRDBPod.TTGRDBBootstrapLock.init(lockFilePath: Swift.String) -> TTGRDBPod.TTGRDBBootstrapLock
TTGRDBPod.TTGRDBBootstrapLock.release() -> ()
TTGRDBPod.TTGRDBBootstrapLock.filePath.getter : Swift.String
TTGRDBPod.TTGRDBBootstrapLock.isLocked() -> Swift.Bool
type metadata for TTGRDBPod.TTGRDBBootstrapLock
TTGRDBPod.TTGRDBBootstrapLock.__deallocating_deinit
TTGRDBPod.TTGRDBBootstrapLock.deinit
TTGRDBPod.TTGRDBHandoffResult.failureReason.getter : Swift.String?
TTGRDBPod.TTGRDBHandoffResult.diffs.getter : [TTGRDBPod.SchemaDiff]
static TTGRDBPod.TTGRDBHandoffResult.failed(diffs: [TTGRDBPod.SchemaDiff]) -> TTGRDBPod.TTGRDBHandoffResult
TTGRDBPod.TTGRDBHandoffResult.success.getter : Swift.Bool
static TTGRDBPod.TTGRDBHandoffResult.succeeded() -> TTGRDBPod.TTGRDBHandoffResult
type metadata for TTGRDBPod.TTGRDBHandoffResult
TTGRDBPod.TTGRDBMetadataTable.validOwner.unsafeMutableAddressor : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.validOwner.getter : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.validOwner : Swift.String
TTGRDBPod.TTGRDBMetadataTable.Columns.singletonId.unsafeMutableAddressor : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.Columns.singletonId.getter : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.Columns.singletonId : Swift.String
TTGRDBPod.TTGRDBMetadataTable.Columns.grdbSchemaVersion.unsafeMutableAddressor : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.Columns.grdbSchemaVersion.getter : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.Columns.grdbSchemaVersion : Swift.String
TTGRDBPod.TTGRDBMetadataTable.Columns.owner.unsafeMutableAddressor : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.Columns.owner.getter : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.Columns.owner : Swift.String
type metadata for TTGRDBPod.TTGRDBMetadataTable.Columns
TTGRDBPod.TTGRDBMetadataTable.tableName.unsafeMutableAddressor : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.tableName.getter : Swift.String
static TTGRDBPod.TTGRDBMetadataTable.tableName : Swift.String
type metadata for TTGRDBPod.TTGRDBMetadataTable
TTGRDBPod.TTGRDBRouteResolver.resolve(bootstrapResult: TTGRDBPod.TTGRDBBootstrapResult, transactionMode: TTGRDBPod.TTGRDBTransactionMode, targetType: TTGRDBPod.TTGRDBTargetType, connectionState: TTGRDBPod.TTGRDBBusinessConnectionState, accountID: Swift.String, schemaVersion: Swift.Int) -> TTGRDBPod.TTGRDBRouteResult
TTGRDBPod.TTGRDBRouteResolver.cacheKey(bootstrapResult: TTGRDBPod.TTGRDBBootstrapResult, targetType: TTGRDBPod.TTGRDBTargetType, connectionState: TTGRDBPod.TTGRDBBusinessConnectionState, accountID: Swift.String, schemaVersion: Swift.Int) -> Swift.String
TTGRDBPod.TTGRDBRouteResolver.__allocating_init() -> TTGRDBPod.TTGRDBRouteResolver
TTGRDBPod.TTGRDBRouteResolver.init() -> TTGRDBPod.TTGRDBRouteResolver
type metadata for TTGRDBPod.TTGRDBRouteResolver
TTGRDBPod.TTGRDBRouteResolver.__deallocating_deinit
TTGRDBPod.TTGRDBRouteResolver.deinit
TTGRDBPod.TTGRDBMetadataReader.read(from: GRDB.DatabasePool) throws -> TTGRDBPod.TTGRDBMetadataRecord?
TTGRDBPod.TTGRDBMetadataReader.read(from: GRDB.DatabaseQueue) throws -> TTGRDBPod.TTGRDBMetadataRecord?
TTGRDBPod.TTGRDBMetadataReader.read(from: GRDB.Database) throws -> TTGRDBPod.TTGRDBMetadataRecord?
TTGRDBPod.TTGRDBMetadataReader.init() -> TTGRDBPod.TTGRDBMetadataReader
type metadata for TTGRDBPod.TTGRDBMetadataReader
TTGRDBPod.TTGRDBMetadataRecord.singletonId.getter : Swift.Int64
TTGRDBPod.TTGRDBMetadataRecord.databaseTableName.unsafeMutableAddressor : Swift.String
static TTGRDBPod.TTGRDBMetadataRecord.databaseTableName.getter : Swift.String
static TTGRDBPod.TTGRDBMetadataRecord.databaseTableName : Swift.String
TTGRDBPod.TTGRDBMetadataRecord.grdbSchemaVersion.getter : Swift.Int64
TTGRDBPod.TTGRDBMetadataRecord.init(row: GRDB.Row) -> TTGRDBPod.TTGRDBMetadataRecord
TTGRDBPod.TTGRDBMetadataRecord.owner.getter : Swift.String
TTGRDBPod.TTGRDBMetadataRecord.encode(to: inout GRDB.PersistenceContainer) -> ()
TTGRDBPod.TTGRDBMetadataRecord.isValid.getter : Swift.Bool
type metadata for TTGRDBPod.TTGRDBMetadataRecord
TTGRDBPod.TTGRDBStorageFactory.__allocating_init(connection: TTGRDBPod.TTGRDBStorageConnection) -> TTGRDBPod.TTGRDBStorageFactory
TTGRDBPod.TTGRDBStorageFactory.init(connection: TTGRDBPod.TTGRDBStorageConnection) -> TTGRDBPod.TTGRDBStorageFactory
TTGRDBPod.TTGRDBStorageFactory.makeTagStorage(accountID: Swift.String) -> TTModelsPod.TTTagStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskStorage(accountID: Swift.String) -> TTModelsPod.TTTaskStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTeamStorage(accountID: Swift.String) -> TTModelsPod.TTTeamStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeUserStorage() -> TTModelsPod.TTUserStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeHabitStorage(accountID: Swift.String) -> TTModelsPod.TTHabitStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTimerStorage(accountID: Swift.String) -> TTModelsPod.TTTimerStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeBackupStorage(accountID: Swift.String) -> TTModelsPod.TTBackupStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeColumnStorage(accountID: Swift.String) -> TTModelsPod.TTColumnStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeCourseStorage(accountID: Swift.String) -> TTModelsPod.TTCourseStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeFilterStorage(accountID: Swift.String) -> TTModelsPod.TTFilterStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeCommentStorage(accountID: Swift.String) -> TTModelsPod.TTCommentStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeHolidayStorage() -> TTModelsPod.TTHolidayStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeProjectStorage(accountID: Swift.String) -> TTModelsPod.TTProjectStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.withAtomicMutation<A>((TTGRDBPod.TTGRDBStorageFactory) throws -> A) throws -> A
TTGRDBPod.TTGRDBStorageFactory.makePomodoroStorage(accountID: Swift.String) -> TTModelsPod.TTPomodoroStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeReminderStorage(accountID: Swift.String) -> TTModelsPod.TTReminderStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTeammateStorage(accountID: Swift.String) -> TTModelsPod.TTTeammateStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeCountdownStorage(accountID: Swift.String) -> TTModelsPod.TTCountdownStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeHabitSkipStorage(accountID: Swift.String) -> TTModelsPod.TTHabitSkipStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeSortOrderStorage(accountID: Swift.String) -> TTModelsPod.TTSortOrderStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTimetableStorage(accountID: Swift.String) -> TTModelsPod.TTTimetableStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeAttachmentStorage(accountID: Swift.String) -> TTModelsPod.TTAttachmentStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeHabitRecordStorage(accountID: Swift.String) -> TTModelsPod.TTHabitRecordStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeNetTempDataStorage(accountID: Swift.String) -> TTModelsPod.TTNetTempDataStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeHabitCheckinStorage(accountID: Swift.String) -> TTModelsPod.TTHabitCheckinStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeHabitSectionStorage(accountID: Swift.String) -> TTModelsPod.TTHabitSectionStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makePomoSettingsStorage(accountID: Swift.String) -> TTModelsPod.TTPomoSettingsStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeProjectGroupStorage(accountID: Swift.String) -> TTModelsPod.TTProjectGroupStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskTemplateStorage(accountID: Swift.String) -> TTModelsPod.TTTaskTemplateStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeUserDocumentStorage(accountID: Swift.String) -> TTModelsPod.TTUserDocumentStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeUserSettingsStorage(accountID: Swift.String) -> TTModelsPod.TTUserSettingsStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeChecklistItemStorage(accountID: Swift.String) -> TTModelsPod.TTChecklistItemStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeCourseArchiveStorage(accountID: Swift.String) -> TTModelsPod.TTCourseArchiveStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeDelayReminderStorage(accountID: Swift.String) -> TTModelsPod.TTDelayReminderStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeHabitSettingsStorage(accountID: Swift.String) -> TTModelsPod.TTHabitSettingsStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeMatrixProfileStorage(accountID: Swift.String) -> TTModelsPod.TTMatrixProfileStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makePresetProjectStorage() -> TTModelsPod.TTPresetProjectStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeRepeatInstanceStorage(accountID: Swift.String) -> TTModelsPod.TTRepeatInstanceStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeHabitCheckCycleStorage(accountID: Swift.String) -> TTModelsPod.TTHabitCheckCycleStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeProjectTemplateStorage(accountID: Swift.String) -> TTModelsPod.TTProjectTemplateStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskAiRecRecordStorage(accountID: Swift.String) -> TTModelsPod.TTTaskAiRecRecordStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskModifyTimesStorage(accountID: Swift.String) -> TTModelsPod.TTTaskModifyTimesStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskTagSortOrderStorage(accountID: Swift.String) -> TTModelsPod.TTTaskTagSortOrderStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskUpdateStatusStorage(accountID: Swift.String) -> TTModelsPod.TTTaskUpdateStatusStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makePublicUserProfileStorage() -> TTModelsPod.TTPublicUserProfileStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeFocusSyncOperationStorage(accountID: Swift.String) -> TTModelsPod.TTFocusSyncOperationStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskCollapsedStatusStorage(accountID: Swift.String) -> TTModelsPod.TTTaskCollapsedStatusStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskPinnedSortOrderStorage(accountID: Swift.String) -> TTModelsPod.TTTaskPinnedSortOrderStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeCalSubscriptionEventStorage(accountID: Swift.String) -> TTModelsPod.TTCalSubscriptionEventStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskDueDateSortOrderStorage(accountID: Swift.String) -> TTModelsPod.TTTaskDueDateSortOrderStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskProjectSortOrderStorage(accountID: Swift.String) -> TTModelsPod.TTTaskProjectSortOrderStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeAIConversationSummaryStorage(accountID: Swift.String) -> TTModelsPod.TTAIConversationSummaryStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeTaskPrioritySortOrderStorage(accountID: Swift.String) -> TTModelsPod.TTTaskPrioritySortOrderStorageProtocol
TTGRDBPod.TTGRDBStorageFactory.makeCalSubscriptionAccountStorage(accountID: Swift.String) -> TTModelsPod.TTCalSubscriptionAccountStorageProtocol
```

## TTCoreDataPod

Raw Swift symbols: 3233

```swift
TTCoreDataPod.TTCountdown.__allocating_init(entity: __C.NSEntityDescription, insertInto: __C.NSManagedObjectContext?) -> TTCoreDataPod.TTCountdown
TTCoreDataPod.TTCountdown.init(entity: __C.NSEntityDescription, insertInto: __C.NSManagedObjectContext?) -> TTCoreDataPod.TTCountdown
type metadata for TTCoreDataPod.TTCountdown
TTCoreDataPod.TTCountdown.__deallocating_deinit
static TTCoreDataPod.TTSortOption.sortConfig(by: [Swift.String : Any]) -> TTCoreDataPod.TTSortOption?
TTCoreDataPod.TTSortOption.description.getter : Swift.String
TTCoreDataPod.TTSortOption.toRemoteDict() -> [Swift.String : Any]
TTCoreDataPod.TTSortOption.statisticsKey.getter : Swift.String
static TTCoreDataPod.TTSortOption.defaultForSmartList(isInbox: Swift.Bool) -> TTCoreDataPod.TTSortOption
static TTCoreDataPod.TTSortOption.supportsSecureCoding.getter : Swift.Bool
static TTCoreDataPod.TTSortOption.defaultForSmartListInTimeline(isInbox: Swift.Bool) -> TTCoreDataPod.TTSortOption
TTCoreDataPod.TTSortOption.copy(with: ObjectiveC.NSZone?) -> Any
TTCoreDataPod.TTSortOption.hash.getter : Swift.Int
TTCoreDataPod.TTSortOption.__allocating_init(coder: __C.NSCoder) -> TTCoreDataPod.TTSortOption?
TTCoreDataPod.TTSortOption.init(coder: __C.NSCoder) -> TTCoreDataPod.TTSortOption?
TTCoreDataPod.TTSortOption.copied() -> Self
TTCoreDataPod.TTSortOption.encode(with: __C.NSCoder) -> ()
TTCoreDataPod.TTSortOption.__allocating_init(groupBy: __C.TTSortOptionGroupKey, orderBy: __C.TTSortOptionOrderKey, orderRule: __C.TTSortOptionOrderRuleKey?) -> TTCoreDataPod.TTSortOption
TTCoreDataPod.TTSortOption.init(groupBy: __C.TTSortOptionGroupKey, orderBy: __C.TTSortOptionOrderKey, orderRule: __C.TTSortOptionOrderRuleKey?) -> TTCoreDataPod.TTSortOption
TTCoreDataPod.TTSortOption.groupBy.modify : __C.TTSortOptionGroupKey
TTCoreDataPod.TTSortOption.groupBy.getter : __C.TTSortOptionGroupKey
TTCoreDataPod.TTSortOption.groupBy.setter : __C.TTSortOptionGroupKey
TTCoreDataPod.TTSortOption.isEqual(Any?) -> Swift.Bool
TTCoreDataPod.TTSortOption.orderBy.modify : __C.TTSortOptionOrderKey
TTCoreDataPod.TTSortOption.orderBy.getter : __C.TTSortOptionOrderKey
TTCoreDataPod.TTSortOption.orderBy.setter : __C.TTSortOptionOrderKey
TTCoreDataPod.TTSortOption.orderRule.modify : __C.TTSortOptionOrderRuleKey?
TTCoreDataPod.TTSortOption.orderRule.getter : __C.TTSortOptionOrderRuleKey?
TTCoreDataPod.TTSortOption.orderRule.setter : __C.TTSortOptionOrderRuleKey?
TTCoreDataPod.TTSortOption.__allocating_init() -> TTCoreDataPod.TTSortOption
TTCoreDataPod.TTSortOption.init() -> TTCoreDataPod.TTSortOption
type metadata for TTCoreDataPod.TTSortOption
TTCoreDataPod.TTSortOption.__deallocating_deinit
TTCoreDataPod.TTUpgradeCore.performUpgrade(from: Swift.String, completion: (Swift.Result<Swift.Bool, Swift.Error>) -> ()) -> ()
TTCoreDataPod.TTUpgradeCore.performUpgrade(from: Swift.String, in: __C.NSManagedObjectContext, completion: (Swift.Bool) -> ()) -> ()
TTCoreDataPod.TTUpgradeCore.shared.unsafeMutableAddressor : TTCoreDataPod.TTUpgradeCore
static TTCoreDataPod.TTUpgradeCore.shared.getter : TTCoreDataPod.TTUpgradeCore
static TTCoreDataPod.TTUpgradeCore.shared : TTCoreDataPod.TTUpgradeCore
TTCoreDataPod.TTUpgradeCore.delegate.modify : TTCoreDataPod.TTUpgradeCoreDelegate?
TTCoreDataPod.TTUpgradeCore.delegate.getter : TTCoreDataPod.TTUpgradeCoreDelegate?
TTCoreDataPod.TTUpgradeCore.delegate.setter : TTCoreDataPod.TTUpgradeCoreDelegate?
type metadata for TTCoreDataPod.TTUpgradeCore
TTCoreDataPod.TTUpgradeCore.__deallocating_deinit
TTCoreDataPod.TTUpgradeCore.deinit
TTCoreDataPod.TTFocusSummary.pomoDuration.modify : Swift.Int
TTCoreDataPod.TTFocusSummary.pomoDuration.getter : Swift.Int
TTCoreDataPod.TTFocusSummary.pomoDuration.setter : Swift.Int
TTCoreDataPod.TTFocusSummary.__allocating_init(userServerID: Swift.Int64, pomoCount: Swift.Int, pomoDuration: Swift.Int, stopwatchDuration: Swift.Int, estimatedPomo: Swift.Int, estimatedDuration: Swift.Int, focuses: [TTCoreDataPod.TTFocusSummaryFocusModel]) -> TTCoreDataPod.TTFocusSummary
TTCoreDataPod.TTFocusSummary.init(userServerID: Swift.Int64, pomoCount: Swift.Int, pomoDuration: Swift.Int, stopwatchDuration: Swift.Int, estimatedPomo: Swift.Int, estimatedDuration: Swift.Int, focuses: [TTCoreDataPod.TTFocusSummaryFocusModel]) -> TTCoreDataPod.TTFocusSummary
TTCoreDataPod.TTFocusSummary.userServerID.modify : Swift.Int64
TTCoreDataPod.TTFocusSummary.userServerID.getter : Swift.Int64
TTCoreDataPod.TTFocusSummary.userServerID.setter : Swift.Int64
TTCoreDataPod.TTFocusSummary.estimatedPomo.modify : Swift.Int
TTCoreDataPod.TTFocusSummary.estimatedPomo.getter : Swift.Int
TTCoreDataPod.TTFocusSummary.estimatedPomo.setter : Swift.Int
TTCoreDataPod.TTFocusSummary.estimatedDuration.modify : Swift.Int
TTCoreDataPod.TTFocusSummary.estimatedDuration.getter : Swift.Int
TTCoreDataPod.TTFocusSummary.estimatedDuration.setter : Swift.Int
TTCoreDataPod.TTFocusSummary.stopwatchDuration.modify : Swift.Int
TTCoreDataPod.TTFocusSummary.stopwatchDuration.getter : Swift.Int
TTCoreDataPod.TTFocusSummary.stopwatchDuration.setter : Swift.Int
TTCoreDataPod.TTFocusSummary.copy(with: ObjectiveC.NSZone?) -> Any
TTCoreDataPod.TTFocusSummary.__allocating_init(coder: __C.NSCoder) -> TTCoreDataPod.TTFocusSummary?
TTCoreDataPod.TTFocusSummary.init(coder: __C.NSCoder) -> TTCoreDataPod.TTFocusSummary?
TTCoreDataPod.TTFocusSummary.focuses.modify : [TTCoreDataPod.TTFocusSummaryFocusModel]
TTCoreDataPod.TTFocusSummary.focuses.getter : [TTCoreDataPod.TTFocusSummaryFocusModel]
TTCoreDataPod.TTFocusSummary.focuses.setter : [TTCoreDataPod.TTFocusSummaryFocusModel]
TTCoreDataPod.TTFocusSummary.isEqual(Any?) -> Swift.Bool
TTCoreDataPod.TTFocusSummary.pomoCount.modify : Swift.Int
TTCoreDataPod.TTFocusSummary.pomoCount.getter : Swift.Int
TTCoreDataPod.TTFocusSummary.pomoCount.setter : Swift.Int
TTCoreDataPod.TTFocusSummary.__allocating_init() -> TTCoreDataPod.TTFocusSummary
TTCoreDataPod.TTFocusSummary.init() -> TTCoreDataPod.TTFocusSummary
type metadata for TTCoreDataPod.TTFocusSummary
TTCoreDataPod.TTFocusSummary.__deallocating_deinit
TTCoreDataPod.TTUserDocument.__allocating_init(entity: __C.NSEntityDescription, insertInto: __C.NSManagedObjectContext?) -> TTCoreDataPod.TTUserDocument
TTCoreDataPod.TTUserDocument.init(entity: __C.NSEntityDescription, insertInto: __C.NSManagedObjectContext?) -> TTCoreDataPod.TTUserDocument
type metadata for TTCoreDataPod.TTUserDocument
TTCoreDataPod.TTUserDocument.__deallocating_deinit
TTCoreDataPod.TTPresetProject.__allocating_init(entity: __C.NSEntityDescription, insertInto: __C.NSManagedObjectContext?) -> TTCoreDataPod.TTPresetProject
TTCoreDataPod.TTPresetProject.init(entity: __C.NSEntityDescription, insertInto: __C.NSManagedObjectContext?) -> TTCoreDataPod.TTPresetProject
TTCoreDataPod.TTPresetProject.update(from: TTModelsPod.TTPresetProjectEntity) -> ()
TTCoreDataPod.TTPresetProject.toEntity() -> TTModelsPod.TTPresetProjectEntity
type metadata for TTCoreDataPod.TTPresetProject
TTCoreDataPod.TTPresetProject.__deallocating_deinit
TTCoreDataPod.TTShortcutModel.description.getter : Swift.String
TTCoreDataPod.TTShortcutModel.copy(with: ObjectiveC.NSZone?) -> Any
TTCoreDataPod.TTShortcutModel.hash.getter : Swift.Int
TTCoreDataPod.TTShortcutModel.__allocating_init(coder: __C.NSCoder) -> TTCoreDataPod.TTShortcutModel?
TTCoreDataPod.TTShortcutModel.init(coder: __C.NSCoder) -> TTCoreDataPod.TTShortcutModel?
TTCoreDataPod.TTShortcutModel.isEqual(Any?) -> Swift.Bool
TTCoreDataPod.TTShortcutModel.__allocating_init(keyCode: Swift.Int32, modifiers: Swift.Int32) -> TTCoreDataPod.TTShortcutModel
TTCoreDataPod.TTShortcutModel.init(keyCode: Swift.Int32, modifiers: Swift.Int32) -> TTCoreDataPod.TTShortcutModel
TTCoreDataPod.TTShortcutModel.keyCode.modify : Swift.Int32
TTCoreDataPod.TTShortcutModel.keyCode.getter : Swift.Int32
TTCoreDataPod.TTShortcutModel.keyCode.setter : Swift.Int32
TTCoreDataPod.TTShortcutModel.modifiers.modify : Swift.Int32
TTCoreDataPod.TTShortcutModel.modifiers.getter : Swift.Int32
TTCoreDataPod.TTShortcutModel.modifiers.setter : Swift.Int32
TTCoreDataPod.TTShortcutModel.__allocating_init() -> TTCoreDataPod.TTShortcutModel
TTCoreDataPod.TTShortcutModel.init() -> TTCoreDataPod.TTShortcutModel
type metadata for TTCoreDataPod.TTShortcutModel
TTCoreDataPod.TTShortcutModel.__deallocating_deinit
TTCoreDataPod.TTCommentMention.userServerID.modify : Swift.Int64
TTCoreDataPod.TTCommentMention.userServerID.getter : Swift.Int64
TTCoreDataPod.TTCommentMention.userServerID.setter : Swift.Int64
TTCoreDataPod.TTCommentMention.copy(with: ObjectiveC.NSZone?) -> Any
TTCoreDataPod.TTCommentMention.__allocating_init(coder: __C.NSCoder) -> TTCoreDataPod.TTCommentMention?
TTCoreDataPod.TTCommentMention.init(coder: __C.NSCoder) -> TTCoreDataPod.TTCommentMention?
TTCoreDataPod.TTCommentMention.atLabel.modify : Swift.String
TTCoreDataPod.TTCommentMention.atLabel.getter : Swift.String
TTCoreDataPod.TTCommentMention.atLabel.setter : Swift.String
TTCoreDataPod.TTCommentMention.__allocating_init() -> TTCoreDataPod.TTCommentMention
TTCoreDataPod.TTCommentMention.init() -> TTCoreDataPod.TTCommentMention
type metadata for TTCoreDataPod.TTCommentMention
TTCoreDataPod.TTCommentMention.__deallocating_deinit
TTCoreDataPod.TTFocusSliceModel.projectName.modify : Swift.String?
TTCoreDataPod.TTFocusSliceModel.projectName.getter : Swift.String?
TTCoreDataPod.TTFocusSliceModel.projectName.setter : Swift.String?
TTCoreDataPod.TTFocusSliceModel.stringOfTagNames.modify : Swift.String?
```

## AppestKit

Raw Swift symbols: 6891

```swift
(extension in AppestKit):Foundation.URL.validTaskID.getter : Swift.String?
(extension in AppestKit):Foundation.URL.validProjectID.getter : Swift.String?
(extension in AppestKit):Foundation.URL.isValidTaskLink.getter : Swift.Bool
(extension in AppestKit):Foundation.URL.queryParamenters.getter : [Swift.String : Swift.String]
(extension in AppestKit):Foundation.URL.action.getter : AppestKit.Appest.AnyGo.Action?
(extension in AppestKit):Foundation.Date.laterDate(Foundation.Date) -> Foundation.Date
(extension in AppestKit):Foundation.Date.earlierDate(Foundation.Date) -> Foundation.Date
(extension in AppestKit):Foundation.Date.init(dateString: Swift.String, format: Swift.String, timeZone: Foundation.TimeZone) -> Foundation.Date
(extension in AppestKit):Foundation.Date.init(dateString: Swift.String, format: Swift.String) -> Foundation.Date
(extension in AppestKit):Foundation.Date.hoursLater(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.hoursUntil.getter : Swift.Int
(extension in AppestKit):Foundation.Date.isTomorrow.getter : Swift.Bool
(extension in AppestKit):Foundation.Date.minutesAgo.getter : Swift.Int
(extension in AppestKit):Foundation.Date.ordinality(of: Foundation.Calendar.Component, in: Foundation.Calendar.Component) -> Swift.Int?
(extension in AppestKit):Foundation.Date.secondsAgo.getter : Swift.Int
(extension in AppestKit):Foundation.Date.weekOfYear.getter : Swift.Int
(extension in AppestKit):Foundation.Date.weeksLater(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.weeksUntil.getter : Swift.Int
(extension in AppestKit):Foundation.Date.yearsLater(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.yearsUntil.getter : Swift.Int
(extension in AppestKit):Foundation.Date.daysEarlier(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.daysInMonth(date: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.daysInMonth.getter : Swift.Int
(extension in AppestKit):Foundation.Date.isYesterday.getter : Swift.Bool
(extension in AppestKit):Foundation.Date.monthsLater(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.monthsUntil.getter : Swift.Int
(extension in AppestKit):Foundation.Date.weekOfMonth.getter : Swift.Int
(extension in AppestKit):Foundation.Date.chunkBetween(date: Foundation.Date) -> AppestKit.TimeChunk
(extension in AppestKit):Foundation.Date.hoursEarlier(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.isInLeapYear.getter : Swift.Bool
(extension in AppestKit):Foundation.Date.minutesLater(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.minutesUntil.getter : Swift.Int
(extension in AppestKit):Foundation.Date.secondsLater(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.secondsUntil.getter : Swift.Int
(extension in AppestKit):Foundation.Date.shortTimeAgo(since: Foundation.Date) -> Swift.String
static (extension in AppestKit):Foundation.Date.shortTimeAgo(since: Foundation.Date) -> Swift.String
(extension in AppestKit):Foundation.Date.toTTCalendar(timeZoneId: Swift.String?) -> TTBaseKit.TTCalendar
(extension in AppestKit):Foundation.Date.weeksEarlier(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.yearsEarlier(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.monthsEarlier(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.minutesEarlier(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.secondsEarlier(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.weekdayOrdinal.getter : Swift.Int
(extension in AppestKit):Foundation.Date.timeAgoSinceNow.getter : Swift.String
(extension in AppestKit):Foundation.Date.yearForWeekOfYear.getter : Swift.Int
(extension in AppestKit):Foundation.Date.isLaterThanOrEqual(to: Foundation.Date) -> Swift.Bool
static (extension in AppestKit):Foundation.Date.+ infix(Foundation.Date, AppestKit.TimeChunk) -> Foundation.Date
static (extension in AppestKit):Foundation.Date.+ infix(Foundation.Date, Swift.Int) -> Foundation.Date
static (extension in AppestKit):Foundation.Date.- infix(Foundation.Date, AppestKit.TimeChunk) -> Foundation.Date
static (extension in AppestKit):Foundation.Date.- infix(Foundation.Date, Swift.Int) -> Foundation.Date
(extension in AppestKit):Foundation.Date.isEarlierThanOrEqual(to: Foundation.Date) -> Swift.Bool
(extension in AppestKit):Foundation.Date.shortTimeAgoSinceNow.getter : Swift.String
(extension in AppestKit):Foundation.Date.ap.unsafeMutableAddressor : AppestKit.APDateClassDSL
static (extension in AppestKit):Foundation.Date.ap.getter : AppestKit.APDateClassDSL
static (extension in AppestKit):Foundation.Date.ap : AppestKit.APDateClassDSL
(extension in AppestKit):Foundation.Date.ap.getter : AppestKit.APDateInstanceDSL
static (extension in AppestKit):Foundation.Date.ap(__C.NSCalendar?) -> AppestKit.APDateClassDSL
(extension in AppestKit):Foundation.Date.ap(__C.NSCalendar?) -> AppestKit.APDateInstanceDSL
(extension in AppestKit):Foundation.Date.add(_: AppestKit.TimeChunk, calendar: Foundation.Calendar) -> Foundation.Date
(extension in AppestKit):Foundation.Date.add(AppestKit.TimeChunk) -> Foundation.Date
(extension in AppestKit):Foundation.Date.day.getter : Swift.Int
(extension in AppestKit):Foundation.Date.day(Swift.Int) -> ()
(extension in AppestKit):Foundation.Date.end(of: AppestKit.Component) -> Foundation.Date
(extension in AppestKit):Foundation.Date.era.getter : Swift.Int
(extension in AppestKit):Foundation.Date.days(from: Foundation.Date, calendar: Foundation.Calendar?) -> Swift.Int
(extension in AppestKit):Foundation.Date.days(from: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.hour.getter : Swift.Int
(extension in AppestKit):Foundation.Date.hour(Swift.Int) -> ()
(extension in AppestKit):Foundation.Date.unit(of: Foundation.Calendar.Component, in: Foundation.Calendar.Component) -> Swift.Int?
(extension in AppestKit):Foundation.Date.week.getter : Swift.Int
(extension in AppestKit):Foundation.Date.init(year: Swift.Int, month: Swift.Int, day: Swift.Int, hour: Swift.Int, minute: Swift.Int, second: Swift.Int) -> Foundation.Date
(extension in AppestKit):Foundation.Date.init(year: Swift.Int, month: Swift.Int, day: Swift.Int) -> Foundation.Date
(extension in AppestKit):Foundation.Date.year.getter : Swift.Int
(extension in AppestKit):Foundation.Date.year(Swift.Int) -> ()
(extension in AppestKit):Foundation.Date.hours(from: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.month.getter : Swift.Int
(extension in AppestKit):Foundation.Date.month(Swift.Int) -> ()
(extension in AppestKit):Foundation.Date.start(of: AppestKit.Component) -> Foundation.Date
(extension in AppestKit):Foundation.Date.weeks(from: Foundation.Date, calendar: Foundation.Calendar?) -> Swift.Int
(extension in AppestKit):Foundation.Date.weeks(from: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.years(from: Foundation.Date, calendar: Foundation.Calendar?) -> Swift.Int
(extension in AppestKit):Foundation.Date.years(from: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.equals(Foundation.Date) -> Swift.Bool
(extension in AppestKit):Foundation.Date.format(with: Swift.String, locale: Foundation.Locale) -> Swift.String
(extension in AppestKit):Foundation.Date.format(with: __C.NSDateFormatterStyle, locale: Foundation.Locale) -> Swift.String
(extension in AppestKit):Foundation.Date.format(with: Swift.String, timeZone: Foundation.TimeZone, locale: Foundation.Locale) -> Swift.String
(extension in AppestKit):Foundation.Date.format(with: __C.NSDateFormatterStyle, timeZone: Foundation.TimeZone, locale: Foundation.Locale) -> Swift.String
(extension in AppestKit):Foundation.Date.format(with: Swift.String, timeZone: Foundation.TimeZone) -> Swift.String
(extension in AppestKit):Foundation.Date.format(with: __C.NSDateFormatterStyle, timeZone: Foundation.TimeZone) -> Swift.String
(extension in AppestKit):Foundation.Date.format(with: Swift.String) -> Swift.String
(extension in AppestKit):Foundation.Date.format(with: __C.NSDateFormatterStyle) -> Swift.String
(extension in AppestKit):Foundation.Date.minute.getter : Swift.Int
(extension in AppestKit):Foundation.Date.minute(Swift.Int) -> ()
(extension in AppestKit):Foundation.Date.months(from: Foundation.Date, calendar: Foundation.Calendar?) -> Swift.Int
(extension in AppestKit):Foundation.Date.months(from: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.second.getter : Swift.Int
(extension in AppestKit):Foundation.Date.second(Swift.Int) -> ()
(extension in AppestKit):Foundation.Date.daysAgo.getter : Swift.Int
(extension in AppestKit):Foundation.Date.isLater(than: Foundation.Date) -> Swift.Bool
(extension in AppestKit):Foundation.Date.isToday.getter : Swift.Bool
(extension in AppestKit):Foundation.Date.minutes(from: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.quarter.getter : Swift.Int
(extension in AppestKit):Foundation.Date.seconds(from: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.timeAgo(since: Foundation.Date, numericDates: Swift.Bool, numericTimes: Swift.Bool) -> Swift.String
static (extension in AppestKit):Foundation.Date.timeAgo(since: Foundation.Date) -> Swift.String
(extension in AppestKit):Foundation.Date.weekday.getter : Swift.Int
(extension in AppestKit):Foundation.Date.hoursAgo.getter : Swift.Int
(extension in AppestKit):Foundation.Date.subtract(AppestKit.TimeChunk) -> Foundation.Date
(extension in AppestKit):Foundation.Date.weeksAgo.getter : Swift.Int
(extension in AppestKit):Foundation.Date.yearsAgo.getter : Swift.Int
(extension in AppestKit):Foundation.Date.component(Foundation.Calendar.Component) -> Swift.Int
(extension in AppestKit):Foundation.Date.daysLater(than: Foundation.Date) -> Swift.Int
(extension in AppestKit):Foundation.Date.daysUntil.getter : Swift.Int
(extension in AppestKit):Foundation.Date.isEarlier(than: Foundation.Date) -> Swift.Bool
static (extension in AppestKit):Foundation.Date.isSameDay(date: Foundation.Date, as: Foundation.Date) -> Swift.Bool
(extension in AppestKit):Foundation.Date.isSameDay(date: Foundation.Date) -> Swift.Bool
(extension in AppestKit):Foundation.Date.isWeekend.getter : Swift.Bool
(extension in AppestKit):Foundation.Date.monthsAgo.getter : Swift.Int
(extension in AppestKit):Foundation.Locale.ap.unsafeMutableAddressor : AppestKit.APLocaleClassDSL_Swift.Type
static (extension in AppestKit):Foundation.Locale.ap.getter : AppestKit.APLocaleClassDSL_Swift.Type
```
