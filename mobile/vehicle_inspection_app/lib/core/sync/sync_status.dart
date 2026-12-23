enum SyncStatus {
  pendiente('PENDIENTE'),
  enviado('ENVIADO'),
  conflicto('CONFLICTO'),
  error('ERROR');

  const SyncStatus(this.value);

  final String value;

  static SyncStatus fromValue(String raw) {
    return SyncStatus.values.firstWhere(
      (status) => status.value == raw,
      orElse: () => throw ArgumentError('Estado de sincronizacion invalido: $raw'),
    );
  }
}
