import 'package:hive/hive.dart';

/// Represents a single fluid intake entry logged by the user.
class WaterLog {
  const WaterLog({
    required this.id,
    required this.amountMl,
    required this.beverageType,
    required this.timestamp,
  });

  final String id;
  final int amountMl;
  final String beverageType;
  final DateTime timestamp;

  WaterLog copyWith({
    String? id,
    int? amountMl,
    String? beverageType,
    DateTime? timestamp,
  }) {
    return WaterLog(
      id: id ?? this.id,
      amountMl: amountMl ?? this.amountMl,
      beverageType: beverageType ?? this.beverageType,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'amountMl': amountMl,
      'beverageType': beverageType,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory WaterLog.fromJson(Map<String, dynamic> json) {
    return WaterLog(
      id: json['id'] as String,
      amountMl: (json['amountMl'] as num).toInt(),
      beverageType: json['beverageType'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WaterLog &&
        other.id == id &&
        other.amountMl == amountMl &&
        other.beverageType == beverageType &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode => Object.hash(id, amountMl, beverageType, timestamp);

  @override
  String toString() {
    return 'WaterLog(id: $id, amountMl: $amountMl, '
        'beverageType: $beverageType, timestamp: $timestamp)';
  }
}

/// Manual Hive TypeAdapter for [WaterLog] (no code generation required).
class WaterLogAdapter extends TypeAdapter<WaterLog> {
  @override
  final int typeId = 0;

  @override
  WaterLog read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return WaterLog(
      id: fields[0] as String,
      amountMl: fields[1] as int,
      beverageType: fields[2] as String,
      timestamp: DateTime.fromMillisecondsSinceEpoch(fields[3] as int),
    );
  }

  @override
  void write(BinaryWriter writer, WaterLog obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.amountMl)
      ..writeByte(2)
      ..write(obj.beverageType)
      ..writeByte(3)
      ..write(obj.timestamp.millisecondsSinceEpoch);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WaterLogAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
