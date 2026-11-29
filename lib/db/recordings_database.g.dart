// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recordings_database.dart';

// ignore_for_file: type=lint
class Recording extends Table with TableInfo<Recording, RecordingData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Recording(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  late final GeneratedColumn<String> uuid = GeneratedColumn<String>(
    'uuid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (length(uuid) = 36)',
  );
  static const VerificationMeta _startDateMeta = const VerificationMeta(
    'startDate',
  );
  late final GeneratedColumn<int> startDate = GeneratedColumn<int>(
    'start_date',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _endDateMeta = const VerificationMeta(
    'endDate',
  );
  late final GeneratedColumn<int> endDate = GeneratedColumn<int>(
    'end_date',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (end_date IS NULL OR end_date >= start_date)',
  );
  static const VerificationMeta _datapointCountMeta = const VerificationMeta(
    'datapointCount',
  );
  late final GeneratedColumn<int> datapointCount = GeneratedColumn<int>(
    'datapoint_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 0 CHECK (datapoint_count >= 0)',
    defaultValue: const CustomExpression('0'),
  );
  static const VerificationMeta _durationMeta = const VerificationMeta(
    'duration',
  );
  late final GeneratedColumn<int> duration = GeneratedColumn<int>(
    'duration',
    aliasedName,
    true,
    generatedAs: GeneratedAs(
      const CustomExpression(
        'CASE WHEN end_date IS NULL THEN NULL ELSE end_date - start_date END',
      ),
      false,
    ),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'GENERATED ALWAYS AS (CASE WHEN end_date IS NULL THEN NULL ELSE end_date - start_date END) VIRTUAL',
  );
  @override
  List<GeneratedColumn> get $columns => [
    uuid,
    startDate,
    endDate,
    datapointCount,
    duration,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recording';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordingData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('uuid')) {
      context.handle(
        _uuidMeta,
        uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta),
      );
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('start_date')) {
      context.handle(
        _startDateMeta,
        startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta),
      );
    } else if (isInserting) {
      context.missing(_startDateMeta);
    }
    if (data.containsKey('end_date')) {
      context.handle(
        _endDateMeta,
        endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta),
      );
    }
    if (data.containsKey('datapoint_count')) {
      context.handle(
        _datapointCountMeta,
        datapointCount.isAcceptableOrUnknown(
          data['datapoint_count']!,
          _datapointCountMeta,
        ),
      );
    }
    if (data.containsKey('duration')) {
      context.handle(
        _durationMeta,
        duration.isAcceptableOrUnknown(data['duration']!, _durationMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {uuid};
  @override
  RecordingData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordingData(
      uuid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uuid'],
      )!,
      startDate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_date'],
      )!,
      endDate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_date'],
      ),
      datapointCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}datapoint_count'],
      )!,
      duration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration'],
      ),
    );
  }

  @override
  Recording createAlias(String alias) {
    return Recording(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class RecordingData extends DataClass implements Insertable<RecordingData> {
  final String uuid;
  final int startDate;
  final int? endDate;
  final int datapointCount;
  final int? duration;
  const RecordingData({
    required this.uuid,
    required this.startDate,
    this.endDate,
    required this.datapointCount,
    this.duration,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['uuid'] = Variable<String>(uuid);
    map['start_date'] = Variable<int>(startDate);
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<int>(endDate);
    }
    map['datapoint_count'] = Variable<int>(datapointCount);
    return map;
  }

  RecordingCompanion toCompanion(bool nullToAbsent) {
    return RecordingCompanion(
      uuid: Value(uuid),
      startDate: Value(startDate),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
      datapointCount: Value(datapointCount),
    );
  }

  factory RecordingData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordingData(
      uuid: serializer.fromJson<String>(json['uuid']),
      startDate: serializer.fromJson<int>(json['start_date']),
      endDate: serializer.fromJson<int?>(json['end_date']),
      datapointCount: serializer.fromJson<int>(json['datapoint_count']),
      duration: serializer.fromJson<int?>(json['duration']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'uuid': serializer.toJson<String>(uuid),
      'start_date': serializer.toJson<int>(startDate),
      'end_date': serializer.toJson<int?>(endDate),
      'datapoint_count': serializer.toJson<int>(datapointCount),
      'duration': serializer.toJson<int?>(duration),
    };
  }

  RecordingData copyWith({
    String? uuid,
    int? startDate,
    Value<int?> endDate = const Value.absent(),
    int? datapointCount,
    Value<int?> duration = const Value.absent(),
  }) => RecordingData(
    uuid: uuid ?? this.uuid,
    startDate: startDate ?? this.startDate,
    endDate: endDate.present ? endDate.value : this.endDate,
    datapointCount: datapointCount ?? this.datapointCount,
    duration: duration.present ? duration.value : this.duration,
  );
  @override
  String toString() {
    return (StringBuffer('RecordingData(')
          ..write('uuid: $uuid, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('datapointCount: $datapointCount, ')
          ..write('duration: $duration')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(uuid, startDate, endDate, datapointCount, duration);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordingData &&
          other.uuid == this.uuid &&
          other.startDate == this.startDate &&
          other.endDate == this.endDate &&
          other.datapointCount == this.datapointCount &&
          other.duration == this.duration);
}

class RecordingCompanion extends UpdateCompanion<RecordingData> {
  final Value<String> uuid;
  final Value<int> startDate;
  final Value<int?> endDate;
  final Value<int> datapointCount;
  final Value<int> rowid;
  const RecordingCompanion({
    this.uuid = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.datapointCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordingCompanion.insert({
    required String uuid,
    required int startDate,
    this.endDate = const Value.absent(),
    this.datapointCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : uuid = Value(uuid),
       startDate = Value(startDate);
  static Insertable<RecordingData> custom({
    Expression<String>? uuid,
    Expression<int>? startDate,
    Expression<int>? endDate,
    Expression<int>? datapointCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (uuid != null) 'uuid': uuid,
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
      if (datapointCount != null) 'datapoint_count': datapointCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordingCompanion copyWith({
    Value<String>? uuid,
    Value<int>? startDate,
    Value<int?>? endDate,
    Value<int>? datapointCount,
    Value<int>? rowid,
  }) {
    return RecordingCompanion(
      uuid: uuid ?? this.uuid,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      datapointCount: datapointCount ?? this.datapointCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (uuid.present) {
      map['uuid'] = Variable<String>(uuid.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<int>(startDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<int>(endDate.value);
    }
    if (datapointCount.present) {
      map['datapoint_count'] = Variable<int>(datapointCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordingCompanion(')
          ..write('uuid: $uuid, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('datapointCount: $datapointCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class Datapoint extends Table with TableInfo<Datapoint, DatapointData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Datapoint(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'PRIMARY KEY',
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _temperatureMeta = const VerificationMeta(
    'temperature',
  );
  late final GeneratedColumn<int> temperature = GeneratedColumn<int>(
    'temperature',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (temperature BETWEEN 0 AND 255)',
  );
  static const VerificationMeta _recordingIdMeta = const VerificationMeta(
    'recordingId',
  );
  late final GeneratedColumn<String> recordingId = GeneratedColumn<String>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES recording(uuid)ON DELETE CASCADE',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    timestamp,
    temperature,
    recordingId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'datapoint';
  @override
  VerificationContext validateIntegrity(
    Insertable<DatapointData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('temperature')) {
      context.handle(
        _temperatureMeta,
        temperature.isAcceptableOrUnknown(
          data['temperature']!,
          _temperatureMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_temperatureMeta);
    }
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(
          data['recording_id']!,
          _recordingIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DatapointData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DatapointData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      temperature: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}temperature'],
      )!,
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recording_id'],
      )!,
    );
  }

  @override
  Datapoint createAlias(String alias) {
    return Datapoint(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class DatapointData extends DataClass implements Insertable<DatapointData> {
  final int id;
  final int timestamp;
  final int temperature;
  final String recordingId;
  const DatapointData({
    required this.id,
    required this.timestamp,
    required this.temperature,
    required this.recordingId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['timestamp'] = Variable<int>(timestamp);
    map['temperature'] = Variable<int>(temperature);
    map['recording_id'] = Variable<String>(recordingId);
    return map;
  }

  DatapointCompanion toCompanion(bool nullToAbsent) {
    return DatapointCompanion(
      id: Value(id),
      timestamp: Value(timestamp),
      temperature: Value(temperature),
      recordingId: Value(recordingId),
    );
  }

  factory DatapointData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DatapointData(
      id: serializer.fromJson<int>(json['id']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      temperature: serializer.fromJson<int>(json['temperature']),
      recordingId: serializer.fromJson<String>(json['recording_id']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'timestamp': serializer.toJson<int>(timestamp),
      'temperature': serializer.toJson<int>(temperature),
      'recording_id': serializer.toJson<String>(recordingId),
    };
  }

  DatapointData copyWith({
    int? id,
    int? timestamp,
    int? temperature,
    String? recordingId,
  }) => DatapointData(
    id: id ?? this.id,
    timestamp: timestamp ?? this.timestamp,
    temperature: temperature ?? this.temperature,
    recordingId: recordingId ?? this.recordingId,
  );
  DatapointData copyWithCompanion(DatapointCompanion data) {
    return DatapointData(
      id: data.id.present ? data.id.value : this.id,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      temperature: data.temperature.present
          ? data.temperature.value
          : this.temperature,
      recordingId: data.recordingId.present
          ? data.recordingId.value
          : this.recordingId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DatapointData(')
          ..write('id: $id, ')
          ..write('timestamp: $timestamp, ')
          ..write('temperature: $temperature, ')
          ..write('recordingId: $recordingId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, timestamp, temperature, recordingId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DatapointData &&
          other.id == this.id &&
          other.timestamp == this.timestamp &&
          other.temperature == this.temperature &&
          other.recordingId == this.recordingId);
}

class DatapointCompanion extends UpdateCompanion<DatapointData> {
  final Value<int> id;
  final Value<int> timestamp;
  final Value<int> temperature;
  final Value<String> recordingId;
  const DatapointCompanion({
    this.id = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.temperature = const Value.absent(),
    this.recordingId = const Value.absent(),
  });
  DatapointCompanion.insert({
    this.id = const Value.absent(),
    required int timestamp,
    required int temperature,
    required String recordingId,
  }) : timestamp = Value(timestamp),
       temperature = Value(temperature),
       recordingId = Value(recordingId);
  static Insertable<DatapointData> custom({
    Expression<int>? id,
    Expression<int>? timestamp,
    Expression<int>? temperature,
    Expression<String>? recordingId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (timestamp != null) 'timestamp': timestamp,
      if (temperature != null) 'temperature': temperature,
      if (recordingId != null) 'recording_id': recordingId,
    });
  }

  DatapointCompanion copyWith({
    Value<int>? id,
    Value<int>? timestamp,
    Value<int>? temperature,
    Value<String>? recordingId,
  }) {
    return DatapointCompanion(
      id: id ?? this.id,
      timestamp: timestamp ?? this.timestamp,
      temperature: temperature ?? this.temperature,
      recordingId: recordingId ?? this.recordingId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (temperature.present) {
      map['temperature'] = Variable<int>(temperature.value);
    }
    if (recordingId.present) {
      map['recording_id'] = Variable<String>(recordingId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DatapointCompanion(')
          ..write('id: $id, ')
          ..write('timestamp: $timestamp, ')
          ..write('temperature: $temperature, ')
          ..write('recordingId: $recordingId')
          ..write(')'))
        .toString();
  }
}

abstract class _$RecordingsDatabase extends GeneratedDatabase {
  _$RecordingsDatabase(QueryExecutor e) : super(e);
  $RecordingsDatabaseManager get managers => $RecordingsDatabaseManager(this);
  late final Recording recording = Recording(this);
  late final Index recordingOneOpen = Index(
    'recording_one_open',
    'CREATE UNIQUE INDEX recording_one_open ON recording ((1)) WHERE end_date IS NULL',
  );
  late final Datapoint datapoint = Datapoint(this);
  late final Index datapointByRecordingTime = Index(
    'datapoint_by_recording_time',
    'CREATE INDEX datapoint_by_recording_time ON datapoint (recording_id, timestamp, id)',
  );
  late final Trigger datapointCountInsert = Trigger(
    'CREATE TRIGGER datapoint_count_insert AFTER INSERT ON datapoint BEGIN UPDATE recording SET datapoint_count = datapoint_count + 1 WHERE uuid = NEW.recording_id;END',
    'datapoint_count_insert',
  );
  late final Trigger datapointRecordingOpen = Trigger(
    'CREATE TRIGGER datapoint_recording_open BEFORE INSERT ON datapoint WHEN (SELECT end_date FROM recording WHERE uuid = NEW.recording_id) IS NOT NULL BEGIN SELECT RAISE (ABORT, \'recording is closed\');END',
    'datapoint_recording_open',
  );
  Future<int> openRecording(String uuid, int startDate) {
    return customInsert(
      'INSERT INTO recording (uuid, start_date, datapoint_count) VALUES (?1, ?2, 0)',
      variables: [Variable<String>(uuid), Variable<int>(startDate)],
      updates: {this.recording},
    );
  }

  Future<int> closeRecording(int? endDate, String uuid) {
    return customUpdate(
      'UPDATE recording SET end_date = ?1 WHERE uuid = ?2 AND end_date IS NULL',
      variables: [Variable<int>(endDate), Variable<String>(uuid)],
      updates: {this.recording},
      updateKind: UpdateKind.update,
    );
  }

  Future<int> closeAbandoned() {
    return customUpdate(
      'UPDATE recording SET end_date = MAX(start_date, COALESCE((SELECT MAX(timestamp) FROM datapoint WHERE recording_id = recording.uuid), start_date)) WHERE end_date IS NULL',
      variables: [],
      updates: {this.recording},
      updateKind: UpdateKind.update,
    );
  }

  Future<int> deleteRecording(String uuid) {
    return customUpdate(
      'DELETE FROM recording WHERE uuid = ?1',
      variables: [Variable<String>(uuid)],
      updates: {this.recording},
      updateKind: UpdateKind.delete,
    );
  }

  Selectable<RecordingData> allRecordings() {
    return customSelect(
      'SELECT * FROM recording ORDER BY start_date DESC, uuid',
      variables: [],
      readsFrom: {this.recording},
    ).asyncMap(this.recording.mapFromRow);
  }

  Selectable<RecordingData> pastRecordings() {
    return customSelect(
      'SELECT * FROM recording WHERE end_date IS NOT NULL ORDER BY start_date DESC, uuid',
      variables: [],
      readsFrom: {this.recording},
    ).asyncMap(this.recording.mapFromRow);
  }

  Selectable<RecordingData> recordingByUuid(String uuid) {
    return customSelect(
      'SELECT * FROM recording WHERE uuid = ?1',
      variables: [Variable<String>(uuid)],
      readsFrom: {this.recording},
    ).asyncMap(this.recording.mapFromRow);
  }

  Selectable<DatapointData> samplesOfRecording(String recordingId) {
    return customSelect(
      'SELECT * FROM datapoint WHERE recording_id = ?1 ORDER BY timestamp, id',
      variables: [Variable<String>(recordingId)],
      readsFrom: {this.datapoint},
    ).asyncMap(this.datapoint.mapFromRow);
  }

  Selectable<int?> newestTimestamp(String recordingId) {
    return customSelect(
      'SELECT MAX(timestamp) AS newest FROM datapoint WHERE recording_id = ?1',
      variables: [Variable<String>(recordingId)],
      readsFrom: {this.datapoint},
    ).map((QueryRow row) => row.readNullable<int>('newest'));
  }

  Selectable<DatapointData> samplesInRange(int start, int end) {
    return customSelect(
      'SELECT * FROM datapoint WHERE timestamp >= ?1 AND timestamp < ?2 ORDER BY timestamp, id',
      variables: [Variable<int>(start), Variable<int>(end)],
      readsFrom: {this.datapoint},
    ).asyncMap(this.datapoint.mapFromRow);
  }

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    recording,
    recordingOneOpen,
    datapoint,
    datapointByRecordingTime,
    datapointCountInsert,
    datapointRecordingOpen,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'recording',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('datapoint', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'datapoint',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [TableUpdate('recording', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'datapoint',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
  ]);
}

typedef $RecordingCreateCompanionBuilder = RecordingCompanion Function({
  required String uuid,
  required int startDate,
  Value<int?> endDate,
  Value<int> datapointCount,
  Value<int> rowid,
});
typedef $RecordingUpdateCompanionBuilder = RecordingCompanion Function({
  Value<String> uuid,
  Value<int> startDate,
  Value<int?> endDate,
  Value<int> datapointCount,
  Value<int> rowid,
});

final class $RecordingReferences
    extends BaseReferences<_$RecordingsDatabase, Recording, RecordingData> {
  $RecordingReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<Datapoint, List<DatapointData>>
  _datapointRefsTable(_$RecordingsDatabase db) => MultiTypedResultKey.fromTable(
    db.datapoint,
    aliasName: 'recording__uuid__datapoint__recording_id',
  );

  $DatapointProcessedTableManager get datapointRefs {
    final manager = $DatapointTableManager($_db, $_db.datapoint).filter(
      (f) => f.recordingId.uuid.sqlEquals($_itemColumn<String>('uuid')!),
    );

    final cache = $_typedResult.readTableOrNull(_datapointRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $RecordingFilterComposer
    extends Composer<_$RecordingsDatabase, Recording> {
  $RecordingFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get datapointCount => $composableBuilder(
    column: $table.datapointCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get duration => $composableBuilder(
    column: $table.duration,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> datapointRefs(
    Expression<bool> Function($DatapointFilterComposer f) f,
  ) {
    final $DatapointFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.uuid,
      referencedTable: $db.datapoint,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $DatapointFilterComposer(
            $db: $db,
            $table: $db.datapoint,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $RecordingOrderingComposer
    extends Composer<_$RecordingsDatabase, Recording> {
  $RecordingOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get uuid => $composableBuilder(
    column: $table.uuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get datapointCount => $composableBuilder(
    column: $table.datapointCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get duration => $composableBuilder(
    column: $table.duration,
    builder: (column) => ColumnOrderings(column),
  );
}

class $RecordingAnnotationComposer
    extends Composer<_$RecordingsDatabase, Recording> {
  $RecordingAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<int> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<int> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);

  GeneratedColumn<int> get datapointCount => $composableBuilder(
    column: $table.datapointCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get duration =>
      $composableBuilder(column: $table.duration, builder: (column) => column);

  Expression<T> datapointRefs<T extends Object>(
    Expression<T> Function($DatapointAnnotationComposer a) f,
  ) {
    final $DatapointAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.uuid,
      referencedTable: $db.datapoint,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $DatapointAnnotationComposer(
            $db: $db,
            $table: $db.datapoint,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $RecordingTableManager
    extends
        RootTableManager<
          _$RecordingsDatabase,
          Recording,
          RecordingData,
          $RecordingFilterComposer,
          $RecordingOrderingComposer,
          $RecordingAnnotationComposer,
          $RecordingCreateCompanionBuilder,
          $RecordingUpdateCompanionBuilder,
          (RecordingData, $RecordingReferences),
          RecordingData,
          PrefetchHooks Function({bool datapointRefs})
        > {
  $RecordingTableManager(_$RecordingsDatabase db, Recording table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $RecordingFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $RecordingOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $RecordingAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> uuid = const Value.absent(),
                Value<int> startDate = const Value.absent(),
                Value<int?> endDate = const Value.absent(),
                Value<int> datapointCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordingCompanion(
                uuid: uuid,
                startDate: startDate,
                endDate: endDate,
                datapointCount: datapointCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String uuid,
                required int startDate,
                Value<int?> endDate = const Value.absent(),
                Value<int> datapointCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordingCompanion.insert(
                uuid: uuid,
                startDate: startDate,
                endDate: endDate,
                datapointCount: datapointCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<Recording, RecordingData>(table),
                  $RecordingReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({datapointRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (datapointRefs) db.datapoint],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (datapointRefs)
                    await $_getPrefetchedDataByColumns<
                      RecordingData,
                      Recording,
                      DatapointData,
                      Datapoint
                    >(
                      currentTable: table,
                      referencedTable: $RecordingReferences._datapointRefsTable(
                        db,
                      ),
                      managerFromTypedResult: (p0) =>
                          $RecordingReferences(db, table, p0).datapointRefs,
                      currentColumn: 'uuid',
                      referencedColumn: 'recording_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $RecordingProcessedTableManager =
    ProcessedTableManager<
      _$RecordingsDatabase,
      Recording,
      RecordingData,
      $RecordingFilterComposer,
      $RecordingOrderingComposer,
      $RecordingAnnotationComposer,
      $RecordingCreateCompanionBuilder,
      $RecordingUpdateCompanionBuilder,
      (RecordingData, $RecordingReferences),
      RecordingData,
      PrefetchHooks Function({bool datapointRefs})
    >;
typedef $DatapointCreateCompanionBuilder = DatapointCompanion Function({
  Value<int> id,
  required int timestamp,
  required int temperature,
  required String recordingId,
});
typedef $DatapointUpdateCompanionBuilder = DatapointCompanion Function({
  Value<int> id,
  Value<int> timestamp,
  Value<int> temperature,
  Value<String> recordingId,
});

final class $DatapointReferences
    extends BaseReferences<_$RecordingsDatabase, Datapoint, DatapointData> {
  $DatapointReferences(super.$_db, super.$_table, super.$_typedResult);

  static Recording _recordingIdTable(_$RecordingsDatabase db) =>
      db.recording.createAlias('datapoint__recording_id__recording__uuid');

  $RecordingProcessedTableManager get recordingId {
    final $_column = $_itemColumn<String>('recording_id')!;

    final manager = $RecordingTableManager(
      $_db,
      $_db.recording,
    ).filter((f) => f.uuid.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $DatapointFilterComposer
    extends Composer<_$RecordingsDatabase, Datapoint> {
  $DatapointFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get temperature => $composableBuilder(
    column: $table.temperature,
    builder: (column) => ColumnFilters(column),
  );

  $RecordingFilterComposer get recordingId {
    final $RecordingFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recording,
      getReferencedColumn: (t) => t.uuid,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $RecordingFilterComposer(
            $db: $db,
            $table: $db.recording,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $DatapointOrderingComposer
    extends Composer<_$RecordingsDatabase, Datapoint> {
  $DatapointOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get temperature => $composableBuilder(
    column: $table.temperature,
    builder: (column) => ColumnOrderings(column),
  );

  $RecordingOrderingComposer get recordingId {
    final $RecordingOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recording,
      getReferencedColumn: (t) => t.uuid,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $RecordingOrderingComposer(
            $db: $db,
            $table: $db.recording,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $DatapointAnnotationComposer
    extends Composer<_$RecordingsDatabase, Datapoint> {
  $DatapointAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<int> get temperature => $composableBuilder(
    column: $table.temperature,
    builder: (column) => column,
  );

  $RecordingAnnotationComposer get recordingId {
    final $RecordingAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recording,
      getReferencedColumn: (t) => t.uuid,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $RecordingAnnotationComposer(
            $db: $db,
            $table: $db.recording,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $DatapointTableManager
    extends
        RootTableManager<
          _$RecordingsDatabase,
          Datapoint,
          DatapointData,
          $DatapointFilterComposer,
          $DatapointOrderingComposer,
          $DatapointAnnotationComposer,
          $DatapointCreateCompanionBuilder,
          $DatapointUpdateCompanionBuilder,
          (DatapointData, $DatapointReferences),
          DatapointData,
          PrefetchHooks Function({bool recordingId})
        > {
  $DatapointTableManager(_$RecordingsDatabase db, Datapoint table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $DatapointFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $DatapointOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $DatapointAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<int> temperature = const Value.absent(),
                Value<String> recordingId = const Value.absent(),
              }) => DatapointCompanion(
                id: id,
                timestamp: timestamp,
                temperature: temperature,
                recordingId: recordingId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int timestamp,
                required int temperature,
                required String recordingId,
              }) => DatapointCompanion.insert(
                id: id,
                timestamp: timestamp,
                temperature: temperature,
                recordingId: recordingId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<Datapoint, DatapointData>(table),
                  $DatapointReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (recordingId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.recordingId,
                        referencedTable: $DatapointReferences._recordingIdTable(
                          db,
                        ),
                        referencedColumn: $DatapointReferences
                            ._recordingIdTable(db)
                            .uuid,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $DatapointProcessedTableManager =
    ProcessedTableManager<
      _$RecordingsDatabase,
      Datapoint,
      DatapointData,
      $DatapointFilterComposer,
      $DatapointOrderingComposer,
      $DatapointAnnotationComposer,
      $DatapointCreateCompanionBuilder,
      $DatapointUpdateCompanionBuilder,
      (DatapointData, $DatapointReferences),
      DatapointData,
      PrefetchHooks Function({bool recordingId})
    >;

class $RecordingsDatabaseManager {
  final _$RecordingsDatabase _db;
  $RecordingsDatabaseManager(this._db);
  $RecordingTableManager get recording =>
      $RecordingTableManager(_db, _db.recording);
  $DatapointTableManager get datapoint =>
      $DatapointTableManager(_db, _db.datapoint);
}
