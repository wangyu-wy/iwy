# iWy 算法交叉验证脚本（无 Mac 环境时的对照实现）
# 与 Packages/HealthCore 的 Swift 实现逐条对照：百分位插值、基线、恢复分、压力分档、睡眠汇总、习惯 streak。
# 用法：python tools/algorithm-crosscheck/crosscheck.py

import bisect
import sys

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")


def percentile(values, p):
    """线性插值百分位（就近秩），对应 BaselineCalculator.percentile"""
    sorted_vals = sorted(v for v in values if v == v and abs(v) != float("inf"))
    if not sorted_vals:
        return None
    if len(sorted_vals) == 1:
        return sorted_vals[0]
    rank = (p / 100) * (len(sorted_vals) - 1)
    lo = int(rank // 1)
    hi = int(-((-rank) // 1))  # ceil
    frac = rank - lo
    if lo == hi:
        return sorted_vals[lo]
    return sorted_vals[lo] * (1 - frac) + sorted_vals[hi] * frac


class Baseline:
    def __init__(self, hrv_daily, resting_hr_daily, sleep_hours, respiratory_daily):
        self.sample_count = max(len(hrv_daily), len(resting_hr_daily))
        self.hrv_median = percentile(hrv_daily, 50) or 0
        self.hrv_p25 = percentile(hrv_daily, 25) or self.hrv_median
        self.hrv_p75 = percentile(hrv_daily, 75) or self.hrv_median
        self.resting_hr_median = percentile(resting_hr_daily, 50) or 0
        self.resting_hr_p25 = percentile(resting_hr_daily, 25) or self.resting_hr_median
        self.resting_hr_p75 = percentile(resting_hr_daily, 75) or self.resting_hr_median
        self.sleep_hours_median = percentile(sleep_hours, 50) or 0
        self.respiratory_median = percentile(respiratory_daily, 50) or 0

    @property
    def is_reliable(self):
        return self.sample_count >= 7


def relative_deviation(value, p25, p75):
    """对应 RecoveryCalculator.relativeDeviation"""
    span = max(p75 - p25, 0.0001)
    if value >= p75:
        return min((value - p75) / span, 1)
    if value <= p25:
        return max((value - p25) / span, -1)
    mid = (p25 + p75) / 2
    return (value - mid) / span


def clamp_unit(v):
    return min(max(v, -1), 1)


def recovery_score(hrv_today, resting_hr_today, last_sleep, respiratory_today, baseline):
    """对应 RecoveryCalculator.compute（权重 HRV .40 / RHR .25 / 睡眠 .25 / 呼吸 .10）"""
    if not baseline.is_reliable:
        return 50, "yellow", ["warmup"]

    factors = []
    weighted = 0.0
    total_weight = 0.0

    if hrv_today is not None and baseline.hrv_p75 > 0:
        dev = relative_deviation(hrv_today, baseline.hrv_p25, baseline.hrv_p75)
        c = clamp_unit(dev * 0.8 if hrv_today > baseline.hrv_p75 else dev)
        factors.append(("hrv", c))
        weighted += c * 0.40
        total_weight += 0.40

    if resting_hr_today is not None and baseline.resting_hr_median > 0:
        dev = relative_deviation(resting_hr_today, baseline.resting_hr_p25, baseline.resting_hr_p75)
        c = clamp_unit(-(dev if resting_hr_today > baseline.resting_hr_p75 else dev * 0.8))
        factors.append(("rhr", c))
        weighted += c * 0.25
        total_weight += 0.25

    if last_sleep is not None and baseline.sleep_hours_median > 0:
        duration_dev = (last_sleep["totalHours"] - baseline.sleep_hours_median) / baseline.sleep_hours_median
        deep_ratio = last_sleep["deepHours"] / last_sleep["totalHours"] if last_sleep["totalHours"] > 0 else 0
        deep_bonus = 0.15 if deep_ratio >= 0.15 else (0 if deep_ratio >= 0.10 else -0.15)
        c = clamp_unit(duration_dev * 0.7 + deep_bonus)
        factors.append(("sleep", c))
        weighted += c * 0.25
        total_weight += 0.25

    if respiratory_today is not None and baseline.respiratory_median > 0:
        dev = (respiratory_today - baseline.respiratory_median) / baseline.respiratory_median
        c = clamp_unit(-dev * 0.8)
        factors.append(("resp", c))
        weighted += c * 0.10
        total_weight += 0.10

    if total_weight == 0:
        return 50, "yellow", ["nodata"]

    normalized = weighted / total_weight
    raw = (normalized + 1) / 2 * 100
    score = int(round(min(max(raw, 0), 100)))
    band = "green" if score >= 67 else ("yellow" if score >= 34 else "red")
    return score, band, [f[0] for f in factors]


def stress_level(hrv_mean, hr_mean, hr_min, baseline):
    """对应 StressClassifier.classify"""
    points = 0.0
    hrv_stress = False
    hr_stress = False

    if hrv_mean is not None and baseline.hrv_median > 0:
        dev = (hrv_mean - baseline.hrv_median) / baseline.hrv_median
        if dev < -0.40:
            points += 3
        elif dev < -0.25:
            points += 1
        elif dev > 0.10:
            points -= 1
        hrv_stress = dev < -0.25

    if hr_mean is not None and baseline.resting_hr_median > 0:
        dev = (hr_mean - baseline.resting_hr_median) / baseline.resting_hr_median
        min_high = (hr_min if hr_min is not None else hr_mean) > baseline.resting_hr_p75
        if dev > 0.20 and min_high:
            points += 2
            hr_stress = True
        elif dev > 0.20:
            points += 1
        elif dev < -0.05:
            points -= 1

    if hrv_stress and hr_stress:
        points += 1

    if points >= 3:
        return "overload"
    if points >= 1:
        return "tense"
    if points < 0:
        return "calm"
    return "moderate"


def sleep_sessions(intervals, nap_min_hours=1.0, gap_hours=3.0):
    """对应 SleepSummarizer.sessions：返回 [(total, deep, rem, core, awake)]"""
    sorted_intervals = sorted(intervals, key=lambda i: i["start"])
    groups, current = [], []
    for interval in sorted_intervals:
        if current and interval["start"] - current[-1]["end"] > gap_hours * 3600:
            groups.append(current)
            current = [interval]
        else:
            current.append(interval)
    if current:
        groups.append(current)

    result = []
    for group in groups:
        asleep = [i for i in group if i["stage"] in ("rem", "core", "deep")]
        asleep_hours = sum(i["durationHours"] for i in asleep)
        if asleep_hours < nap_min_hours:
            continue
        def hours(stage):
            return sum(i["durationHours"] for i in group if i["stage"] == stage)
        result.append((asleep_hours, hours("deep"), hours("rem"), hours("core"), hours("awake")))
    return result


def habit_streak(daily_amounts, target, today_complete):
    """对应 HabitsEngine.streak：daily_amounts = {day_offset_from_yesterday: amount}"""
    streak = 0
    if not today_complete:
        pass  # 今天未完成先跳过，从昨天开始数
    day = -1 if not today_complete else 0
    # daily_amounts 键：0=今天, -1=昨天 ...
    while daily_amounts.get(day, 0) >= target:
        streak += 1
        day -= 1
    return streak


def main():
    failures = []

    def check(name, actual, expect, near=None):
        if near is not None:
            ok = abs(actual - expect) <= near
        else:
            ok = actual == expect
        status = "PASS" if ok else "FAIL"
        print(f"[{status}] {name}: actual={actual} expect={expect}")
        if not ok:
            failures.append(name)

    # ── 百分位插值 ──
    check("percentile(50) of 1..30", percentile(list(range(1, 31)), 50), 15.5)
    check("percentile(25) of 1..30", percentile(list(range(1, 31)), 25), 8.25)
    check("percentile(75) of 1..30", percentile(list(range(1, 31)), 75), 22.75)
    check("percentile(50) of [10,20,30,40]", percentile([10, 20, 30, 40], 50), 25)
    check("percentile(25) of [10,20,30,40]", percentile([10, 20, 30, 40], 25), 17.5)

    # ── 恢复分三场景 ──
    baseline = Baseline(
        hrv_daily=[45.0] * 30,
        resting_hr_daily=[60.0] * 30,
        sleep_hours=[7.5] * 30,
        respiratory_daily=[14.0] * 30,
    )
    # 场景1 全基线：睡眠深睡16% → +0.15×0.25 → 53 分黄带
    score, band, factors = recovery_score(
        45, 60, {"totalHours": 7.5, "deepHours": 1.2}, 14, baseline)
    check("recovery all-at-baseline score", score, 53, near=1)
    check("recovery all-at-baseline band", band, "yellow")
    check("recovery all-at-baseline factors", factors, ["hrv", "rhr", "sleep", "resp"])
    # 场景2 恶化日：HRV 27→dev 被 0.0001 span 钳到 -1；RHR 69 钳 +1 取反 -1；睡5h 深睡6% → -0.383；呼吸 +14% → -0.114
    # weighted = -0.757 → score 12（红带）
    score, band, _ = recovery_score(
        27, 69, {"totalHours": 5.0, "deepHours": 0.3}, 16, baseline)
    check("recovery bad-day score", score, 12, near=1)
    check("recovery bad-day band", band, "red")
    # 场景3 优秀日：HRV 60 钳 +1×0.8=0.8、RHR 55 钳 -1×0.8 取反 +0.8、睡8.5h 深睡19% → 0.243、呼吸13 → +0.057
    # weighted = 0.586 → score 79（绿带）
    score, band, _ = recovery_score(
        60, 55, {"totalHours": 8.5, "deepHours": 1.6}, 13, baseline)
    check("recovery great-day score", score, 79, near=1)
    check("recovery great-day band", band, "green")

    # ── 压力分档（与 Swift makeBaseline 一致：HRV 50 / RHR 60）──
    # 分档规则：≥3 过载、1–2 紧张、<0 平静、其余 一般
    stress_baseline = Baseline(
        hrv_daily=[50.0] * 30,
        resting_hr_daily=[60.0] * 30,
        sleep_hours=[7.5],
        respiratory_daily=[14.0],
    )
    check("stress calm", stress_level(58, 58, 55, stress_baseline), "calm")
    check("stress overload(HRV单信号-44%)", stress_level(28, None, None, stress_baseline), "overload")
    check("stress tense(仅HRV-30%)", stress_level(35, 60, 55, stress_baseline), "tense")
    check("stress overload(双信号)", stress_level(28, 75, 70, stress_baseline), "overload")
    check("stress tense(仅心率+25%)", stress_level(50, 75, 70, stress_baseline), "tense")

    # ── 睡眠汇总 ──
    base_ts = 1733078400  # 2024-12-01 16:00 UTC（本地日无所谓，只测聚合）
    intervals = []
    stages_cycle = ["core", "deep", "core", "rem", "core"]
    for i in range(16):
        start = base_ts + i * 1800
        intervals.append({"start": start, "end": start + 1800,
                          "stage": stages_cycle[i % 5], "durationHours": 0.5})
    sessions = sleep_sessions(intervals)
    check("sleep 16x30min → 1 session", len(sessions), 1)
    if sessions:
        total, deep, rem, core, awake = sessions[0]
        check("sleep total 8.0h", total, 8.0, near=0.01)
        check("sleep deep 1.5h(deep×3段)", deep, 1.5, near=0.01)
        check("sleep rem 1.5h(rem×3段)", rem, 1.5, near=0.01)
        check("sleep core 5.0h(core×10段)", core, 5.0, near=0.01)
    nap = [{"start": base_ts, "end": base_ts + 1500, "stage": "core", "durationHours": 25 / 60}]
    check("nap fragment filtered", len(sleep_sessions(nap)), 0)

    # ── 习惯 streak ──
    check("streak 3天连续(今天2/8未完成)", habit_streak({-1: 8, -2: 8, -3: 8, 0: 2}, 8, False), 3)
    check("streak 今天已完成连续2天", habit_streak({0: 3, -1: 3}, 3, True), 2)
    check("streak 昨天断了归零", habit_streak({0: 8, -1: 0, -2: 8}, 8, True), 1)

    print()
    if failures:
        print(f"✗ {len(failures)} 项不一致: {failures}")
        raise SystemExit(1)
    print("✓ 全部通过：Swift 实现与 Python 对照模型一致")


if __name__ == "__main__":
    main()
