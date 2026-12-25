import 'package:flowchart_core/flowchart_core.dart';
import 'package:test/test.dart';

void main() {
  test('grid', () {
    expect(snapToGrid(14, 10), 10);
    expect(snapToGrid(-16, 10), -20);
    expect(() => snapToGrid(1, 0), throwsArgumentError);
    final r = snapBox(const Box(13, 27, 10, 10), const [], grid: 10);
    expect(r.box, const Box(10, 30, 10, 10));
    expect(r.guides, isEmpty);
  });

  test('left edges and centers align', () {
    final r = snapBox(const Box(3, 200, 100, 50), const [Box(0, 0, 100, 50)]);
    expect(r.box, const Box(0, 200, 100, 50));
    // Left, center and right all match.
    expect(r.guides.map((g) => g.position), unorderedEquals([0, 50, 100]));
    expect(r.guides.every((g) => g.vertical), isTrue);
    expect((r.guides.first.start, r.guides.first.end), (0, 250));
  });

  test('equal spacing after and between neighbors', () {
    const others = [Box(0, 0, 50, 50), Box(80, 0, 50, 50)];
    // The gap is 30, so the next box starts at 160.
    final after = snapBox(const Box(163, 10, 20, 20), others);
    expect(after.box.left, 160);
    final gaps =
        after.guides.where((g) => g.kind == GuideKind.spacing).toList();
    expect(gaps.map((g) => (g.start, g.end)), [(50, 80), (130, 160)]);

    // Between boxes 100 apart, a 40 wide box leaves 30 on each side.
    final between = snapBox(const Box(84, 10, 40, 20),
        const [Box(0, 0, 50, 50), Box(150, 0, 50, 50)]);
    expect(between.box.left, 80);
  });

  test('nothing within the threshold', () {
    const box = Box(500, 500, 10, 10);
    final r = snapBox(box, const [Box(0, 0, 50, 50)]);
    expect(r.box, box);
    expect(r.guides, isEmpty);
  });
}
