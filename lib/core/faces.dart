/// What he can do for a picture that gold cannot buy: beat the boss of a world,
/// beat a trainer, collect stars, or walk so many metres on the endless road.
enum Deed { boss, trainer, stars, road }

/// A picture for his profile. It shows who he likes to be and changes nothing in
/// a run. What it costs or how to earn it always stands on it.
class FaceDef {
  const FaceDef(this.id, {this.price = 0, this.deed, this.need = 0});

  final String id;

  /// Gold it costs, or the deed that brings it and how much of it.
  final int price;
  final Deed? deed;
  final int need;

  String get pic => 'av_$id';
}

/// First what gold buys, the cheapest first, then what he earns. Saves and the
/// lists of the friends know a picture by its place, counted from 1 (0 is the head
/// of his hero), so new ones only go to the end.
const faces = [
  FaceDef('fennec', price: 100),
  FaceDef('camel', price: 200),
  FaceDef('saluki', price: 350),
  FaceDef('falcon', price: 500),
  FaceDef('oryx', price: 800),
  FaceDef('diver', price: 1200),
  FaceDef('incense', price: 1800),
  FaceDef('smith', price: 2500),
  FaceDef('horse', price: 3500),
  FaceDef('leopard', price: 5000),
  FaceDef('golem', deed: Deed.boss, need: 0),
  FaceDef('captain', deed: Deed.boss, need: 1),
  FaceDef('wolf', deed: Deed.trainer, need: 8),
  FaceDef('sentinel', deed: Deed.stars, need: 100),
  FaceDef('nightwalker', deed: Deed.road, need: 1000),
  FaceDef('lion', deed: Deed.boss, need: 6),
];

/// The picture with this number, or null for the head of his hero.
FaceDef? faceOf(int n) => n > 0 && n <= faces.length ? faces[n - 1] : null;
