/// Small seeded random generator. Gives the same numbers on phones and on the
/// web, and its state can be saved with a run.
class Rng {
  Rng(int seed) : state = (seed.abs() % 2147483646) + 1;

  /// One of several rows that belong to the same [seed]. The first numbers of
  /// neighbouring seeds are nearly the same, so a few are thrown away.
  Rng.row(int seed, int n) : state = ((seed.abs() + n * 1013904223) % 2147483646) + 1 {
    for (var i = 0; i < 4; i++) {
      next();
    }
  }

  int state;

  /// 0 (included) to 1 (not included).
  double next() {
    state = (state * 48271) % 2147483647;
    return (state - 1) / 2147483646;
  }

  double range(double a, double b) => a + (b - a) * next();
  int below(int n) => (next() * n).floor();
  bool chance(double p) => next() < p;
}
