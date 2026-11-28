/// A phone this one can send to (found by mDNS or added manually in B mode).
class Peer {
  final String name;
  final String host;
  final int port;
  final String fp;
  final bool manual;

  const Peer({required this.name, required this.host, required this.port, required this.fp, this.manual = false});

  @override
  String toString() => 'Peer($name, $host:$port, ${fp.length > 8 ? fp.substring(0, 8) : fp}, manual=$manual)';
}
