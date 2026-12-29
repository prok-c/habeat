/// The places where a visitor can be. Each has room for one 16 by 16 drawing.
enum Spot {
  fireside(x: 78, y: 51, leavesRight: true),
  trees(x: 4, y: 48, leavesRight: false),
  meadow(x: 103, y: 53, leavesRight: true),
  tentTop(x: 31, y: 31, leavesRight: false),
  rightTreetop(x: 96, y: 26, leavesRight: true),
  leftTreetop(x: 10, y: 26, leavesRight: false);

  const Spot({required this.x, required this.y, required this.leavesRight});

  /// The top left corner, in the scene's pixels.
  final int x;
  final int y;

  /// The side of the scene that is the shorter way out.
  final bool leavesRight;
}
