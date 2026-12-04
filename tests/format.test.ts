import { describe, expect, it } from 'vitest';
import { formatNumber } from '../src/core/format';

describe('formatNumber', () => {
  it('shows small numbers plainly', () => {
    expect(formatNumber(0)).toBe('0');
    expect(formatNumber(7)).toBe('7');
    expect(formatNumber(2.5)).toBe('2.5');
    expect(formatNumber(950)).toBe('950');
    expect(formatNumber(999.9)).toBe('999');
  });

  it('uses suffixes with 3 significant digits', () => {
    expect(formatNumber(1000)).toBe('1.00K');
    expect(formatNumber(12_345)).toBe('12.3K');
    expect(formatNumber(123_456)).toBe('123K');
    expect(formatNumber(4.2e9)).toBe('4.20B');
  });

  it('carries over when rounding hits 1000', () => {
    expect(formatNumber(999_999)).toBe('1.00M');
  });

  it('falls back to scientific notation past the suffix list', () => {
    expect(formatNumber(1e36)).toBe('1.00e36');
  });

  it('handles negatives and non-finite values', () => {
    expect(formatNumber(-12_345)).toBe('-12.3K');
    expect(formatNumber(Infinity)).toBe('∞');
  });
});
