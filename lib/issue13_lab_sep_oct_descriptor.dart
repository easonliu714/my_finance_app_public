/// Fixed official B Lab 115-09-10 source custody only. No native or prize authority.
enum LabSepOctRole { sorted, drawOrder }

class LabSepOctSource {
  const LabSepOctSource._(this.role, this.url, this.bytes, this.sha256);
  final LabSepOctRole role;
  final String url;
  final int bytes;
  final String sha256;
  static const period = '115-09-10';
  static const tier = 'cloud-500';
  static const pages = 87000;
  static const officialGroups = 4350000;
  static const descriptorVersion = 'cloud500-source-v1';
  static const sorted = LabSepOctSource._(
    LabSepOctRole.sorted,
    'https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_sorted_AI_D.pdf',
    135200171,
    'bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005',
  );
  static const draw = LabSepOctSource._(
    LabSepOctRole.drawOrder,
    'https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_AI_D.pdf',
    165808376,
    'fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1',
  );

  String get namespace =>
      '${period}_${tier}_${role == LabSepOctRole.sorted ? 'SORTED' : 'DRAW_ORDER'}_${sha256}_$descriptorVersion';
}

