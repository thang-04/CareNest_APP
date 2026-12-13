import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/features/parent/parent_home/data/fake_parent_home_source.dart';

typedef AffectedChild = ({int guardianId, String name});

class PhoneOption {
  const PhoneOption(
    this.childId,
    this.childName,
    this.guardianId,
    this.guardianName,
    this.phone,
    this.loginNumber,
    this.children,
  );
  final String childId, childName, guardianName, phone;
  final int guardianId;
  final bool loginNumber;
  final List<AffectedChild> children;

  factory PhoneOption.fromJson(Map row) => PhoneOption(
    row['childId'].toString(),
    row['childName'] as String,
    row['guardianId'] as int,
    row['guardianName'] as String,
    row['phone'] as String,
    row['loginNumber'] == true,
    [
      for (final child in row['affectedChildren'] as List)
        (name: child['name'] as String, guardianId: child['guardianId'] as int),
    ],
  );
}

abstract interface class ParentPhoneChangeSource {
  Future<List<PhoneOption>> options();
  Future<void> submit(PhoneOption option, String number, String reason);
}

class LiveParentPhoneChangeSource implements ParentPhoneChangeSource {
  LiveParentPhoneChangeSource(this.api);
  final MobileApi api;
  static const path = '/parent/phone-change-requests';
  @override
  Future<List<PhoneOption>> options() async {
    final data = await api.json('GET', '$path/options') as List;
    return data.cast<Map>().map(PhoneOption.fromJson).toList();
  }

  @override
  Future<void> submit(PhoneOption option, String number, String reason) async {
    await api.json(
      'POST',
      path,
      body: {
        'childId': int.parse(option.childId),
        'guardianId': option.guardianId,
        'newPhone': number,
        'reason': reason,
        'expectedLoginNumber': option.loginNumber,
        'expectedPhone': option.phone,
        'expectedGuardianIds': [
          for (final child in option.children) child.guardianId,
        ],
      },
    );
  }
}

class PreviewParentPhoneChangeSource implements ParentPhoneChangeSource {
  const PreviewParentPhoneChangeSource();
  @override
  Future<List<PhoneOption>> options() async {
    const children = FakeParentHomeSource.children;
    return [
      for (final (index, child) in children.indexed)
        for (final (guardian, name, phone) in [
          (1, 'Thu Lan', '0912345678'),
          (2, 'Văn Hùng', '0987654321'),
        ])
          PhoneOption(
            child.id,
            child.fullName,
            index * 2 + guardian,
            name,
            phone,
            guardian == 1,
            [
              for (final (i, sibling) in children.indexed)
                (guardianId: i * 2 + guardian, name: sibling.fullName),
            ],
          ),
    ];
  }

  @override
  Future<void> submit(PhoneOption option, String number, String reason) async {}
}
