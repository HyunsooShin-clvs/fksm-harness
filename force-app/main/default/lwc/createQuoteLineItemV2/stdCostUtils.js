/**
 * REQ-SAL-002: ERP List Price 응답의 표준원가 값 정리
 * createQuoteLineItemV2.searchPrice 가 사용한다. 값이 없으면 빈 값, 형식 오류면 빈 값 + invalid.
 */

/**
 * 표준원가 금액 — 쉼표·공백을 지운 숫자 문자열
 * @param {String|Number} raw - ERP 응답 값
 * @returns {{value: String, invalid: Boolean}}
 */
export function normalizeStdCost(raw) {
  if (raw === undefined || raw === null) return { value: "", invalid: false };
  const text = String(raw).replace(/[,\s]/g, "");
  if (text === "") return { value: "", invalid: false };
  if (!/^-?\d+(\.\d+)?$/.test(text)) return { value: "", invalid: true };
  return { value: text, invalid: false };
}

/**
 * 표준원가 기준일 — YYYY-MM-DD 이고 실제 있는 날짜만 받는다
 * @param {String} raw - ERP 응답 값
 * @returns {{value: String, invalid: Boolean}}
 */
export function normalizeStdCostDate(raw) {
  if (raw === undefined || raw === null) return { value: "", invalid: false };
  const text = String(raw).trim();
  if (text === "") return { value: "", invalid: false };
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(text);
  if (!match) return { value: "", invalid: true };
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const date = new Date(Date.UTC(year, month - 1, day));
  const isValid =
    date.getUTCFullYear() === year &&
    date.getUTCMonth() === month - 1 &&
    date.getUTCDate() === day;
  return isValid
    ? { value: text, invalid: false }
    : { value: "", invalid: true };
}
