import 'dart:math' as math;

import '../models/look.dart';

/// Colour pipeline shared by preview and export.
/// Matrices are 5x5 (row-major) acting on [r, g, b, a, 1] with channel values
/// in 0..255, so the first 20 numbers can go straight into Flutter's
/// `ColorFilter.matrix`.
typedef Matrix5 = List<double>;

Matrix5 identity5() => [
      1, 0, 0, 0, 0, //
      0, 1, 0, 0, 0, //
      0, 0, 1, 0, 0, //
      0, 0, 0, 1, 0, //
      0, 0, 0, 0, 1,
    ];

/// Returns `a * b`: b is applied first, then a.
Matrix5 mul5(Matrix5 a, Matrix5 b) {
  final out = List<double>.filled(25, 0);
  for (var r = 0; r < 5; r++) {
    for (var c = 0; c < 5; c++) {
      var sum = 0.0;
      for (var k = 0; k < 5; k++) {
        sum += a[r * 5 + k] * b[k * 5 + c];
      }
      out[r * 5 + c] = sum;
    }
  }
  return out;
}

Matrix5 scaleOffset5(double r, double g, double b,
    [double or = 0, double og = 0, double ob = 0]) {
  final m = identity5();
  m[0] = r;
  m[6] = g;
  m[12] = b;
  m[4] = or;
  m[9] = og;
  m[14] = ob;
  return m;
}

/// [k] = 1 leaves contrast unchanged.
Matrix5 contrast5(double k) {
  final o = 128 * (1 - k);
  return scaleOffset5(k, k, k, o, o, o);
}

/// [s] = 1 leaves saturation unchanged, 0 is greyscale.
Matrix5 saturation5(double s) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final m = identity5();
  m[0] = lr * (1 - s) + s;
  m[1] = lg * (1 - s);
  m[2] = lb * (1 - s);
  m[5] = lr * (1 - s);
  m[6] = lg * (1 - s) + s;
  m[7] = lb * (1 - s);
  m[10] = lr * (1 - s);
  m[11] = lg * (1 - s);
  m[12] = lb * (1 - s) + s;
  return m;
}

class FilterDef {
  const FilterDef(this.id, this.name, this.premium, this.build);

  final String id;
  final String name;

  /// Premium filters need an unlocked premium plan.
  final bool premium;
  final Matrix5 Function() build;
}

final List<FilterDef> filterDefs = [
  FilterDef('none', 'None', false, identity5),
  FilterDef('bw', 'Black & White', false, () => saturation5(0)),
  FilterDef('warm', 'Warm', false,
      () => scaleOffset5(1.08, 1.0, 0.92, 6, 0, -6)),
  FilterDef('cool', 'Cool', false,
      () => scaleOffset5(0.93, 1.0, 1.08, -4, 0, 6)),
  FilterDef(
      'cinematic',
      'Cinematic',
      true,
      () => mul5(scaleOffset5(1.05, 1.0, 0.94),
          mul5(contrast5(1.15), saturation5(0.9)))),
  FilterDef('dark', 'Dark', true,
      () => mul5(contrast5(1.1), scaleOffset5(0.8, 0.8, 0.8))),
  FilterDef('vintage', 'Vintage', true, () {
    const t = 0.6;
    final m = identity5();
    const sepia = [
      0.393, 0.769, 0.189, //
      0.349, 0.686, 0.168, //
      0.272, 0.534, 0.131,
    ];
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        m[r * 5 + c] = (r == c ? 1 - t : 0) + t * sepia[r * 3 + c];
      }
    }
    m[4] = 10;
    m[9] = 8;
    return mul5(m, contrast5(0.92));
  }),
  FilterDef('contrast', 'High Contrast', true,
      () => mul5(contrast5(1.5), saturation5(1.15))),
];

FilterDef filterById(String id) =>
    filterDefs.firstWhere((f) => f.id == id, orElse: () => filterDefs.first);

/// Combined colour matrix of a look: exposure, brightness, contrast,
/// saturation, then the filter.
Matrix5 lookMatrix(VideoLook look) {
  var m = identity5();
  void apply(Matrix5 step) => m = mul5(step, m);

  if (look.exposure != 0) {
    final g = _pow2(look.exposure * 1.5);
    apply(scaleOffset5(g, g, g));
  }
  if (look.brightness != 0) {
    final o = look.brightness * 60;
    apply(scaleOffset5(1, 1, 1, o, o, o));
  }
  if (look.contrast != 0) apply(contrast5(1 + look.contrast));
  if (look.saturation != 0) apply(saturation5(1 + look.saturation));
  if (look.filterId != 'none') apply(filterById(look.filterId).build());
  return m;
}

double _pow2(double x) => math.pow(2, x).toDouble();

/// First four rows, as Flutter's `ColorFilter.matrix` expects.
List<double> toColorFilterValues(Matrix5 m) => m.sublist(0, 20);
