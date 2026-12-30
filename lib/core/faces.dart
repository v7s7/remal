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

/// Saves and the lists of the friends know a picture by its place, counted from 1
/// (0 is the head of his hero), so new ones only go to the end. He sees them in
/// the order of [faceOrder].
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
  FaceDef('fan', price: 900),
  FaceDef('coffee', price: 1500),
  FaceDef('gamer', price: 2200),
  FaceDef('racer', price: 3000),
  FaceDef('dune', price: 4200),
  FaceDef('driver', price: 6000),
  FaceDef('bisht', price: 8000),
  FaceDef('hawker', price: 12000),
  FaceDef('royal', price: 20000),
  FaceDef('stallion', deed: Deed.trainer, need: 10),
  FaceDef('astronaut', deed: Deed.stars, need: 160),
  FaceDef('goldguard', deed: Deed.road, need: 2000),
];

/// Their numbers as he sees them: first what gold buys, the cheapest first, then what he earns.
final List<int> faceOrder = [for (var n = 1; n <= faces.length; n++) n]..sort((a, b) {
    final x = faces[a - 1], y = faces[b - 1];
    if ((x.price > 0) != (y.price > 0)) return x.price > 0 ? -1 : 1;
    return x.price != y.price ? x.price.compareTo(y.price) : a.compareTo(b);
  });

/// The picture that a win over this trainer brings, or 0.
int trainerFace(int step) => faces.indexWhere((f) => f.deed == Deed.trainer && f.need == step) + 1;

/// The picture with this number, or null for the head of his hero.
FaceDef? faceOf(int n) => n > 0 && n <= faces.length ? faces[n - 1] : null;
