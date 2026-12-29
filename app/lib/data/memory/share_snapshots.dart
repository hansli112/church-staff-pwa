part of 'memory_backend.dart';

/// [ShareSnapshotData] of a [MemoryChurchData], refusing as firestore.rules
/// do (shareSnapshots): whoever arranges the service, in a service the
/// church has.
class _MemoryShareSnapshots implements ShareSnapshotData {
  _MemoryShareSnapshots(this._c);

  final MemoryChurchData _c;

  Map<String, ShareSnapshot> get _kept => _c._b.shareSnapshots.putIfAbsent(_c.churchId, () => {});

  void _requireArranges(String service) {
    final me = _c._b.requireMember(_c.churchId);
    if (!_c._b.services[_c.churchId]!.ids.contains(service) || !me.arranges(service).any) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
  }

  @override
  Future<ShareSnapshot?> last(String service, Day month) async {
    _requireArranges(service);
    return _kept[SharedMonth.idFor(service, month)];
  }

  @override
  Future<void> keep(SharedMonth month, {required bool whole}) async {
    _requireArranges(month.service);
    _kept[month.id] = ShareSnapshot(
      month: month.keptOver(_kept[month.id], whole: whole),
      at: _c._b.clock(),
      by: _c._uid!,
    );
  }
}
