export function ordinal(value) {
  if (!Number.isInteger(value) || value < 1 || value > 31) return "—";
  const suffix = value % 100 >= 11 && value % 100 <= 13
    ? "th"
    : ({ 1: "st", 2: "nd", 3: "rd" }[value % 10] || "th");
  return `${value}${suffix}`;
}
