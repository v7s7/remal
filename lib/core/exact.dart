import 'dart:math' as math;

// Sine, cosine and angles that come out the same on every phone and in every
// browser. The ones in dart:math may differ in the last digit from one system to
// the next, and a run that is played again on another phone would slowly drift
// away from the first. Only + - * / and the square root are used here: those are
// exact everywhere.

const double _half = math.pi / 2, _turn = math.pi * 2;

double sin(double a) {
  var x = a - (a / _turn).roundToDouble() * _turn;
  if (x > _half) x = math.pi - x;
  if (x < -_half) x = -math.pi - x;
  final q = x * x;
  // the row x - x³/3! + x⁵/5! ..., from the far end
  var s = 1.0;
  for (var n = 18; n >= 2; n -= 2) {
    s = 1 - q / (n * (n + 1)) * s;
  }
  return x * s;
}

double cos(double a) => sin(a + _half);

double atan2(double y, double x) {
  if (x == 0 && y == 0) return 0;
  final far = y.abs() > x.abs(), t = far ? x / y : y / x;
  var a = _atan(t);
  if (far) a = (t < 0 ? -_half : _half) - a;
  if (x >= 0) return far && y < 0 && a > 0 ? a - math.pi : (far && y > 0 && a < 0 ? a + math.pi : a);
  if (far) return y > 0 ? (a < 0 ? a + math.pi : a) : (a > 0 ? a - math.pi : a);
  return y >= 0 ? a + math.pi : a - math.pi;
}

/// For -1 to 1. Halving the angle twice makes the row short.
double _atan(double t) {
  final a = t / (1 + math.sqrt(1 + t * t)), b = a / (1 + math.sqrt(1 + a * a)), q = b * b;
  var s = 0.0;
  for (var n = 23; n >= 1; n -= 2) {
    s = 1 / n - q * s;
  }
  return 4 * b * s;
}

/// [x] times itself [n] times.
double power(double x, int n) {
  var r = 1.0;
  for (var i = 0; i < n; i++) {
    r *= x;
  }
  return r;
}
