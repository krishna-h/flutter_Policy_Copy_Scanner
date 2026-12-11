import 'package:hive/hive.dart';

/// Step 6: policy record stored in Hive (hand-written adapter, no build_runner).
class Policy extends HiveObject {
  String policyNumber;
  String insurerName;
  String policyHolderName;
  String policyType;
  String startDate;
  String endDate;
  String premiumAmount;
  String sumInsured;
  String vehicleNumber;
  String mobile;
  String email;
  String? sourceFilePath;
  DateTime createdAt;

  Policy({
    required this.policyNumber,
    required this.insurerName,
    required this.policyHolderName,
    required this.policyType,
    required this.startDate,
    required this.endDate,
    required this.premiumAmount,
    required this.sumInsured,
    required this.vehicleNumber,
    required this.mobile,
    required this.email,
    this.sourceFilePath,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}

class PolicyAdapter extends TypeAdapter<Policy> {
  @override
  final int typeId = 0;

  @override
  Policy read(BinaryReader reader) {
    final n = reader.readByte();
    final f = <int, dynamic>{for (var i = 0; i < n; i++) reader.readByte(): reader.read()};
    String s(int k) => (f[k] as String?) ?? '';
    return Policy(
      policyNumber: s(0),
      insurerName: s(1),
      policyHolderName: s(2),
      policyType: s(3),
      startDate: s(4),
      endDate: s(5),
      premiumAmount: s(6),
      sumInsured: s(7),
      vehicleNumber: s(8),
      mobile: s(9),
      email: s(10),
      sourceFilePath: f[11] as String?,
      createdAt: f[12] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, Policy obj) {
    final fields = <dynamic>[
      obj.policyNumber, obj.insurerName, obj.policyHolderName, obj.policyType,
      obj.startDate, obj.endDate, obj.premiumAmount, obj.sumInsured,
      obj.vehicleNumber, obj.mobile, obj.email, obj.sourceFilePath, obj.createdAt,
    ];
    writer.writeByte(fields.length);
    for (var i = 0; i < fields.length; i++) {
      writer
        ..writeByte(i)
        ..write(fields[i]);
    }
  }
}
