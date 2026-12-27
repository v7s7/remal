/// The arm of a hero that shoots, as the parts of a puppet (tool/art, `node build.js rigs`), in game units, y down.
class ArmShape {
  const ArmShape({
    required this.aim,
    required this.sleeve,
    required this.fore,
    required this.front,
    required this.hand,
    required this.shoulder,
    required this.elbow,
    required this.fist,
    required this.quiver,
    required this.mouth,
  });

  /// Left, top, width and height of the pictures: his body without the arm, measured from his sash, the sleeve
  /// from his shoulder, the forearm from his elbow.
  final (double, double, double, double) aim, sleeve, fore;

  /// The middle of the hand that holds the bow out, and the box around it.
  final (double, double) front;
  final (double, double, double, double) hand;

  /// Where the arm hangs on him.
  final (double, double) shoulder;

  /// The elbow in the picture of the sleeve, and the middle of the fist in that of the forearm.
  final (double, double) elbow, fist;

  /// The feathers in his quiver, and its mouth.
  final (double, double) quiver, mouth;
}
