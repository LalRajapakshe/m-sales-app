// Four double-precision rounding steps, not a business quantity tolerance.
const double _relativeQuantityPrecision = 4 * 2.220446049250313e-16;

bool exceedsAvailableQuantity(double requested, double available) {
  if (requested <= available) {
    return false;
  }

  final double scale =
      requested.abs() > available.abs() ? requested.abs() : available.abs();
  return requested - available > scale * _relativeQuantityPrecision;
}
