import { normalizeStdCost, normalizeStdCostDate } from "../stdCostUtils";

describe("REQ-SAL-002 normalizeStdCost", () => {
  it.each([
    ["1234.56", "1234.56"],
    [" 1,234,567.5 ", "1234567.5"],
    ["0", "0"],
    ["-10", "-10"],
    [1500, "1500"]
  ])("숫자 %p → %p", (raw, expected) => {
    expect(normalizeStdCost(raw)).toEqual({ value: expected, invalid: false });
  });

  it.each([undefined, null, "", "  "])(
    "값 없음 %p → 빈 값, 경고 없음",
    (raw) => {
      expect(normalizeStdCost(raw)).toEqual({ value: "", invalid: false });
    }
  );

  it.each(["abc", "12a", "1.2.3", "₩1000", "1e5"])(
    "형식 오류 %p → 빈 값 + invalid",
    (raw) => {
      expect(normalizeStdCost(raw)).toEqual({ value: "", invalid: true });
    }
  );
});

describe("REQ-SAL-002 normalizeStdCostDate", () => {
  it.each(["2026-01-15", " 2024-02-29 ", "2026-12-31"])(
    "올바른 날짜 %p",
    (raw) => {
      expect(normalizeStdCostDate(raw)).toEqual({
        value: raw.trim(),
        invalid: false
      });
    }
  );

  it.each([undefined, null, ""])("값 없음 %p → 빈 값, 경고 없음", (raw) => {
    expect(normalizeStdCostDate(raw)).toEqual({ value: "", invalid: false });
  });

  it.each([
    "20260115",
    "2026/01/15",
    "2026-1-5",
    "2026-02-30",
    "2025-02-29",
    "2026-13-01"
  ])("형식·날짜 오류 %p → 빈 값 + invalid", (raw) => {
    expect(normalizeStdCostDate(raw)).toEqual({ value: "", invalid: true });
  });
});
