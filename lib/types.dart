typedef Data = Map<String, dynamic>;

class Problem implements Exception {
  final String message;
  const Problem(this.message);
  @override
  String toString() => message;
}
