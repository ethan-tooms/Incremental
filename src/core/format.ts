const SUFFIXES = ['', 'K', 'M', 'B', 'T', 'Qa', 'Qi', 'Sx', 'Sp', 'Oc', 'No', 'Dc'];

/**
 * Formats a number for display: 950 → "950", 12_345 → "12.3K", 4.2e9 → "4.20B".
 * Past the suffix list it falls back to scientific notation (e.g. "1.00e36").
 */
export function formatNumber(n: number): string {
  if (!Number.isFinite(n)) return n > 0 ? '∞' : n < 0 ? '-∞' : 'NaN';
  if (n < 0) return '-' + formatNumber(-n);
  if (n < 1000) return Number.isInteger(n) ? String(n) : n < 10 ? n.toFixed(1) : String(Math.floor(n));

  const tier = Math.floor(Math.log10(n) / 3);
  if (tier >= SUFFIXES.length) return n.toExponential(2).replace('e+', 'e');

  const scaled = n / Math.pow(1000, tier);
  // 3 significant digits: 1.23K, 12.3K, 123K. Rounding can push 999.95 → "1000", so carry over.
  const digits = scaled >= 100 ? 0 : scaled >= 10 ? 1 : 2;
  const rounded = Number(scaled.toFixed(digits));
  if (rounded >= 1000) return formatNumber(Math.pow(1000, tier + 1));
  return rounded.toFixed(digits) + SUFFIXES[tier];
}
