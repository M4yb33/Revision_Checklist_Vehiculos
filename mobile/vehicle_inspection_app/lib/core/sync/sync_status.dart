enum SyncStatus {
  pending('PENDING'),
  sent('SENT'),
  conflict('CONFLICT'),
  error('ERROR');

  const SyncStatus(this.value);

  final String value;

  static SyncStatus fromValue(String raw) {
    return SyncStatus.values.firstWhere(
      (status) => status.value == raw,
      orElse: () => throw ArgumentError('Invalid sync status: $raw'),
    );
  }
}
