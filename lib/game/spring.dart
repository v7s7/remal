/// A value on a spring: pushed away, it swings back to 0. Everything that
/// recoils uses one, so nothing ever jumps back into place.
class Spring {
  Spring(this.stiff, this.damp);

  final double stiff, damp;
  double at = 0, speed = 0;

  void push(double v) => speed += v;

  void move(double dt) {
    var left = dt;
    while (left > 1e-6) {
      final d = left < 1 / 120 ? left : 1 / 120;
      speed -= (stiff * at + damp * speed) * d;
      at += speed * d;
      left -= d;
    }
    if (at.abs() < 1e-4 && speed.abs() < 1e-3) at = speed = 0;
  }
}
