// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $DimInstrumentsTable extends DimInstruments
    with TableInfo<$DimInstrumentsTable, DimInstrument> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DimInstrumentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _investTypeMeta = const VerificationMeta(
    'investType',
  );
  @override
  late final GeneratedColumn<String> investType = GeneratedColumn<String>(
    'invest_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _investWayMeta = const VerificationMeta(
    'investWay',
  );
  @override
  late final GeneratedColumn<String> investWay = GeneratedColumn<String>(
    'invest_way',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _indexCodeMeta = const VerificationMeta(
    'indexCode',
  );
  @override
  late final GeneratedColumn<String> indexCode = GeneratedColumn<String>(
    'index_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _indexNameMeta = const VerificationMeta(
    'indexName',
  );
  @override
  late final GeneratedColumn<String> indexName = GeneratedColumn<String>(
    'index_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _refRatioMeta = const VerificationMeta(
    'refRatio',
  );
  @override
  late final GeneratedColumn<double> refRatio = GeneratedColumn<double>(
    'ref_ratio',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isInvestedMeta = const VerificationMeta(
    'isInvested',
  );
  @override
  late final GeneratedColumn<bool> isInvested = GeneratedColumn<bool>(
    'is_invested',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_invested" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _groupNameMeta = const VerificationMeta(
    'groupName',
  );
  @override
  late final GeneratedColumn<String> groupName = GeneratedColumn<String>(
    'group_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isActiveMeta = const VerificationMeta(
    'isActive',
  );
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
    'is_active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_active" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _indexLinkSourceMeta = const VerificationMeta(
    'indexLinkSource',
  );
  @override
  late final GeneratedColumn<String> indexLinkSource = GeneratedColumn<String>(
    'index_link_source',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _indexLinkLockedMeta = const VerificationMeta(
    'indexLinkLocked',
  );
  @override
  late final GeneratedColumn<bool> indexLinkLocked = GeneratedColumn<bool>(
    'index_link_locked',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("index_link_locked" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    code,
    name,
    investType,
    investWay,
    indexCode,
    indexName,
    refRatio,
    isInvested,
    groupName,
    isActive,
    indexLinkSource,
    indexLinkLocked,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dim_instruments';
  @override
  VerificationContext validateIntegrity(
    Insertable<DimInstrument> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('invest_type')) {
      context.handle(
        _investTypeMeta,
        investType.isAcceptableOrUnknown(data['invest_type']!, _investTypeMeta),
      );
    }
    if (data.containsKey('invest_way')) {
      context.handle(
        _investWayMeta,
        investWay.isAcceptableOrUnknown(data['invest_way']!, _investWayMeta),
      );
    }
    if (data.containsKey('index_code')) {
      context.handle(
        _indexCodeMeta,
        indexCode.isAcceptableOrUnknown(data['index_code']!, _indexCodeMeta),
      );
    }
    if (data.containsKey('index_name')) {
      context.handle(
        _indexNameMeta,
        indexName.isAcceptableOrUnknown(data['index_name']!, _indexNameMeta),
      );
    }
    if (data.containsKey('ref_ratio')) {
      context.handle(
        _refRatioMeta,
        refRatio.isAcceptableOrUnknown(data['ref_ratio']!, _refRatioMeta),
      );
    }
    if (data.containsKey('is_invested')) {
      context.handle(
        _isInvestedMeta,
        isInvested.isAcceptableOrUnknown(data['is_invested']!, _isInvestedMeta),
      );
    }
    if (data.containsKey('group_name')) {
      context.handle(
        _groupNameMeta,
        groupName.isAcceptableOrUnknown(data['group_name']!, _groupNameMeta),
      );
    }
    if (data.containsKey('is_active')) {
      context.handle(
        _isActiveMeta,
        isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta),
      );
    }
    if (data.containsKey('index_link_source')) {
      context.handle(
        _indexLinkSourceMeta,
        indexLinkSource.isAcceptableOrUnknown(
          data['index_link_source']!,
          _indexLinkSourceMeta,
        ),
      );
    }
    if (data.containsKey('index_link_locked')) {
      context.handle(
        _indexLinkLockedMeta,
        indexLinkLocked.isAcceptableOrUnknown(
          data['index_link_locked']!,
          _indexLinkLockedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code};
  @override
  DimInstrument map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DimInstrument(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      ),
      investType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invest_type'],
      ),
      investWay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invest_way'],
      ),
      indexCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}index_code'],
      ),
      indexName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}index_name'],
      ),
      refRatio: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}ref_ratio'],
      ),
      isInvested: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_invested'],
      )!,
      groupName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_name'],
      ),
      isActive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_active'],
      )!,
      indexLinkSource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}index_link_source'],
      ),
      indexLinkLocked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}index_link_locked'],
      )!,
    );
  }

  @override
  $DimInstrumentsTable createAlias(String alias) {
    return $DimInstrumentsTable(attachedDatabase, alias);
  }
}

class DimInstrument extends DataClass implements Insertable<DimInstrument> {
  final String code;
  final String? name;

  /// 股票 / 基金 / 指数 / 贵金属
  final String? investType;

  /// 场内 / 指数
  final String? investWay;
  final String? indexCode;
  final String? indexName;
  final double? refRatio;
  final bool isInvested;
  final String? groupName;
  final bool isActive;

  /// 指数关联来源（v1.1）：manual / f10_benchmark / industry_map / industry_bk / correlation / name_match；旧数据为 null
  final String? indexLinkSource;

  /// 手工锁定（v1.1）：true 时自动关联任务一律跳过
  final bool indexLinkLocked;
  const DimInstrument({
    required this.code,
    this.name,
    this.investType,
    this.investWay,
    this.indexCode,
    this.indexName,
    this.refRatio,
    required this.isInvested,
    this.groupName,
    required this.isActive,
    this.indexLinkSource,
    required this.indexLinkLocked,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    if (!nullToAbsent || investType != null) {
      map['invest_type'] = Variable<String>(investType);
    }
    if (!nullToAbsent || investWay != null) {
      map['invest_way'] = Variable<String>(investWay);
    }
    if (!nullToAbsent || indexCode != null) {
      map['index_code'] = Variable<String>(indexCode);
    }
    if (!nullToAbsent || indexName != null) {
      map['index_name'] = Variable<String>(indexName);
    }
    if (!nullToAbsent || refRatio != null) {
      map['ref_ratio'] = Variable<double>(refRatio);
    }
    map['is_invested'] = Variable<bool>(isInvested);
    if (!nullToAbsent || groupName != null) {
      map['group_name'] = Variable<String>(groupName);
    }
    map['is_active'] = Variable<bool>(isActive);
    if (!nullToAbsent || indexLinkSource != null) {
      map['index_link_source'] = Variable<String>(indexLinkSource);
    }
    map['index_link_locked'] = Variable<bool>(indexLinkLocked);
    return map;
  }

  DimInstrumentsCompanion toCompanion(bool nullToAbsent) {
    return DimInstrumentsCompanion(
      code: Value(code),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      investType: investType == null && nullToAbsent
          ? const Value.absent()
          : Value(investType),
      investWay: investWay == null && nullToAbsent
          ? const Value.absent()
          : Value(investWay),
      indexCode: indexCode == null && nullToAbsent
          ? const Value.absent()
          : Value(indexCode),
      indexName: indexName == null && nullToAbsent
          ? const Value.absent()
          : Value(indexName),
      refRatio: refRatio == null && nullToAbsent
          ? const Value.absent()
          : Value(refRatio),
      isInvested: Value(isInvested),
      groupName: groupName == null && nullToAbsent
          ? const Value.absent()
          : Value(groupName),
      isActive: Value(isActive),
      indexLinkSource: indexLinkSource == null && nullToAbsent
          ? const Value.absent()
          : Value(indexLinkSource),
      indexLinkLocked: Value(indexLinkLocked),
    );
  }

  factory DimInstrument.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DimInstrument(
      code: serializer.fromJson<String>(json['code']),
      name: serializer.fromJson<String?>(json['name']),
      investType: serializer.fromJson<String?>(json['investType']),
      investWay: serializer.fromJson<String?>(json['investWay']),
      indexCode: serializer.fromJson<String?>(json['indexCode']),
      indexName: serializer.fromJson<String?>(json['indexName']),
      refRatio: serializer.fromJson<double?>(json['refRatio']),
      isInvested: serializer.fromJson<bool>(json['isInvested']),
      groupName: serializer.fromJson<String?>(json['groupName']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      indexLinkSource: serializer.fromJson<String?>(json['indexLinkSource']),
      indexLinkLocked: serializer.fromJson<bool>(json['indexLinkLocked']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'name': serializer.toJson<String?>(name),
      'investType': serializer.toJson<String?>(investType),
      'investWay': serializer.toJson<String?>(investWay),
      'indexCode': serializer.toJson<String?>(indexCode),
      'indexName': serializer.toJson<String?>(indexName),
      'refRatio': serializer.toJson<double?>(refRatio),
      'isInvested': serializer.toJson<bool>(isInvested),
      'groupName': serializer.toJson<String?>(groupName),
      'isActive': serializer.toJson<bool>(isActive),
      'indexLinkSource': serializer.toJson<String?>(indexLinkSource),
      'indexLinkLocked': serializer.toJson<bool>(indexLinkLocked),
    };
  }

  DimInstrument copyWith({
    String? code,
    Value<String?> name = const Value.absent(),
    Value<String?> investType = const Value.absent(),
    Value<String?> investWay = const Value.absent(),
    Value<String?> indexCode = const Value.absent(),
    Value<String?> indexName = const Value.absent(),
    Value<double?> refRatio = const Value.absent(),
    bool? isInvested,
    Value<String?> groupName = const Value.absent(),
    bool? isActive,
    Value<String?> indexLinkSource = const Value.absent(),
    bool? indexLinkLocked,
  }) => DimInstrument(
    code: code ?? this.code,
    name: name.present ? name.value : this.name,
    investType: investType.present ? investType.value : this.investType,
    investWay: investWay.present ? investWay.value : this.investWay,
    indexCode: indexCode.present ? indexCode.value : this.indexCode,
    indexName: indexName.present ? indexName.value : this.indexName,
    refRatio: refRatio.present ? refRatio.value : this.refRatio,
    isInvested: isInvested ?? this.isInvested,
    groupName: groupName.present ? groupName.value : this.groupName,
    isActive: isActive ?? this.isActive,
    indexLinkSource: indexLinkSource.present
        ? indexLinkSource.value
        : this.indexLinkSource,
    indexLinkLocked: indexLinkLocked ?? this.indexLinkLocked,
  );
  DimInstrument copyWithCompanion(DimInstrumentsCompanion data) {
    return DimInstrument(
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      investType: data.investType.present
          ? data.investType.value
          : this.investType,
      investWay: data.investWay.present ? data.investWay.value : this.investWay,
      indexCode: data.indexCode.present ? data.indexCode.value : this.indexCode,
      indexName: data.indexName.present ? data.indexName.value : this.indexName,
      refRatio: data.refRatio.present ? data.refRatio.value : this.refRatio,
      isInvested: data.isInvested.present
          ? data.isInvested.value
          : this.isInvested,
      groupName: data.groupName.present ? data.groupName.value : this.groupName,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      indexLinkSource: data.indexLinkSource.present
          ? data.indexLinkSource.value
          : this.indexLinkSource,
      indexLinkLocked: data.indexLinkLocked.present
          ? data.indexLinkLocked.value
          : this.indexLinkLocked,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DimInstrument(')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('investType: $investType, ')
          ..write('investWay: $investWay, ')
          ..write('indexCode: $indexCode, ')
          ..write('indexName: $indexName, ')
          ..write('refRatio: $refRatio, ')
          ..write('isInvested: $isInvested, ')
          ..write('groupName: $groupName, ')
          ..write('isActive: $isActive, ')
          ..write('indexLinkSource: $indexLinkSource, ')
          ..write('indexLinkLocked: $indexLinkLocked')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    code,
    name,
    investType,
    investWay,
    indexCode,
    indexName,
    refRatio,
    isInvested,
    groupName,
    isActive,
    indexLinkSource,
    indexLinkLocked,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DimInstrument &&
          other.code == this.code &&
          other.name == this.name &&
          other.investType == this.investType &&
          other.investWay == this.investWay &&
          other.indexCode == this.indexCode &&
          other.indexName == this.indexName &&
          other.refRatio == this.refRatio &&
          other.isInvested == this.isInvested &&
          other.groupName == this.groupName &&
          other.isActive == this.isActive &&
          other.indexLinkSource == this.indexLinkSource &&
          other.indexLinkLocked == this.indexLinkLocked);
}

class DimInstrumentsCompanion extends UpdateCompanion<DimInstrument> {
  final Value<String> code;
  final Value<String?> name;
  final Value<String?> investType;
  final Value<String?> investWay;
  final Value<String?> indexCode;
  final Value<String?> indexName;
  final Value<double?> refRatio;
  final Value<bool> isInvested;
  final Value<String?> groupName;
  final Value<bool> isActive;
  final Value<String?> indexLinkSource;
  final Value<bool> indexLinkLocked;
  final Value<int> rowid;
  const DimInstrumentsCompanion({
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.investType = const Value.absent(),
    this.investWay = const Value.absent(),
    this.indexCode = const Value.absent(),
    this.indexName = const Value.absent(),
    this.refRatio = const Value.absent(),
    this.isInvested = const Value.absent(),
    this.groupName = const Value.absent(),
    this.isActive = const Value.absent(),
    this.indexLinkSource = const Value.absent(),
    this.indexLinkLocked = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DimInstrumentsCompanion.insert({
    required String code,
    this.name = const Value.absent(),
    this.investType = const Value.absent(),
    this.investWay = const Value.absent(),
    this.indexCode = const Value.absent(),
    this.indexName = const Value.absent(),
    this.refRatio = const Value.absent(),
    this.isInvested = const Value.absent(),
    this.groupName = const Value.absent(),
    this.isActive = const Value.absent(),
    this.indexLinkSource = const Value.absent(),
    this.indexLinkLocked = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : code = Value(code);
  static Insertable<DimInstrument> custom({
    Expression<String>? code,
    Expression<String>? name,
    Expression<String>? investType,
    Expression<String>? investWay,
    Expression<String>? indexCode,
    Expression<String>? indexName,
    Expression<double>? refRatio,
    Expression<bool>? isInvested,
    Expression<String>? groupName,
    Expression<bool>? isActive,
    Expression<String>? indexLinkSource,
    Expression<bool>? indexLinkLocked,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (investType != null) 'invest_type': investType,
      if (investWay != null) 'invest_way': investWay,
      if (indexCode != null) 'index_code': indexCode,
      if (indexName != null) 'index_name': indexName,
      if (refRatio != null) 'ref_ratio': refRatio,
      if (isInvested != null) 'is_invested': isInvested,
      if (groupName != null) 'group_name': groupName,
      if (isActive != null) 'is_active': isActive,
      if (indexLinkSource != null) 'index_link_source': indexLinkSource,
      if (indexLinkLocked != null) 'index_link_locked': indexLinkLocked,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DimInstrumentsCompanion copyWith({
    Value<String>? code,
    Value<String?>? name,
    Value<String?>? investType,
    Value<String?>? investWay,
    Value<String?>? indexCode,
    Value<String?>? indexName,
    Value<double?>? refRatio,
    Value<bool>? isInvested,
    Value<String?>? groupName,
    Value<bool>? isActive,
    Value<String?>? indexLinkSource,
    Value<bool>? indexLinkLocked,
    Value<int>? rowid,
  }) {
    return DimInstrumentsCompanion(
      code: code ?? this.code,
      name: name ?? this.name,
      investType: investType ?? this.investType,
      investWay: investWay ?? this.investWay,
      indexCode: indexCode ?? this.indexCode,
      indexName: indexName ?? this.indexName,
      refRatio: refRatio ?? this.refRatio,
      isInvested: isInvested ?? this.isInvested,
      groupName: groupName ?? this.groupName,
      isActive: isActive ?? this.isActive,
      indexLinkSource: indexLinkSource ?? this.indexLinkSource,
      indexLinkLocked: indexLinkLocked ?? this.indexLinkLocked,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (investType.present) {
      map['invest_type'] = Variable<String>(investType.value);
    }
    if (investWay.present) {
      map['invest_way'] = Variable<String>(investWay.value);
    }
    if (indexCode.present) {
      map['index_code'] = Variable<String>(indexCode.value);
    }
    if (indexName.present) {
      map['index_name'] = Variable<String>(indexName.value);
    }
    if (refRatio.present) {
      map['ref_ratio'] = Variable<double>(refRatio.value);
    }
    if (isInvested.present) {
      map['is_invested'] = Variable<bool>(isInvested.value);
    }
    if (groupName.present) {
      map['group_name'] = Variable<String>(groupName.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (indexLinkSource.present) {
      map['index_link_source'] = Variable<String>(indexLinkSource.value);
    }
    if (indexLinkLocked.present) {
      map['index_link_locked'] = Variable<bool>(indexLinkLocked.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DimInstrumentsCompanion(')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('investType: $investType, ')
          ..write('investWay: $investWay, ')
          ..write('indexCode: $indexCode, ')
          ..write('indexName: $indexName, ')
          ..write('refRatio: $refRatio, ')
          ..write('isInvested: $isInvested, ')
          ..write('groupName: $groupName, ')
          ..write('isActive: $isActive, ')
          ..write('indexLinkSource: $indexLinkSource, ')
          ..write('indexLinkLocked: $indexLinkLocked, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DimAccountsTable extends DimAccounts
    with TableInfo<$DimAccountsTable, DimAccount> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DimAccountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _holderMeta = const VerificationMeta('holder');
  @override
  late final GeneratedColumn<String> holder = GeneratedColumn<String>(
    'holder',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _channelMeta = const VerificationMeta(
    'channel',
  );
  @override
  late final GeneratedColumn<String> channel = GeneratedColumn<String>(
    'channel',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, holder, channel, code];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dim_accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<DimAccount> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('holder')) {
      context.handle(
        _holderMeta,
        holder.isAcceptableOrUnknown(data['holder']!, _holderMeta),
      );
    } else if (isInserting) {
      context.missing(_holderMeta);
    }
    if (data.containsKey('channel')) {
      context.handle(
        _channelMeta,
        channel.isAcceptableOrUnknown(data['channel']!, _channelMeta),
      );
    } else if (isInserting) {
      context.missing(_channelMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {holder, channel, code},
  ];
  @override
  DimAccount map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DimAccount(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      holder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}holder'],
      )!,
      channel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}channel'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
    );
  }

  @override
  $DimAccountsTable createAlias(String alias) {
    return $DimAccountsTable(attachedDatabase, alias);
  }
}

class DimAccount extends DataClass implements Insertable<DimAccount> {
  final int id;
  final String holder;
  final String channel;
  final String code;
  const DimAccount({
    required this.id,
    required this.holder,
    required this.channel,
    required this.code,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['holder'] = Variable<String>(holder);
    map['channel'] = Variable<String>(channel);
    map['code'] = Variable<String>(code);
    return map;
  }

  DimAccountsCompanion toCompanion(bool nullToAbsent) {
    return DimAccountsCompanion(
      id: Value(id),
      holder: Value(holder),
      channel: Value(channel),
      code: Value(code),
    );
  }

  factory DimAccount.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DimAccount(
      id: serializer.fromJson<int>(json['id']),
      holder: serializer.fromJson<String>(json['holder']),
      channel: serializer.fromJson<String>(json['channel']),
      code: serializer.fromJson<String>(json['code']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'holder': serializer.toJson<String>(holder),
      'channel': serializer.toJson<String>(channel),
      'code': serializer.toJson<String>(code),
    };
  }

  DimAccount copyWith({
    int? id,
    String? holder,
    String? channel,
    String? code,
  }) => DimAccount(
    id: id ?? this.id,
    holder: holder ?? this.holder,
    channel: channel ?? this.channel,
    code: code ?? this.code,
  );
  DimAccount copyWithCompanion(DimAccountsCompanion data) {
    return DimAccount(
      id: data.id.present ? data.id.value : this.id,
      holder: data.holder.present ? data.holder.value : this.holder,
      channel: data.channel.present ? data.channel.value : this.channel,
      code: data.code.present ? data.code.value : this.code,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DimAccount(')
          ..write('id: $id, ')
          ..write('holder: $holder, ')
          ..write('channel: $channel, ')
          ..write('code: $code')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, holder, channel, code);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DimAccount &&
          other.id == this.id &&
          other.holder == this.holder &&
          other.channel == this.channel &&
          other.code == this.code);
}

class DimAccountsCompanion extends UpdateCompanion<DimAccount> {
  final Value<int> id;
  final Value<String> holder;
  final Value<String> channel;
  final Value<String> code;
  const DimAccountsCompanion({
    this.id = const Value.absent(),
    this.holder = const Value.absent(),
    this.channel = const Value.absent(),
    this.code = const Value.absent(),
  });
  DimAccountsCompanion.insert({
    this.id = const Value.absent(),
    required String holder,
    required String channel,
    required String code,
  }) : holder = Value(holder),
       channel = Value(channel),
       code = Value(code);
  static Insertable<DimAccount> custom({
    Expression<int>? id,
    Expression<String>? holder,
    Expression<String>? channel,
    Expression<String>? code,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (holder != null) 'holder': holder,
      if (channel != null) 'channel': channel,
      if (code != null) 'code': code,
    });
  }

  DimAccountsCompanion copyWith({
    Value<int>? id,
    Value<String>? holder,
    Value<String>? channel,
    Value<String>? code,
  }) {
    return DimAccountsCompanion(
      id: id ?? this.id,
      holder: holder ?? this.holder,
      channel: channel ?? this.channel,
      code: code ?? this.code,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (holder.present) {
      map['holder'] = Variable<String>(holder.value);
    }
    if (channel.present) {
      map['channel'] = Variable<String>(channel.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DimAccountsCompanion(')
          ..write('id: $id, ')
          ..write('holder: $holder, ')
          ..write('channel: $channel, ')
          ..write('code: $code')
          ..write(')'))
        .toString();
  }
}

class $DimGroupCoefsTable extends DimGroupCoefs
    with TableInfo<$DimGroupCoefsTable, DimGroupCoef> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DimGroupCoefsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _groupNameMeta = const VerificationMeta(
    'groupName',
  );
  @override
  late final GeneratedColumn<String> groupName = GeneratedColumn<String>(
    'group_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coefMeta = const VerificationMeta('coef');
  @override
  late final GeneratedColumn<double> coef = GeneratedColumn<double>(
    'coef',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [groupName, coef];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dim_group_coefs';
  @override
  VerificationContext validateIntegrity(
    Insertable<DimGroupCoef> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('group_name')) {
      context.handle(
        _groupNameMeta,
        groupName.isAcceptableOrUnknown(data['group_name']!, _groupNameMeta),
      );
    } else if (isInserting) {
      context.missing(_groupNameMeta);
    }
    if (data.containsKey('coef')) {
      context.handle(
        _coefMeta,
        coef.isAcceptableOrUnknown(data['coef']!, _coefMeta),
      );
    } else if (isInserting) {
      context.missing(_coefMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {groupName};
  @override
  DimGroupCoef map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DimGroupCoef(
      groupName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_name'],
      )!,
      coef: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}coef'],
      )!,
    );
  }

  @override
  $DimGroupCoefsTable createAlias(String alias) {
    return $DimGroupCoefsTable(attachedDatabase, alias);
  }
}

class DimGroupCoef extends DataClass implements Insertable<DimGroupCoef> {
  final String groupName;
  final double coef;
  const DimGroupCoef({required this.groupName, required this.coef});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['group_name'] = Variable<String>(groupName);
    map['coef'] = Variable<double>(coef);
    return map;
  }

  DimGroupCoefsCompanion toCompanion(bool nullToAbsent) {
    return DimGroupCoefsCompanion(
      groupName: Value(groupName),
      coef: Value(coef),
    );
  }

  factory DimGroupCoef.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DimGroupCoef(
      groupName: serializer.fromJson<String>(json['groupName']),
      coef: serializer.fromJson<double>(json['coef']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'groupName': serializer.toJson<String>(groupName),
      'coef': serializer.toJson<double>(coef),
    };
  }

  DimGroupCoef copyWith({String? groupName, double? coef}) => DimGroupCoef(
    groupName: groupName ?? this.groupName,
    coef: coef ?? this.coef,
  );
  DimGroupCoef copyWithCompanion(DimGroupCoefsCompanion data) {
    return DimGroupCoef(
      groupName: data.groupName.present ? data.groupName.value : this.groupName,
      coef: data.coef.present ? data.coef.value : this.coef,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DimGroupCoef(')
          ..write('groupName: $groupName, ')
          ..write('coef: $coef')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(groupName, coef);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DimGroupCoef &&
          other.groupName == this.groupName &&
          other.coef == this.coef);
}

class DimGroupCoefsCompanion extends UpdateCompanion<DimGroupCoef> {
  final Value<String> groupName;
  final Value<double> coef;
  final Value<int> rowid;
  const DimGroupCoefsCompanion({
    this.groupName = const Value.absent(),
    this.coef = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DimGroupCoefsCompanion.insert({
    required String groupName,
    required double coef,
    this.rowid = const Value.absent(),
  }) : groupName = Value(groupName),
       coef = Value(coef);
  static Insertable<DimGroupCoef> custom({
    Expression<String>? groupName,
    Expression<double>? coef,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (groupName != null) 'group_name': groupName,
      if (coef != null) 'coef': coef,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DimGroupCoefsCompanion copyWith({
    Value<String>? groupName,
    Value<double>? coef,
    Value<int>? rowid,
  }) {
    return DimGroupCoefsCompanion(
      groupName: groupName ?? this.groupName,
      coef: coef ?? this.coef,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (groupName.present) {
      map['group_name'] = Variable<String>(groupName.value);
    }
    if (coef.present) {
      map['coef'] = Variable<double>(coef.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DimGroupCoefsCompanion(')
          ..write('groupName: $groupName, ')
          ..write('coef: $coef, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DimCalendarTable extends DimCalendar
    with TableInfo<$DimCalendarTable, DimCalendarData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DimCalendarTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isTradingDayMeta = const VerificationMeta(
    'isTradingDay',
  );
  @override
  late final GeneratedColumn<bool> isTradingDay = GeneratedColumn<bool>(
    'is_trading_day',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_trading_day" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _isMonthEndMeta = const VerificationMeta(
    'isMonthEnd',
  );
  @override
  late final GeneratedColumn<bool> isMonthEnd = GeneratedColumn<bool>(
    'is_month_end',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_month_end" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isWeekEndMeta = const VerificationMeta(
    'isWeekEnd',
  );
  @override
  late final GeneratedColumn<bool> isWeekEnd = GeneratedColumn<bool>(
    'is_week_end',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_week_end" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    date,
    isTradingDay,
    isMonthEnd,
    isWeekEnd,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dim_calendar';
  @override
  VerificationContext validateIntegrity(
    Insertable<DimCalendarData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('is_trading_day')) {
      context.handle(
        _isTradingDayMeta,
        isTradingDay.isAcceptableOrUnknown(
          data['is_trading_day']!,
          _isTradingDayMeta,
        ),
      );
    }
    if (data.containsKey('is_month_end')) {
      context.handle(
        _isMonthEndMeta,
        isMonthEnd.isAcceptableOrUnknown(
          data['is_month_end']!,
          _isMonthEndMeta,
        ),
      );
    }
    if (data.containsKey('is_week_end')) {
      context.handle(
        _isWeekEndMeta,
        isWeekEnd.isAcceptableOrUnknown(data['is_week_end']!, _isWeekEndMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {date};
  @override
  DimCalendarData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DimCalendarData(
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      isTradingDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_trading_day'],
      )!,
      isMonthEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_month_end'],
      )!,
      isWeekEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_week_end'],
      )!,
    );
  }

  @override
  $DimCalendarTable createAlias(String alias) {
    return $DimCalendarTable(attachedDatabase, alias);
  }
}

class DimCalendarData extends DataClass implements Insertable<DimCalendarData> {
  final String date;
  final bool isTradingDay;
  final bool isMonthEnd;
  final bool isWeekEnd;
  const DimCalendarData({
    required this.date,
    required this.isTradingDay,
    required this.isMonthEnd,
    required this.isWeekEnd,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['date'] = Variable<String>(date);
    map['is_trading_day'] = Variable<bool>(isTradingDay);
    map['is_month_end'] = Variable<bool>(isMonthEnd);
    map['is_week_end'] = Variable<bool>(isWeekEnd);
    return map;
  }

  DimCalendarCompanion toCompanion(bool nullToAbsent) {
    return DimCalendarCompanion(
      date: Value(date),
      isTradingDay: Value(isTradingDay),
      isMonthEnd: Value(isMonthEnd),
      isWeekEnd: Value(isWeekEnd),
    );
  }

  factory DimCalendarData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DimCalendarData(
      date: serializer.fromJson<String>(json['date']),
      isTradingDay: serializer.fromJson<bool>(json['isTradingDay']),
      isMonthEnd: serializer.fromJson<bool>(json['isMonthEnd']),
      isWeekEnd: serializer.fromJson<bool>(json['isWeekEnd']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'date': serializer.toJson<String>(date),
      'isTradingDay': serializer.toJson<bool>(isTradingDay),
      'isMonthEnd': serializer.toJson<bool>(isMonthEnd),
      'isWeekEnd': serializer.toJson<bool>(isWeekEnd),
    };
  }

  DimCalendarData copyWith({
    String? date,
    bool? isTradingDay,
    bool? isMonthEnd,
    bool? isWeekEnd,
  }) => DimCalendarData(
    date: date ?? this.date,
    isTradingDay: isTradingDay ?? this.isTradingDay,
    isMonthEnd: isMonthEnd ?? this.isMonthEnd,
    isWeekEnd: isWeekEnd ?? this.isWeekEnd,
  );
  DimCalendarData copyWithCompanion(DimCalendarCompanion data) {
    return DimCalendarData(
      date: data.date.present ? data.date.value : this.date,
      isTradingDay: data.isTradingDay.present
          ? data.isTradingDay.value
          : this.isTradingDay,
      isMonthEnd: data.isMonthEnd.present
          ? data.isMonthEnd.value
          : this.isMonthEnd,
      isWeekEnd: data.isWeekEnd.present ? data.isWeekEnd.value : this.isWeekEnd,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DimCalendarData(')
          ..write('date: $date, ')
          ..write('isTradingDay: $isTradingDay, ')
          ..write('isMonthEnd: $isMonthEnd, ')
          ..write('isWeekEnd: $isWeekEnd')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(date, isTradingDay, isMonthEnd, isWeekEnd);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DimCalendarData &&
          other.date == this.date &&
          other.isTradingDay == this.isTradingDay &&
          other.isMonthEnd == this.isMonthEnd &&
          other.isWeekEnd == this.isWeekEnd);
}

class DimCalendarCompanion extends UpdateCompanion<DimCalendarData> {
  final Value<String> date;
  final Value<bool> isTradingDay;
  final Value<bool> isMonthEnd;
  final Value<bool> isWeekEnd;
  final Value<int> rowid;
  const DimCalendarCompanion({
    this.date = const Value.absent(),
    this.isTradingDay = const Value.absent(),
    this.isMonthEnd = const Value.absent(),
    this.isWeekEnd = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DimCalendarCompanion.insert({
    required String date,
    this.isTradingDay = const Value.absent(),
    this.isMonthEnd = const Value.absent(),
    this.isWeekEnd = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : date = Value(date);
  static Insertable<DimCalendarData> custom({
    Expression<String>? date,
    Expression<bool>? isTradingDay,
    Expression<bool>? isMonthEnd,
    Expression<bool>? isWeekEnd,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (date != null) 'date': date,
      if (isTradingDay != null) 'is_trading_day': isTradingDay,
      if (isMonthEnd != null) 'is_month_end': isMonthEnd,
      if (isWeekEnd != null) 'is_week_end': isWeekEnd,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DimCalendarCompanion copyWith({
    Value<String>? date,
    Value<bool>? isTradingDay,
    Value<bool>? isMonthEnd,
    Value<bool>? isWeekEnd,
    Value<int>? rowid,
  }) {
    return DimCalendarCompanion(
      date: date ?? this.date,
      isTradingDay: isTradingDay ?? this.isTradingDay,
      isMonthEnd: isMonthEnd ?? this.isMonthEnd,
      isWeekEnd: isWeekEnd ?? this.isWeekEnd,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (isTradingDay.present) {
      map['is_trading_day'] = Variable<bool>(isTradingDay.value);
    }
    if (isMonthEnd.present) {
      map['is_month_end'] = Variable<bool>(isMonthEnd.value);
    }
    if (isWeekEnd.present) {
      map['is_week_end'] = Variable<bool>(isWeekEnd.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DimCalendarCompanion(')
          ..write('date: $date, ')
          ..write('isTradingDay: $isTradingDay, ')
          ..write('isMonthEnd: $isMonthEnd, ')
          ..write('isWeekEnd: $isWeekEnd, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DimIndicesTable extends DimIndices
    with TableInfo<$DimIndicesTable, DimIndice> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DimIndicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _valuationNameMeta = const VerificationMeta(
    'valuationName',
  );
  @override
  late final GeneratedColumn<String> valuationName = GeneratedColumn<String>(
    'valuation_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _investTypeMeta = const VerificationMeta(
    'investType',
  );
  @override
  late final GeneratedColumn<String> investType = GeneratedColumn<String>(
    'invest_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [code, name, valuationName, investType];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dim_indices';
  @override
  VerificationContext validateIntegrity(
    Insertable<DimIndice> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('valuation_name')) {
      context.handle(
        _valuationNameMeta,
        valuationName.isAcceptableOrUnknown(
          data['valuation_name']!,
          _valuationNameMeta,
        ),
      );
    }
    if (data.containsKey('invest_type')) {
      context.handle(
        _investTypeMeta,
        investType.isAcceptableOrUnknown(data['invest_type']!, _investTypeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code};
  @override
  DimIndice map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DimIndice(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      ),
      valuationName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}valuation_name'],
      ),
      investType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invest_type'],
      ),
    );
  }

  @override
  $DimIndicesTable createAlias(String alias) {
    return $DimIndicesTable(attachedDatabase, alias);
  }
}

class DimIndice extends DataClass implements Insertable<DimIndice> {
  final String code;
  final String? name;

  /// 股指估值中的“股指名称”，用于把估值表关联到指数
  final String? valuationName;
  final String? investType;
  const DimIndice({
    required this.code,
    this.name,
    this.valuationName,
    this.investType,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    if (!nullToAbsent || valuationName != null) {
      map['valuation_name'] = Variable<String>(valuationName);
    }
    if (!nullToAbsent || investType != null) {
      map['invest_type'] = Variable<String>(investType);
    }
    return map;
  }

  DimIndicesCompanion toCompanion(bool nullToAbsent) {
    return DimIndicesCompanion(
      code: Value(code),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      valuationName: valuationName == null && nullToAbsent
          ? const Value.absent()
          : Value(valuationName),
      investType: investType == null && nullToAbsent
          ? const Value.absent()
          : Value(investType),
    );
  }

  factory DimIndice.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DimIndice(
      code: serializer.fromJson<String>(json['code']),
      name: serializer.fromJson<String?>(json['name']),
      valuationName: serializer.fromJson<String?>(json['valuationName']),
      investType: serializer.fromJson<String?>(json['investType']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'name': serializer.toJson<String?>(name),
      'valuationName': serializer.toJson<String?>(valuationName),
      'investType': serializer.toJson<String?>(investType),
    };
  }

  DimIndice copyWith({
    String? code,
    Value<String?> name = const Value.absent(),
    Value<String?> valuationName = const Value.absent(),
    Value<String?> investType = const Value.absent(),
  }) => DimIndice(
    code: code ?? this.code,
    name: name.present ? name.value : this.name,
    valuationName: valuationName.present
        ? valuationName.value
        : this.valuationName,
    investType: investType.present ? investType.value : this.investType,
  );
  DimIndice copyWithCompanion(DimIndicesCompanion data) {
    return DimIndice(
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      valuationName: data.valuationName.present
          ? data.valuationName.value
          : this.valuationName,
      investType: data.investType.present
          ? data.investType.value
          : this.investType,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DimIndice(')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('valuationName: $valuationName, ')
          ..write('investType: $investType')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(code, name, valuationName, investType);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DimIndice &&
          other.code == this.code &&
          other.name == this.name &&
          other.valuationName == this.valuationName &&
          other.investType == this.investType);
}

class DimIndicesCompanion extends UpdateCompanion<DimIndice> {
  final Value<String> code;
  final Value<String?> name;
  final Value<String?> valuationName;
  final Value<String?> investType;
  final Value<int> rowid;
  const DimIndicesCompanion({
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.valuationName = const Value.absent(),
    this.investType = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DimIndicesCompanion.insert({
    required String code,
    this.name = const Value.absent(),
    this.valuationName = const Value.absent(),
    this.investType = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : code = Value(code);
  static Insertable<DimIndice> custom({
    Expression<String>? code,
    Expression<String>? name,
    Expression<String>? valuationName,
    Expression<String>? investType,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (valuationName != null) 'valuation_name': valuationName,
      if (investType != null) 'invest_type': investType,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DimIndicesCompanion copyWith({
    Value<String>? code,
    Value<String?>? name,
    Value<String?>? valuationName,
    Value<String?>? investType,
    Value<int>? rowid,
  }) {
    return DimIndicesCompanion(
      code: code ?? this.code,
      name: name ?? this.name,
      valuationName: valuationName ?? this.valuationName,
      investType: investType ?? this.investType,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (valuationName.present) {
      map['valuation_name'] = Variable<String>(valuationName.value);
    }
    if (investType.present) {
      map['invest_type'] = Variable<String>(investType.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DimIndicesCompanion(')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('valuationName: $valuationName, ')
          ..write('investType: $investType, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FactQuoteRawTable extends FactQuoteRaw
    with TableInfo<$FactQuoteRawTable, FactQuoteRawData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactQuoteRawTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _openMeta = const VerificationMeta('open');
  @override
  late final GeneratedColumn<double> open = GeneratedColumn<double>(
    'open',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _highMeta = const VerificationMeta('high');
  @override
  late final GeneratedColumn<double> high = GeneratedColumn<double>(
    'high',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lowMeta = const VerificationMeta('low');
  @override
  late final GeneratedColumn<double> low = GeneratedColumn<double>(
    'low',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _closeMeta = const VerificationMeta('close');
  @override
  late final GeneratedColumn<double> close = GeneratedColumn<double>(
    'close',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _preCloseMeta = const VerificationMeta(
    'preClose',
  );
  @override
  late final GeneratedColumn<double> preClose = GeneratedColumn<double>(
    'pre_close',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _changePctMeta = const VerificationMeta(
    'changePct',
  );
  @override
  late final GeneratedColumn<double> changePct = GeneratedColumn<double>(
    'change_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _volumeMeta = const VerificationMeta('volume');
  @override
  late final GeneratedColumn<double> volume = GeneratedColumn<double>(
    'volume',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
    'amount',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _turnoverMeta = const VerificationMeta(
    'turnover',
  );
  @override
  late final GeneratedColumn<double> turnover = GeneratedColumn<double>(
    'turnover',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _amplitudeMeta = const VerificationMeta(
    'amplitude',
  );
  @override
  late final GeneratedColumn<double> amplitude = GeneratedColumn<double>(
    'amplitude',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _volumeRatioMeta = const VerificationMeta(
    'volumeRatio',
  );
  @override
  late final GeneratedColumn<double> volumeRatio = GeneratedColumn<double>(
    'volume_ratio',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('eastmoney'),
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<String> fetchedAt = GeneratedColumn<String>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    code,
    date,
    open,
    high,
    low,
    close,
    preClose,
    changePct,
    volume,
    amount,
    turnover,
    amplitude,
    volumeRatio,
    source,
    fetchedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_quote_raw';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactQuoteRawData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('open')) {
      context.handle(
        _openMeta,
        open.isAcceptableOrUnknown(data['open']!, _openMeta),
      );
    }
    if (data.containsKey('high')) {
      context.handle(
        _highMeta,
        high.isAcceptableOrUnknown(data['high']!, _highMeta),
      );
    }
    if (data.containsKey('low')) {
      context.handle(
        _lowMeta,
        low.isAcceptableOrUnknown(data['low']!, _lowMeta),
      );
    }
    if (data.containsKey('close')) {
      context.handle(
        _closeMeta,
        close.isAcceptableOrUnknown(data['close']!, _closeMeta),
      );
    } else if (isInserting) {
      context.missing(_closeMeta);
    }
    if (data.containsKey('pre_close')) {
      context.handle(
        _preCloseMeta,
        preClose.isAcceptableOrUnknown(data['pre_close']!, _preCloseMeta),
      );
    }
    if (data.containsKey('change_pct')) {
      context.handle(
        _changePctMeta,
        changePct.isAcceptableOrUnknown(data['change_pct']!, _changePctMeta),
      );
    }
    if (data.containsKey('volume')) {
      context.handle(
        _volumeMeta,
        volume.isAcceptableOrUnknown(data['volume']!, _volumeMeta),
      );
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    }
    if (data.containsKey('turnover')) {
      context.handle(
        _turnoverMeta,
        turnover.isAcceptableOrUnknown(data['turnover']!, _turnoverMeta),
      );
    }
    if (data.containsKey('amplitude')) {
      context.handle(
        _amplitudeMeta,
        amplitude.isAcceptableOrUnknown(data['amplitude']!, _amplitudeMeta),
      );
    }
    if (data.containsKey('volume_ratio')) {
      context.handle(
        _volumeRatioMeta,
        volumeRatio.isAcceptableOrUnknown(
          data['volume_ratio']!,
          _volumeRatioMeta,
        ),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code, date};
  @override
  FactQuoteRawData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactQuoteRawData(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      open: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}open'],
      ),
      high: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}high'],
      ),
      low: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}low'],
      ),
      close: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}close'],
      )!,
      preClose: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}pre_close'],
      ),
      changePct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}change_pct'],
      ),
      volume: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}volume'],
      ),
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amount'],
      ),
      turnover: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}turnover'],
      ),
      amplitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amplitude'],
      ),
      volumeRatio: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}volume_ratio'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $FactQuoteRawTable createAlias(String alias) {
    return $FactQuoteRawTable(attachedDatabase, alias);
  }
}

class FactQuoteRawData extends DataClass
    implements Insertable<FactQuoteRawData> {
  final String code;
  final String date;
  final double? open;
  final double? high;
  final double? low;
  final double close;
  final double? preClose;
  final double? changePct;
  final double? volume;
  final double? amount;
  final double? turnover;
  final double? amplitude;
  final double? volumeRatio;
  final String source;
  final String fetchedAt;
  const FactQuoteRawData({
    required this.code,
    required this.date,
    this.open,
    this.high,
    this.low,
    required this.close,
    this.preClose,
    this.changePct,
    this.volume,
    this.amount,
    this.turnover,
    this.amplitude,
    this.volumeRatio,
    required this.source,
    required this.fetchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || open != null) {
      map['open'] = Variable<double>(open);
    }
    if (!nullToAbsent || high != null) {
      map['high'] = Variable<double>(high);
    }
    if (!nullToAbsent || low != null) {
      map['low'] = Variable<double>(low);
    }
    map['close'] = Variable<double>(close);
    if (!nullToAbsent || preClose != null) {
      map['pre_close'] = Variable<double>(preClose);
    }
    if (!nullToAbsent || changePct != null) {
      map['change_pct'] = Variable<double>(changePct);
    }
    if (!nullToAbsent || volume != null) {
      map['volume'] = Variable<double>(volume);
    }
    if (!nullToAbsent || amount != null) {
      map['amount'] = Variable<double>(amount);
    }
    if (!nullToAbsent || turnover != null) {
      map['turnover'] = Variable<double>(turnover);
    }
    if (!nullToAbsent || amplitude != null) {
      map['amplitude'] = Variable<double>(amplitude);
    }
    if (!nullToAbsent || volumeRatio != null) {
      map['volume_ratio'] = Variable<double>(volumeRatio);
    }
    map['source'] = Variable<String>(source);
    map['fetched_at'] = Variable<String>(fetchedAt);
    return map;
  }

  FactQuoteRawCompanion toCompanion(bool nullToAbsent) {
    return FactQuoteRawCompanion(
      code: Value(code),
      date: Value(date),
      open: open == null && nullToAbsent ? const Value.absent() : Value(open),
      high: high == null && nullToAbsent ? const Value.absent() : Value(high),
      low: low == null && nullToAbsent ? const Value.absent() : Value(low),
      close: Value(close),
      preClose: preClose == null && nullToAbsent
          ? const Value.absent()
          : Value(preClose),
      changePct: changePct == null && nullToAbsent
          ? const Value.absent()
          : Value(changePct),
      volume: volume == null && nullToAbsent
          ? const Value.absent()
          : Value(volume),
      amount: amount == null && nullToAbsent
          ? const Value.absent()
          : Value(amount),
      turnover: turnover == null && nullToAbsent
          ? const Value.absent()
          : Value(turnover),
      amplitude: amplitude == null && nullToAbsent
          ? const Value.absent()
          : Value(amplitude),
      volumeRatio: volumeRatio == null && nullToAbsent
          ? const Value.absent()
          : Value(volumeRatio),
      source: Value(source),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory FactQuoteRawData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactQuoteRawData(
      code: serializer.fromJson<String>(json['code']),
      date: serializer.fromJson<String>(json['date']),
      open: serializer.fromJson<double?>(json['open']),
      high: serializer.fromJson<double?>(json['high']),
      low: serializer.fromJson<double?>(json['low']),
      close: serializer.fromJson<double>(json['close']),
      preClose: serializer.fromJson<double?>(json['preClose']),
      changePct: serializer.fromJson<double?>(json['changePct']),
      volume: serializer.fromJson<double?>(json['volume']),
      amount: serializer.fromJson<double?>(json['amount']),
      turnover: serializer.fromJson<double?>(json['turnover']),
      amplitude: serializer.fromJson<double?>(json['amplitude']),
      volumeRatio: serializer.fromJson<double?>(json['volumeRatio']),
      source: serializer.fromJson<String>(json['source']),
      fetchedAt: serializer.fromJson<String>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'date': serializer.toJson<String>(date),
      'open': serializer.toJson<double?>(open),
      'high': serializer.toJson<double?>(high),
      'low': serializer.toJson<double?>(low),
      'close': serializer.toJson<double>(close),
      'preClose': serializer.toJson<double?>(preClose),
      'changePct': serializer.toJson<double?>(changePct),
      'volume': serializer.toJson<double?>(volume),
      'amount': serializer.toJson<double?>(amount),
      'turnover': serializer.toJson<double?>(turnover),
      'amplitude': serializer.toJson<double?>(amplitude),
      'volumeRatio': serializer.toJson<double?>(volumeRatio),
      'source': serializer.toJson<String>(source),
      'fetchedAt': serializer.toJson<String>(fetchedAt),
    };
  }

  FactQuoteRawData copyWith({
    String? code,
    String? date,
    Value<double?> open = const Value.absent(),
    Value<double?> high = const Value.absent(),
    Value<double?> low = const Value.absent(),
    double? close,
    Value<double?> preClose = const Value.absent(),
    Value<double?> changePct = const Value.absent(),
    Value<double?> volume = const Value.absent(),
    Value<double?> amount = const Value.absent(),
    Value<double?> turnover = const Value.absent(),
    Value<double?> amplitude = const Value.absent(),
    Value<double?> volumeRatio = const Value.absent(),
    String? source,
    String? fetchedAt,
  }) => FactQuoteRawData(
    code: code ?? this.code,
    date: date ?? this.date,
    open: open.present ? open.value : this.open,
    high: high.present ? high.value : this.high,
    low: low.present ? low.value : this.low,
    close: close ?? this.close,
    preClose: preClose.present ? preClose.value : this.preClose,
    changePct: changePct.present ? changePct.value : this.changePct,
    volume: volume.present ? volume.value : this.volume,
    amount: amount.present ? amount.value : this.amount,
    turnover: turnover.present ? turnover.value : this.turnover,
    amplitude: amplitude.present ? amplitude.value : this.amplitude,
    volumeRatio: volumeRatio.present ? volumeRatio.value : this.volumeRatio,
    source: source ?? this.source,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  FactQuoteRawData copyWithCompanion(FactQuoteRawCompanion data) {
    return FactQuoteRawData(
      code: data.code.present ? data.code.value : this.code,
      date: data.date.present ? data.date.value : this.date,
      open: data.open.present ? data.open.value : this.open,
      high: data.high.present ? data.high.value : this.high,
      low: data.low.present ? data.low.value : this.low,
      close: data.close.present ? data.close.value : this.close,
      preClose: data.preClose.present ? data.preClose.value : this.preClose,
      changePct: data.changePct.present ? data.changePct.value : this.changePct,
      volume: data.volume.present ? data.volume.value : this.volume,
      amount: data.amount.present ? data.amount.value : this.amount,
      turnover: data.turnover.present ? data.turnover.value : this.turnover,
      amplitude: data.amplitude.present ? data.amplitude.value : this.amplitude,
      volumeRatio: data.volumeRatio.present
          ? data.volumeRatio.value
          : this.volumeRatio,
      source: data.source.present ? data.source.value : this.source,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactQuoteRawData(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('open: $open, ')
          ..write('high: $high, ')
          ..write('low: $low, ')
          ..write('close: $close, ')
          ..write('preClose: $preClose, ')
          ..write('changePct: $changePct, ')
          ..write('volume: $volume, ')
          ..write('amount: $amount, ')
          ..write('turnover: $turnover, ')
          ..write('amplitude: $amplitude, ')
          ..write('volumeRatio: $volumeRatio, ')
          ..write('source: $source, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    code,
    date,
    open,
    high,
    low,
    close,
    preClose,
    changePct,
    volume,
    amount,
    turnover,
    amplitude,
    volumeRatio,
    source,
    fetchedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactQuoteRawData &&
          other.code == this.code &&
          other.date == this.date &&
          other.open == this.open &&
          other.high == this.high &&
          other.low == this.low &&
          other.close == this.close &&
          other.preClose == this.preClose &&
          other.changePct == this.changePct &&
          other.volume == this.volume &&
          other.amount == this.amount &&
          other.turnover == this.turnover &&
          other.amplitude == this.amplitude &&
          other.volumeRatio == this.volumeRatio &&
          other.source == this.source &&
          other.fetchedAt == this.fetchedAt);
}

class FactQuoteRawCompanion extends UpdateCompanion<FactQuoteRawData> {
  final Value<String> code;
  final Value<String> date;
  final Value<double?> open;
  final Value<double?> high;
  final Value<double?> low;
  final Value<double> close;
  final Value<double?> preClose;
  final Value<double?> changePct;
  final Value<double?> volume;
  final Value<double?> amount;
  final Value<double?> turnover;
  final Value<double?> amplitude;
  final Value<double?> volumeRatio;
  final Value<String> source;
  final Value<String> fetchedAt;
  final Value<int> rowid;
  const FactQuoteRawCompanion({
    this.code = const Value.absent(),
    this.date = const Value.absent(),
    this.open = const Value.absent(),
    this.high = const Value.absent(),
    this.low = const Value.absent(),
    this.close = const Value.absent(),
    this.preClose = const Value.absent(),
    this.changePct = const Value.absent(),
    this.volume = const Value.absent(),
    this.amount = const Value.absent(),
    this.turnover = const Value.absent(),
    this.amplitude = const Value.absent(),
    this.volumeRatio = const Value.absent(),
    this.source = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FactQuoteRawCompanion.insert({
    required String code,
    required String date,
    this.open = const Value.absent(),
    this.high = const Value.absent(),
    this.low = const Value.absent(),
    required double close,
    this.preClose = const Value.absent(),
    this.changePct = const Value.absent(),
    this.volume = const Value.absent(),
    this.amount = const Value.absent(),
    this.turnover = const Value.absent(),
    this.amplitude = const Value.absent(),
    this.volumeRatio = const Value.absent(),
    this.source = const Value.absent(),
    required String fetchedAt,
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       date = Value(date),
       close = Value(close),
       fetchedAt = Value(fetchedAt);
  static Insertable<FactQuoteRawData> custom({
    Expression<String>? code,
    Expression<String>? date,
    Expression<double>? open,
    Expression<double>? high,
    Expression<double>? low,
    Expression<double>? close,
    Expression<double>? preClose,
    Expression<double>? changePct,
    Expression<double>? volume,
    Expression<double>? amount,
    Expression<double>? turnover,
    Expression<double>? amplitude,
    Expression<double>? volumeRatio,
    Expression<String>? source,
    Expression<String>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (date != null) 'date': date,
      if (open != null) 'open': open,
      if (high != null) 'high': high,
      if (low != null) 'low': low,
      if (close != null) 'close': close,
      if (preClose != null) 'pre_close': preClose,
      if (changePct != null) 'change_pct': changePct,
      if (volume != null) 'volume': volume,
      if (amount != null) 'amount': amount,
      if (turnover != null) 'turnover': turnover,
      if (amplitude != null) 'amplitude': amplitude,
      if (volumeRatio != null) 'volume_ratio': volumeRatio,
      if (source != null) 'source': source,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FactQuoteRawCompanion copyWith({
    Value<String>? code,
    Value<String>? date,
    Value<double?>? open,
    Value<double?>? high,
    Value<double?>? low,
    Value<double>? close,
    Value<double?>? preClose,
    Value<double?>? changePct,
    Value<double?>? volume,
    Value<double?>? amount,
    Value<double?>? turnover,
    Value<double?>? amplitude,
    Value<double?>? volumeRatio,
    Value<String>? source,
    Value<String>? fetchedAt,
    Value<int>? rowid,
  }) {
    return FactQuoteRawCompanion(
      code: code ?? this.code,
      date: date ?? this.date,
      open: open ?? this.open,
      high: high ?? this.high,
      low: low ?? this.low,
      close: close ?? this.close,
      preClose: preClose ?? this.preClose,
      changePct: changePct ?? this.changePct,
      volume: volume ?? this.volume,
      amount: amount ?? this.amount,
      turnover: turnover ?? this.turnover,
      amplitude: amplitude ?? this.amplitude,
      volumeRatio: volumeRatio ?? this.volumeRatio,
      source: source ?? this.source,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (open.present) {
      map['open'] = Variable<double>(open.value);
    }
    if (high.present) {
      map['high'] = Variable<double>(high.value);
    }
    if (low.present) {
      map['low'] = Variable<double>(low.value);
    }
    if (close.present) {
      map['close'] = Variable<double>(close.value);
    }
    if (preClose.present) {
      map['pre_close'] = Variable<double>(preClose.value);
    }
    if (changePct.present) {
      map['change_pct'] = Variable<double>(changePct.value);
    }
    if (volume.present) {
      map['volume'] = Variable<double>(volume.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (turnover.present) {
      map['turnover'] = Variable<double>(turnover.value);
    }
    if (amplitude.present) {
      map['amplitude'] = Variable<double>(amplitude.value);
    }
    if (volumeRatio.present) {
      map['volume_ratio'] = Variable<double>(volumeRatio.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<String>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactQuoteRawCompanion(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('open: $open, ')
          ..write('high: $high, ')
          ..write('low: $low, ')
          ..write('close: $close, ')
          ..write('preClose: $preClose, ')
          ..write('changePct: $changePct, ')
          ..write('volume: $volume, ')
          ..write('amount: $amount, ')
          ..write('turnover: $turnover, ')
          ..write('amplitude: $amplitude, ')
          ..write('volumeRatio: $volumeRatio, ')
          ..write('source: $source, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FactAdjFactorsTable extends FactAdjFactors
    with TableInfo<$FactAdjFactorsTable, FactAdjFactor> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactAdjFactorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exDateMeta = const VerificationMeta('exDate');
  @override
  late final GeneratedColumn<String> exDate = GeneratedColumn<String>(
    'ex_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cashDivMeta = const VerificationMeta(
    'cashDiv',
  );
  @override
  late final GeneratedColumn<double> cashDiv = GeneratedColumn<double>(
    'cash_div',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bonusRatioMeta = const VerificationMeta(
    'bonusRatio',
  );
  @override
  late final GeneratedColumn<double> bonusRatio = GeneratedColumn<double>(
    'bonus_ratio',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _rightsPriceMeta = const VerificationMeta(
    'rightsPrice',
  );
  @override
  late final GeneratedColumn<double> rightsPrice = GeneratedColumn<double>(
    'rights_price',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rightsRatioMeta = const VerificationMeta(
    'rightsRatio',
  );
  @override
  late final GeneratedColumn<double> rightsRatio = GeneratedColumn<double>(
    'rights_ratio',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _factorMeta = const VerificationMeta('factor');
  @override
  late final GeneratedColumn<double> factor = GeneratedColumn<double>(
    'factor',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('api'),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    code,
    exDate,
    cashDiv,
    bonusRatio,
    rightsPrice,
    rightsRatio,
    factor,
    source,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_adj_factors';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactAdjFactor> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('ex_date')) {
      context.handle(
        _exDateMeta,
        exDate.isAcceptableOrUnknown(data['ex_date']!, _exDateMeta),
      );
    } else if (isInserting) {
      context.missing(_exDateMeta);
    }
    if (data.containsKey('cash_div')) {
      context.handle(
        _cashDivMeta,
        cashDiv.isAcceptableOrUnknown(data['cash_div']!, _cashDivMeta),
      );
    }
    if (data.containsKey('bonus_ratio')) {
      context.handle(
        _bonusRatioMeta,
        bonusRatio.isAcceptableOrUnknown(data['bonus_ratio']!, _bonusRatioMeta),
      );
    }
    if (data.containsKey('rights_price')) {
      context.handle(
        _rightsPriceMeta,
        rightsPrice.isAcceptableOrUnknown(
          data['rights_price']!,
          _rightsPriceMeta,
        ),
      );
    }
    if (data.containsKey('rights_ratio')) {
      context.handle(
        _rightsRatioMeta,
        rightsRatio.isAcceptableOrUnknown(
          data['rights_ratio']!,
          _rightsRatioMeta,
        ),
      );
    }
    if (data.containsKey('factor')) {
      context.handle(
        _factorMeta,
        factor.isAcceptableOrUnknown(data['factor']!, _factorMeta),
      );
    } else if (isInserting) {
      context.missing(_factorMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code, exDate};
  @override
  FactAdjFactor map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactAdjFactor(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      exDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ex_date'],
      )!,
      cashDiv: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}cash_div'],
      )!,
      bonusRatio: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}bonus_ratio'],
      )!,
      rightsPrice: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rights_price'],
      ),
      rightsRatio: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rights_ratio'],
      ),
      factor: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}factor'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $FactAdjFactorsTable createAlias(String alias) {
    return $FactAdjFactorsTable(attachedDatabase, alias);
  }
}

class FactAdjFactor extends DataClass implements Insertable<FactAdjFactor> {
  final String code;
  final String exDate;

  /// 每股现金红利（元）
  final double cashDiv;

  /// 送转比例（每股送转股数，如 10 送 3 → 0.3）
  final double bonusRatio;

  /// 配股价 / 配股比例（预留）
  final double? rightsPrice;
  final double? rightsRatio;

  /// 当日复权增量 f_t = 前收盘参考价 / 前收盘（≤1）
  final double factor;

  /// 来源：api（行情前复权推算）/ 流水反推 / 手工
  final String source;
  final String? note;
  const FactAdjFactor({
    required this.code,
    required this.exDate,
    required this.cashDiv,
    required this.bonusRatio,
    this.rightsPrice,
    this.rightsRatio,
    required this.factor,
    required this.source,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    map['ex_date'] = Variable<String>(exDate);
    map['cash_div'] = Variable<double>(cashDiv);
    map['bonus_ratio'] = Variable<double>(bonusRatio);
    if (!nullToAbsent || rightsPrice != null) {
      map['rights_price'] = Variable<double>(rightsPrice);
    }
    if (!nullToAbsent || rightsRatio != null) {
      map['rights_ratio'] = Variable<double>(rightsRatio);
    }
    map['factor'] = Variable<double>(factor);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  FactAdjFactorsCompanion toCompanion(bool nullToAbsent) {
    return FactAdjFactorsCompanion(
      code: Value(code),
      exDate: Value(exDate),
      cashDiv: Value(cashDiv),
      bonusRatio: Value(bonusRatio),
      rightsPrice: rightsPrice == null && nullToAbsent
          ? const Value.absent()
          : Value(rightsPrice),
      rightsRatio: rightsRatio == null && nullToAbsent
          ? const Value.absent()
          : Value(rightsRatio),
      factor: Value(factor),
      source: Value(source),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory FactAdjFactor.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactAdjFactor(
      code: serializer.fromJson<String>(json['code']),
      exDate: serializer.fromJson<String>(json['exDate']),
      cashDiv: serializer.fromJson<double>(json['cashDiv']),
      bonusRatio: serializer.fromJson<double>(json['bonusRatio']),
      rightsPrice: serializer.fromJson<double?>(json['rightsPrice']),
      rightsRatio: serializer.fromJson<double?>(json['rightsRatio']),
      factor: serializer.fromJson<double>(json['factor']),
      source: serializer.fromJson<String>(json['source']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'exDate': serializer.toJson<String>(exDate),
      'cashDiv': serializer.toJson<double>(cashDiv),
      'bonusRatio': serializer.toJson<double>(bonusRatio),
      'rightsPrice': serializer.toJson<double?>(rightsPrice),
      'rightsRatio': serializer.toJson<double?>(rightsRatio),
      'factor': serializer.toJson<double>(factor),
      'source': serializer.toJson<String>(source),
      'note': serializer.toJson<String?>(note),
    };
  }

  FactAdjFactor copyWith({
    String? code,
    String? exDate,
    double? cashDiv,
    double? bonusRatio,
    Value<double?> rightsPrice = const Value.absent(),
    Value<double?> rightsRatio = const Value.absent(),
    double? factor,
    String? source,
    Value<String?> note = const Value.absent(),
  }) => FactAdjFactor(
    code: code ?? this.code,
    exDate: exDate ?? this.exDate,
    cashDiv: cashDiv ?? this.cashDiv,
    bonusRatio: bonusRatio ?? this.bonusRatio,
    rightsPrice: rightsPrice.present ? rightsPrice.value : this.rightsPrice,
    rightsRatio: rightsRatio.present ? rightsRatio.value : this.rightsRatio,
    factor: factor ?? this.factor,
    source: source ?? this.source,
    note: note.present ? note.value : this.note,
  );
  FactAdjFactor copyWithCompanion(FactAdjFactorsCompanion data) {
    return FactAdjFactor(
      code: data.code.present ? data.code.value : this.code,
      exDate: data.exDate.present ? data.exDate.value : this.exDate,
      cashDiv: data.cashDiv.present ? data.cashDiv.value : this.cashDiv,
      bonusRatio: data.bonusRatio.present
          ? data.bonusRatio.value
          : this.bonusRatio,
      rightsPrice: data.rightsPrice.present
          ? data.rightsPrice.value
          : this.rightsPrice,
      rightsRatio: data.rightsRatio.present
          ? data.rightsRatio.value
          : this.rightsRatio,
      factor: data.factor.present ? data.factor.value : this.factor,
      source: data.source.present ? data.source.value : this.source,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactAdjFactor(')
          ..write('code: $code, ')
          ..write('exDate: $exDate, ')
          ..write('cashDiv: $cashDiv, ')
          ..write('bonusRatio: $bonusRatio, ')
          ..write('rightsPrice: $rightsPrice, ')
          ..write('rightsRatio: $rightsRatio, ')
          ..write('factor: $factor, ')
          ..write('source: $source, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    code,
    exDate,
    cashDiv,
    bonusRatio,
    rightsPrice,
    rightsRatio,
    factor,
    source,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactAdjFactor &&
          other.code == this.code &&
          other.exDate == this.exDate &&
          other.cashDiv == this.cashDiv &&
          other.bonusRatio == this.bonusRatio &&
          other.rightsPrice == this.rightsPrice &&
          other.rightsRatio == this.rightsRatio &&
          other.factor == this.factor &&
          other.source == this.source &&
          other.note == this.note);
}

class FactAdjFactorsCompanion extends UpdateCompanion<FactAdjFactor> {
  final Value<String> code;
  final Value<String> exDate;
  final Value<double> cashDiv;
  final Value<double> bonusRatio;
  final Value<double?> rightsPrice;
  final Value<double?> rightsRatio;
  final Value<double> factor;
  final Value<String> source;
  final Value<String?> note;
  final Value<int> rowid;
  const FactAdjFactorsCompanion({
    this.code = const Value.absent(),
    this.exDate = const Value.absent(),
    this.cashDiv = const Value.absent(),
    this.bonusRatio = const Value.absent(),
    this.rightsPrice = const Value.absent(),
    this.rightsRatio = const Value.absent(),
    this.factor = const Value.absent(),
    this.source = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FactAdjFactorsCompanion.insert({
    required String code,
    required String exDate,
    this.cashDiv = const Value.absent(),
    this.bonusRatio = const Value.absent(),
    this.rightsPrice = const Value.absent(),
    this.rightsRatio = const Value.absent(),
    required double factor,
    this.source = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       exDate = Value(exDate),
       factor = Value(factor);
  static Insertable<FactAdjFactor> custom({
    Expression<String>? code,
    Expression<String>? exDate,
    Expression<double>? cashDiv,
    Expression<double>? bonusRatio,
    Expression<double>? rightsPrice,
    Expression<double>? rightsRatio,
    Expression<double>? factor,
    Expression<String>? source,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (exDate != null) 'ex_date': exDate,
      if (cashDiv != null) 'cash_div': cashDiv,
      if (bonusRatio != null) 'bonus_ratio': bonusRatio,
      if (rightsPrice != null) 'rights_price': rightsPrice,
      if (rightsRatio != null) 'rights_ratio': rightsRatio,
      if (factor != null) 'factor': factor,
      if (source != null) 'source': source,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FactAdjFactorsCompanion copyWith({
    Value<String>? code,
    Value<String>? exDate,
    Value<double>? cashDiv,
    Value<double>? bonusRatio,
    Value<double?>? rightsPrice,
    Value<double?>? rightsRatio,
    Value<double>? factor,
    Value<String>? source,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return FactAdjFactorsCompanion(
      code: code ?? this.code,
      exDate: exDate ?? this.exDate,
      cashDiv: cashDiv ?? this.cashDiv,
      bonusRatio: bonusRatio ?? this.bonusRatio,
      rightsPrice: rightsPrice ?? this.rightsPrice,
      rightsRatio: rightsRatio ?? this.rightsRatio,
      factor: factor ?? this.factor,
      source: source ?? this.source,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (exDate.present) {
      map['ex_date'] = Variable<String>(exDate.value);
    }
    if (cashDiv.present) {
      map['cash_div'] = Variable<double>(cashDiv.value);
    }
    if (bonusRatio.present) {
      map['bonus_ratio'] = Variable<double>(bonusRatio.value);
    }
    if (rightsPrice.present) {
      map['rights_price'] = Variable<double>(rightsPrice.value);
    }
    if (rightsRatio.present) {
      map['rights_ratio'] = Variable<double>(rightsRatio.value);
    }
    if (factor.present) {
      map['factor'] = Variable<double>(factor.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactAdjFactorsCompanion(')
          ..write('code: $code, ')
          ..write('exDate: $exDate, ')
          ..write('cashDiv: $cashDiv, ')
          ..write('bonusRatio: $bonusRatio, ')
          ..write('rightsPrice: $rightsPrice, ')
          ..write('rightsRatio: $rightsRatio, ')
          ..write('factor: $factor, ')
          ..write('source: $source, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FactCorporateActionsTable extends FactCorporateActions
    with TableInfo<$FactCorporateActionsTable, FactCorporateAction> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactCorporateActionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exDateMeta = const VerificationMeta('exDate');
  @override
  late final GeneratedColumn<String> exDate = GeneratedColumn<String>(
    'ex_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _refTradeIdMeta = const VerificationMeta(
    'refTradeId',
  );
  @override
  late final GeneratedColumn<int> refTradeId = GeneratedColumn<int>(
    'ref_trade_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remarkMeta = const VerificationMeta('remark');
  @override
  late final GeneratedColumn<String> remark = GeneratedColumn<String>(
    'remark',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    code,
    exDate,
    type,
    source,
    refTradeId,
    remark,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_corporate_actions';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactCorporateAction> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('ex_date')) {
      context.handle(
        _exDateMeta,
        exDate.isAcceptableOrUnknown(data['ex_date']!, _exDateMeta),
      );
    } else if (isInserting) {
      context.missing(_exDateMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('ref_trade_id')) {
      context.handle(
        _refTradeIdMeta,
        refTradeId.isAcceptableOrUnknown(
          data['ref_trade_id']!,
          _refTradeIdMeta,
        ),
      );
    }
    if (data.containsKey('remark')) {
      context.handle(
        _remarkMeta,
        remark.isAcceptableOrUnknown(data['remark']!, _remarkMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FactCorporateAction map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactCorporateAction(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      exDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ex_date'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      refTradeId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ref_trade_id'],
      ),
      remark: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remark'],
      ),
    );
  }

  @override
  $FactCorporateActionsTable createAlias(String alias) {
    return $FactCorporateActionsTable(attachedDatabase, alias);
  }
}

class FactCorporateAction extends DataClass
    implements Insertable<FactCorporateAction> {
  final int id;
  final String code;
  final String exDate;

  /// 除息 / 红利税 / 送转 / 拆分 / 折算 / 配股 / 其他
  final String type;

  /// api / trade / manual
  final String source;
  final int? refTradeId;
  final String? remark;
  const FactCorporateAction({
    required this.id,
    required this.code,
    required this.exDate,
    required this.type,
    required this.source,
    this.refTradeId,
    this.remark,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['code'] = Variable<String>(code);
    map['ex_date'] = Variable<String>(exDate);
    map['type'] = Variable<String>(type);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || refTradeId != null) {
      map['ref_trade_id'] = Variable<int>(refTradeId);
    }
    if (!nullToAbsent || remark != null) {
      map['remark'] = Variable<String>(remark);
    }
    return map;
  }

  FactCorporateActionsCompanion toCompanion(bool nullToAbsent) {
    return FactCorporateActionsCompanion(
      id: Value(id),
      code: Value(code),
      exDate: Value(exDate),
      type: Value(type),
      source: Value(source),
      refTradeId: refTradeId == null && nullToAbsent
          ? const Value.absent()
          : Value(refTradeId),
      remark: remark == null && nullToAbsent
          ? const Value.absent()
          : Value(remark),
    );
  }

  factory FactCorporateAction.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactCorporateAction(
      id: serializer.fromJson<int>(json['id']),
      code: serializer.fromJson<String>(json['code']),
      exDate: serializer.fromJson<String>(json['exDate']),
      type: serializer.fromJson<String>(json['type']),
      source: serializer.fromJson<String>(json['source']),
      refTradeId: serializer.fromJson<int?>(json['refTradeId']),
      remark: serializer.fromJson<String?>(json['remark']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'code': serializer.toJson<String>(code),
      'exDate': serializer.toJson<String>(exDate),
      'type': serializer.toJson<String>(type),
      'source': serializer.toJson<String>(source),
      'refTradeId': serializer.toJson<int?>(refTradeId),
      'remark': serializer.toJson<String?>(remark),
    };
  }

  FactCorporateAction copyWith({
    int? id,
    String? code,
    String? exDate,
    String? type,
    String? source,
    Value<int?> refTradeId = const Value.absent(),
    Value<String?> remark = const Value.absent(),
  }) => FactCorporateAction(
    id: id ?? this.id,
    code: code ?? this.code,
    exDate: exDate ?? this.exDate,
    type: type ?? this.type,
    source: source ?? this.source,
    refTradeId: refTradeId.present ? refTradeId.value : this.refTradeId,
    remark: remark.present ? remark.value : this.remark,
  );
  FactCorporateAction copyWithCompanion(FactCorporateActionsCompanion data) {
    return FactCorporateAction(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      exDate: data.exDate.present ? data.exDate.value : this.exDate,
      type: data.type.present ? data.type.value : this.type,
      source: data.source.present ? data.source.value : this.source,
      refTradeId: data.refTradeId.present
          ? data.refTradeId.value
          : this.refTradeId,
      remark: data.remark.present ? data.remark.value : this.remark,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactCorporateAction(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('exDate: $exDate, ')
          ..write('type: $type, ')
          ..write('source: $source, ')
          ..write('refTradeId: $refTradeId, ')
          ..write('remark: $remark')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, code, exDate, type, source, refTradeId, remark);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactCorporateAction &&
          other.id == this.id &&
          other.code == this.code &&
          other.exDate == this.exDate &&
          other.type == this.type &&
          other.source == this.source &&
          other.refTradeId == this.refTradeId &&
          other.remark == this.remark);
}

class FactCorporateActionsCompanion
    extends UpdateCompanion<FactCorporateAction> {
  final Value<int> id;
  final Value<String> code;
  final Value<String> exDate;
  final Value<String> type;
  final Value<String> source;
  final Value<int?> refTradeId;
  final Value<String?> remark;
  const FactCorporateActionsCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.exDate = const Value.absent(),
    this.type = const Value.absent(),
    this.source = const Value.absent(),
    this.refTradeId = const Value.absent(),
    this.remark = const Value.absent(),
  });
  FactCorporateActionsCompanion.insert({
    this.id = const Value.absent(),
    required String code,
    required String exDate,
    required String type,
    required String source,
    this.refTradeId = const Value.absent(),
    this.remark = const Value.absent(),
  }) : code = Value(code),
       exDate = Value(exDate),
       type = Value(type),
       source = Value(source);
  static Insertable<FactCorporateAction> custom({
    Expression<int>? id,
    Expression<String>? code,
    Expression<String>? exDate,
    Expression<String>? type,
    Expression<String>? source,
    Expression<int>? refTradeId,
    Expression<String>? remark,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (code != null) 'code': code,
      if (exDate != null) 'ex_date': exDate,
      if (type != null) 'type': type,
      if (source != null) 'source': source,
      if (refTradeId != null) 'ref_trade_id': refTradeId,
      if (remark != null) 'remark': remark,
    });
  }

  FactCorporateActionsCompanion copyWith({
    Value<int>? id,
    Value<String>? code,
    Value<String>? exDate,
    Value<String>? type,
    Value<String>? source,
    Value<int?>? refTradeId,
    Value<String?>? remark,
  }) {
    return FactCorporateActionsCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      exDate: exDate ?? this.exDate,
      type: type ?? this.type,
      source: source ?? this.source,
      refTradeId: refTradeId ?? this.refTradeId,
      remark: remark ?? this.remark,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (exDate.present) {
      map['ex_date'] = Variable<String>(exDate.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (refTradeId.present) {
      map['ref_trade_id'] = Variable<int>(refTradeId.value);
    }
    if (remark.present) {
      map['remark'] = Variable<String>(remark.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactCorporateActionsCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('exDate: $exDate, ')
          ..write('type: $type, ')
          ..write('source: $source, ')
          ..write('refTradeId: $refTradeId, ')
          ..write('remark: $remark')
          ..write(')'))
        .toString();
  }
}

class $FactTradesTable extends FactTrades
    with TableInfo<$FactTradesTable, FactTrade> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactTradesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _holderMeta = const VerificationMeta('holder');
  @override
  late final GeneratedColumn<String> holder = GeneratedColumn<String>(
    'holder',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _channelMeta = const VerificationMeta(
    'channel',
  );
  @override
  late final GeneratedColumn<String> channel = GeneratedColumn<String>(
    'channel',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _qtyMeta = const VerificationMeta('qty');
  @override
  late final GeneratedColumn<double> qty = GeneratedColumn<double>(
    'qty',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priceMeta = const VerificationMeta('price');
  @override
  late final GeneratedColumn<double> price = GeneratedColumn<double>(
    'price',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _feeMeta = const VerificationMeta('fee');
  @override
  late final GeneratedColumn<double> fee = GeneratedColumn<double>(
    'fee',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stampTaxMeta = const VerificationMeta(
    'stampTax',
  );
  @override
  late final GeneratedColumn<double> stampTax = GeneratedColumn<double>(
    'stamp_tax',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _transferFeeMeta = const VerificationMeta(
    'transferFee',
  );
  @override
  late final GeneratedColumn<double> transferFee = GeneratedColumn<double>(
    'transfer_fee',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tradeClassMeta = const VerificationMeta(
    'tradeClass',
  );
  @override
  late final GeneratedColumn<String> tradeClass = GeneratedColumn<String>(
    'trade_class',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _remarkMeta = const VerificationMeta('remark');
  @override
  late final GeneratedColumn<String> remark = GeneratedColumn<String>(
    'remark',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _importBatchMeta = const VerificationMeta(
    'importBatch',
  );
  @override
  late final GeneratedColumn<String> importBatch = GeneratedColumn<String>(
    'import_batch',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dedupKeyMeta = const VerificationMeta(
    'dedupKey',
  );
  @override
  late final GeneratedColumn<String> dedupKey = GeneratedColumn<String>(
    'dedup_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _sourceRowMeta = const VerificationMeta(
    'sourceRow',
  );
  @override
  late final GeneratedColumn<int> sourceRow = GeneratedColumn<int>(
    'source_row',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    date,
    code,
    name,
    holder,
    channel,
    qty,
    price,
    amount,
    fee,
    stampTax,
    transferFee,
    tradeClass,
    remark,
    importBatch,
    dedupKey,
    sourceRow,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_trades';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactTrade> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('holder')) {
      context.handle(
        _holderMeta,
        holder.isAcceptableOrUnknown(data['holder']!, _holderMeta),
      );
    }
    if (data.containsKey('channel')) {
      context.handle(
        _channelMeta,
        channel.isAcceptableOrUnknown(data['channel']!, _channelMeta),
      );
    }
    if (data.containsKey('qty')) {
      context.handle(
        _qtyMeta,
        qty.isAcceptableOrUnknown(data['qty']!, _qtyMeta),
      );
    } else if (isInserting) {
      context.missing(_qtyMeta);
    }
    if (data.containsKey('price')) {
      context.handle(
        _priceMeta,
        price.isAcceptableOrUnknown(data['price']!, _priceMeta),
      );
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('fee')) {
      context.handle(
        _feeMeta,
        fee.isAcceptableOrUnknown(data['fee']!, _feeMeta),
      );
    }
    if (data.containsKey('stamp_tax')) {
      context.handle(
        _stampTaxMeta,
        stampTax.isAcceptableOrUnknown(data['stamp_tax']!, _stampTaxMeta),
      );
    }
    if (data.containsKey('transfer_fee')) {
      context.handle(
        _transferFeeMeta,
        transferFee.isAcceptableOrUnknown(
          data['transfer_fee']!,
          _transferFeeMeta,
        ),
      );
    }
    if (data.containsKey('trade_class')) {
      context.handle(
        _tradeClassMeta,
        tradeClass.isAcceptableOrUnknown(data['trade_class']!, _tradeClassMeta),
      );
    } else if (isInserting) {
      context.missing(_tradeClassMeta);
    }
    if (data.containsKey('remark')) {
      context.handle(
        _remarkMeta,
        remark.isAcceptableOrUnknown(data['remark']!, _remarkMeta),
      );
    }
    if (data.containsKey('import_batch')) {
      context.handle(
        _importBatchMeta,
        importBatch.isAcceptableOrUnknown(
          data['import_batch']!,
          _importBatchMeta,
        ),
      );
    }
    if (data.containsKey('dedup_key')) {
      context.handle(
        _dedupKeyMeta,
        dedupKey.isAcceptableOrUnknown(data['dedup_key']!, _dedupKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dedupKeyMeta);
    }
    if (data.containsKey('source_row')) {
      context.handle(
        _sourceRowMeta,
        sourceRow.isAcceptableOrUnknown(data['source_row']!, _sourceRowMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FactTrade map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactTrade(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      ),
      holder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}holder'],
      ),
      channel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}channel'],
      ),
      qty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qty'],
      )!,
      price: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}price'],
      ),
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amount'],
      )!,
      fee: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}fee'],
      ),
      stampTax: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}stamp_tax'],
      ),
      transferFee: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}transfer_fee'],
      ),
      tradeClass: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trade_class'],
      )!,
      remark: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remark'],
      ),
      importBatch: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}import_batch'],
      ),
      dedupKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dedup_key'],
      )!,
      sourceRow: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}source_row'],
      ),
    );
  }

  @override
  $FactTradesTable createAlias(String alias) {
    return $FactTradesTable(attachedDatabase, alias);
  }
}

class FactTrade extends DataClass implements Insertable<FactTrade> {
  final int id;
  final String date;
  final String code;
  final String? name;
  final String? holder;
  final String? channel;

  /// 成交数量（股）
  final double qty;
  final double? price;

  /// 发生金额（流入为正、流出为负，除息为正、红利税为负）
  final double amount;
  final double? fee;
  final double? stampTax;
  final double? transferFee;

  /// buy / sell / cashDividend / dividendTax / shareBonus / shareConvert / rightsIssue / other
  final String tradeClass;
  final String? remark;
  final String? importBatch;

  /// 幂等去重键
  final String dedupKey;
  final int? sourceRow;
  const FactTrade({
    required this.id,
    required this.date,
    required this.code,
    this.name,
    this.holder,
    this.channel,
    required this.qty,
    this.price,
    required this.amount,
    this.fee,
    this.stampTax,
    this.transferFee,
    required this.tradeClass,
    this.remark,
    this.importBatch,
    required this.dedupKey,
    this.sourceRow,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['date'] = Variable<String>(date);
    map['code'] = Variable<String>(code);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    if (!nullToAbsent || holder != null) {
      map['holder'] = Variable<String>(holder);
    }
    if (!nullToAbsent || channel != null) {
      map['channel'] = Variable<String>(channel);
    }
    map['qty'] = Variable<double>(qty);
    if (!nullToAbsent || price != null) {
      map['price'] = Variable<double>(price);
    }
    map['amount'] = Variable<double>(amount);
    if (!nullToAbsent || fee != null) {
      map['fee'] = Variable<double>(fee);
    }
    if (!nullToAbsent || stampTax != null) {
      map['stamp_tax'] = Variable<double>(stampTax);
    }
    if (!nullToAbsent || transferFee != null) {
      map['transfer_fee'] = Variable<double>(transferFee);
    }
    map['trade_class'] = Variable<String>(tradeClass);
    if (!nullToAbsent || remark != null) {
      map['remark'] = Variable<String>(remark);
    }
    if (!nullToAbsent || importBatch != null) {
      map['import_batch'] = Variable<String>(importBatch);
    }
    map['dedup_key'] = Variable<String>(dedupKey);
    if (!nullToAbsent || sourceRow != null) {
      map['source_row'] = Variable<int>(sourceRow);
    }
    return map;
  }

  FactTradesCompanion toCompanion(bool nullToAbsent) {
    return FactTradesCompanion(
      id: Value(id),
      date: Value(date),
      code: Value(code),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      holder: holder == null && nullToAbsent
          ? const Value.absent()
          : Value(holder),
      channel: channel == null && nullToAbsent
          ? const Value.absent()
          : Value(channel),
      qty: Value(qty),
      price: price == null && nullToAbsent
          ? const Value.absent()
          : Value(price),
      amount: Value(amount),
      fee: fee == null && nullToAbsent ? const Value.absent() : Value(fee),
      stampTax: stampTax == null && nullToAbsent
          ? const Value.absent()
          : Value(stampTax),
      transferFee: transferFee == null && nullToAbsent
          ? const Value.absent()
          : Value(transferFee),
      tradeClass: Value(tradeClass),
      remark: remark == null && nullToAbsent
          ? const Value.absent()
          : Value(remark),
      importBatch: importBatch == null && nullToAbsent
          ? const Value.absent()
          : Value(importBatch),
      dedupKey: Value(dedupKey),
      sourceRow: sourceRow == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceRow),
    );
  }

  factory FactTrade.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactTrade(
      id: serializer.fromJson<int>(json['id']),
      date: serializer.fromJson<String>(json['date']),
      code: serializer.fromJson<String>(json['code']),
      name: serializer.fromJson<String?>(json['name']),
      holder: serializer.fromJson<String?>(json['holder']),
      channel: serializer.fromJson<String?>(json['channel']),
      qty: serializer.fromJson<double>(json['qty']),
      price: serializer.fromJson<double?>(json['price']),
      amount: serializer.fromJson<double>(json['amount']),
      fee: serializer.fromJson<double?>(json['fee']),
      stampTax: serializer.fromJson<double?>(json['stampTax']),
      transferFee: serializer.fromJson<double?>(json['transferFee']),
      tradeClass: serializer.fromJson<String>(json['tradeClass']),
      remark: serializer.fromJson<String?>(json['remark']),
      importBatch: serializer.fromJson<String?>(json['importBatch']),
      dedupKey: serializer.fromJson<String>(json['dedupKey']),
      sourceRow: serializer.fromJson<int?>(json['sourceRow']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'date': serializer.toJson<String>(date),
      'code': serializer.toJson<String>(code),
      'name': serializer.toJson<String?>(name),
      'holder': serializer.toJson<String?>(holder),
      'channel': serializer.toJson<String?>(channel),
      'qty': serializer.toJson<double>(qty),
      'price': serializer.toJson<double?>(price),
      'amount': serializer.toJson<double>(amount),
      'fee': serializer.toJson<double?>(fee),
      'stampTax': serializer.toJson<double?>(stampTax),
      'transferFee': serializer.toJson<double?>(transferFee),
      'tradeClass': serializer.toJson<String>(tradeClass),
      'remark': serializer.toJson<String?>(remark),
      'importBatch': serializer.toJson<String?>(importBatch),
      'dedupKey': serializer.toJson<String>(dedupKey),
      'sourceRow': serializer.toJson<int?>(sourceRow),
    };
  }

  FactTrade copyWith({
    int? id,
    String? date,
    String? code,
    Value<String?> name = const Value.absent(),
    Value<String?> holder = const Value.absent(),
    Value<String?> channel = const Value.absent(),
    double? qty,
    Value<double?> price = const Value.absent(),
    double? amount,
    Value<double?> fee = const Value.absent(),
    Value<double?> stampTax = const Value.absent(),
    Value<double?> transferFee = const Value.absent(),
    String? tradeClass,
    Value<String?> remark = const Value.absent(),
    Value<String?> importBatch = const Value.absent(),
    String? dedupKey,
    Value<int?> sourceRow = const Value.absent(),
  }) => FactTrade(
    id: id ?? this.id,
    date: date ?? this.date,
    code: code ?? this.code,
    name: name.present ? name.value : this.name,
    holder: holder.present ? holder.value : this.holder,
    channel: channel.present ? channel.value : this.channel,
    qty: qty ?? this.qty,
    price: price.present ? price.value : this.price,
    amount: amount ?? this.amount,
    fee: fee.present ? fee.value : this.fee,
    stampTax: stampTax.present ? stampTax.value : this.stampTax,
    transferFee: transferFee.present ? transferFee.value : this.transferFee,
    tradeClass: tradeClass ?? this.tradeClass,
    remark: remark.present ? remark.value : this.remark,
    importBatch: importBatch.present ? importBatch.value : this.importBatch,
    dedupKey: dedupKey ?? this.dedupKey,
    sourceRow: sourceRow.present ? sourceRow.value : this.sourceRow,
  );
  FactTrade copyWithCompanion(FactTradesCompanion data) {
    return FactTrade(
      id: data.id.present ? data.id.value : this.id,
      date: data.date.present ? data.date.value : this.date,
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      holder: data.holder.present ? data.holder.value : this.holder,
      channel: data.channel.present ? data.channel.value : this.channel,
      qty: data.qty.present ? data.qty.value : this.qty,
      price: data.price.present ? data.price.value : this.price,
      amount: data.amount.present ? data.amount.value : this.amount,
      fee: data.fee.present ? data.fee.value : this.fee,
      stampTax: data.stampTax.present ? data.stampTax.value : this.stampTax,
      transferFee: data.transferFee.present
          ? data.transferFee.value
          : this.transferFee,
      tradeClass: data.tradeClass.present
          ? data.tradeClass.value
          : this.tradeClass,
      remark: data.remark.present ? data.remark.value : this.remark,
      importBatch: data.importBatch.present
          ? data.importBatch.value
          : this.importBatch,
      dedupKey: data.dedupKey.present ? data.dedupKey.value : this.dedupKey,
      sourceRow: data.sourceRow.present ? data.sourceRow.value : this.sourceRow,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactTrade(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('holder: $holder, ')
          ..write('channel: $channel, ')
          ..write('qty: $qty, ')
          ..write('price: $price, ')
          ..write('amount: $amount, ')
          ..write('fee: $fee, ')
          ..write('stampTax: $stampTax, ')
          ..write('transferFee: $transferFee, ')
          ..write('tradeClass: $tradeClass, ')
          ..write('remark: $remark, ')
          ..write('importBatch: $importBatch, ')
          ..write('dedupKey: $dedupKey, ')
          ..write('sourceRow: $sourceRow')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    date,
    code,
    name,
    holder,
    channel,
    qty,
    price,
    amount,
    fee,
    stampTax,
    transferFee,
    tradeClass,
    remark,
    importBatch,
    dedupKey,
    sourceRow,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactTrade &&
          other.id == this.id &&
          other.date == this.date &&
          other.code == this.code &&
          other.name == this.name &&
          other.holder == this.holder &&
          other.channel == this.channel &&
          other.qty == this.qty &&
          other.price == this.price &&
          other.amount == this.amount &&
          other.fee == this.fee &&
          other.stampTax == this.stampTax &&
          other.transferFee == this.transferFee &&
          other.tradeClass == this.tradeClass &&
          other.remark == this.remark &&
          other.importBatch == this.importBatch &&
          other.dedupKey == this.dedupKey &&
          other.sourceRow == this.sourceRow);
}

class FactTradesCompanion extends UpdateCompanion<FactTrade> {
  final Value<int> id;
  final Value<String> date;
  final Value<String> code;
  final Value<String?> name;
  final Value<String?> holder;
  final Value<String?> channel;
  final Value<double> qty;
  final Value<double?> price;
  final Value<double> amount;
  final Value<double?> fee;
  final Value<double?> stampTax;
  final Value<double?> transferFee;
  final Value<String> tradeClass;
  final Value<String?> remark;
  final Value<String?> importBatch;
  final Value<String> dedupKey;
  final Value<int?> sourceRow;
  const FactTradesCompanion({
    this.id = const Value.absent(),
    this.date = const Value.absent(),
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.holder = const Value.absent(),
    this.channel = const Value.absent(),
    this.qty = const Value.absent(),
    this.price = const Value.absent(),
    this.amount = const Value.absent(),
    this.fee = const Value.absent(),
    this.stampTax = const Value.absent(),
    this.transferFee = const Value.absent(),
    this.tradeClass = const Value.absent(),
    this.remark = const Value.absent(),
    this.importBatch = const Value.absent(),
    this.dedupKey = const Value.absent(),
    this.sourceRow = const Value.absent(),
  });
  FactTradesCompanion.insert({
    this.id = const Value.absent(),
    required String date,
    required String code,
    this.name = const Value.absent(),
    this.holder = const Value.absent(),
    this.channel = const Value.absent(),
    required double qty,
    this.price = const Value.absent(),
    required double amount,
    this.fee = const Value.absent(),
    this.stampTax = const Value.absent(),
    this.transferFee = const Value.absent(),
    required String tradeClass,
    this.remark = const Value.absent(),
    this.importBatch = const Value.absent(),
    required String dedupKey,
    this.sourceRow = const Value.absent(),
  }) : date = Value(date),
       code = Value(code),
       qty = Value(qty),
       amount = Value(amount),
       tradeClass = Value(tradeClass),
       dedupKey = Value(dedupKey);
  static Insertable<FactTrade> custom({
    Expression<int>? id,
    Expression<String>? date,
    Expression<String>? code,
    Expression<String>? name,
    Expression<String>? holder,
    Expression<String>? channel,
    Expression<double>? qty,
    Expression<double>? price,
    Expression<double>? amount,
    Expression<double>? fee,
    Expression<double>? stampTax,
    Expression<double>? transferFee,
    Expression<String>? tradeClass,
    Expression<String>? remark,
    Expression<String>? importBatch,
    Expression<String>? dedupKey,
    Expression<int>? sourceRow,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (date != null) 'date': date,
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (holder != null) 'holder': holder,
      if (channel != null) 'channel': channel,
      if (qty != null) 'qty': qty,
      if (price != null) 'price': price,
      if (amount != null) 'amount': amount,
      if (fee != null) 'fee': fee,
      if (stampTax != null) 'stamp_tax': stampTax,
      if (transferFee != null) 'transfer_fee': transferFee,
      if (tradeClass != null) 'trade_class': tradeClass,
      if (remark != null) 'remark': remark,
      if (importBatch != null) 'import_batch': importBatch,
      if (dedupKey != null) 'dedup_key': dedupKey,
      if (sourceRow != null) 'source_row': sourceRow,
    });
  }

  FactTradesCompanion copyWith({
    Value<int>? id,
    Value<String>? date,
    Value<String>? code,
    Value<String?>? name,
    Value<String?>? holder,
    Value<String?>? channel,
    Value<double>? qty,
    Value<double?>? price,
    Value<double>? amount,
    Value<double?>? fee,
    Value<double?>? stampTax,
    Value<double?>? transferFee,
    Value<String>? tradeClass,
    Value<String?>? remark,
    Value<String?>? importBatch,
    Value<String>? dedupKey,
    Value<int?>? sourceRow,
  }) {
    return FactTradesCompanion(
      id: id ?? this.id,
      date: date ?? this.date,
      code: code ?? this.code,
      name: name ?? this.name,
      holder: holder ?? this.holder,
      channel: channel ?? this.channel,
      qty: qty ?? this.qty,
      price: price ?? this.price,
      amount: amount ?? this.amount,
      fee: fee ?? this.fee,
      stampTax: stampTax ?? this.stampTax,
      transferFee: transferFee ?? this.transferFee,
      tradeClass: tradeClass ?? this.tradeClass,
      remark: remark ?? this.remark,
      importBatch: importBatch ?? this.importBatch,
      dedupKey: dedupKey ?? this.dedupKey,
      sourceRow: sourceRow ?? this.sourceRow,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (holder.present) {
      map['holder'] = Variable<String>(holder.value);
    }
    if (channel.present) {
      map['channel'] = Variable<String>(channel.value);
    }
    if (qty.present) {
      map['qty'] = Variable<double>(qty.value);
    }
    if (price.present) {
      map['price'] = Variable<double>(price.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (fee.present) {
      map['fee'] = Variable<double>(fee.value);
    }
    if (stampTax.present) {
      map['stamp_tax'] = Variable<double>(stampTax.value);
    }
    if (transferFee.present) {
      map['transfer_fee'] = Variable<double>(transferFee.value);
    }
    if (tradeClass.present) {
      map['trade_class'] = Variable<String>(tradeClass.value);
    }
    if (remark.present) {
      map['remark'] = Variable<String>(remark.value);
    }
    if (importBatch.present) {
      map['import_batch'] = Variable<String>(importBatch.value);
    }
    if (dedupKey.present) {
      map['dedup_key'] = Variable<String>(dedupKey.value);
    }
    if (sourceRow.present) {
      map['source_row'] = Variable<int>(sourceRow.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactTradesCompanion(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('holder: $holder, ')
          ..write('channel: $channel, ')
          ..write('qty: $qty, ')
          ..write('price: $price, ')
          ..write('amount: $amount, ')
          ..write('fee: $fee, ')
          ..write('stampTax: $stampTax, ')
          ..write('transferFee: $transferFee, ')
          ..write('tradeClass: $tradeClass, ')
          ..write('remark: $remark, ')
          ..write('importBatch: $importBatch, ')
          ..write('dedupKey: $dedupKey, ')
          ..write('sourceRow: $sourceRow')
          ..write(')'))
        .toString();
  }
}

class $FactValuationsTable extends FactValuations
    with TableInfo<$FactValuationsTable, FactValuation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactValuationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _indexNameMeta = const VerificationMeta(
    'indexName',
  );
  @override
  late final GeneratedColumn<String> indexName = GeneratedColumn<String>(
    'index_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _undervalueRatioMeta = const VerificationMeta(
    'undervalueRatio',
  );
  @override
  late final GeneratedColumn<double> undervalueRatio = GeneratedColumn<double>(
    'undervalue_ratio',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pePbPctMeta = const VerificationMeta(
    'pePbPct',
  );
  @override
  late final GeneratedColumn<double> pePbPct = GeneratedColumn<double>(
    'pe_pb_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _roeMeta = const VerificationMeta('roe');
  @override
  late final GeneratedColumn<double> roe = GeneratedColumn<double>(
    'roe',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _prosperityMeta = const VerificationMeta(
    'prosperity',
  );
  @override
  late final GeneratedColumn<double> prosperity = GeneratedColumn<double>(
    'prosperity',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pePctMeta = const VerificationMeta('pePct');
  @override
  late final GeneratedColumn<double> pePct = GeneratedColumn<double>(
    'pe_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pbPctMeta = const VerificationMeta('pbPct');
  @override
  late final GeneratedColumn<double> pbPct = GeneratedColumn<double>(
    'pb_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _divPctMeta = const VerificationMeta('divPct');
  @override
  late final GeneratedColumn<double> divPct = GeneratedColumn<double>(
    'div_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('manual'),
  );
  static const VerificationMeta _batchIdMeta = const VerificationMeta(
    'batchId',
  );
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
    'batch_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    indexName,
    date,
    undervalueRatio,
    pePbPct,
    roe,
    prosperity,
    pePct,
    pbPct,
    divPct,
    source,
    batchId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_valuations';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactValuation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('index_name')) {
      context.handle(
        _indexNameMeta,
        indexName.isAcceptableOrUnknown(data['index_name']!, _indexNameMeta),
      );
    } else if (isInserting) {
      context.missing(_indexNameMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('undervalue_ratio')) {
      context.handle(
        _undervalueRatioMeta,
        undervalueRatio.isAcceptableOrUnknown(
          data['undervalue_ratio']!,
          _undervalueRatioMeta,
        ),
      );
    }
    if (data.containsKey('pe_pb_pct')) {
      context.handle(
        _pePbPctMeta,
        pePbPct.isAcceptableOrUnknown(data['pe_pb_pct']!, _pePbPctMeta),
      );
    }
    if (data.containsKey('roe')) {
      context.handle(
        _roeMeta,
        roe.isAcceptableOrUnknown(data['roe']!, _roeMeta),
      );
    }
    if (data.containsKey('prosperity')) {
      context.handle(
        _prosperityMeta,
        prosperity.isAcceptableOrUnknown(data['prosperity']!, _prosperityMeta),
      );
    }
    if (data.containsKey('pe_pct')) {
      context.handle(
        _pePctMeta,
        pePct.isAcceptableOrUnknown(data['pe_pct']!, _pePctMeta),
      );
    }
    if (data.containsKey('pb_pct')) {
      context.handle(
        _pbPctMeta,
        pbPct.isAcceptableOrUnknown(data['pb_pct']!, _pbPctMeta),
      );
    }
    if (data.containsKey('div_pct')) {
      context.handle(
        _divPctMeta,
        divPct.isAcceptableOrUnknown(data['div_pct']!, _divPctMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('batch_id')) {
      context.handle(
        _batchIdMeta,
        batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {indexName, date};
  @override
  FactValuation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactValuation(
      indexName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}index_name'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      undervalueRatio: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}undervalue_ratio'],
      ),
      pePbPct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}pe_pb_pct'],
      ),
      roe: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}roe'],
      ),
      prosperity: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}prosperity'],
      ),
      pePct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}pe_pct'],
      ),
      pbPct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}pb_pct'],
      ),
      divPct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}div_pct'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      batchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_id'],
      ),
    );
  }

  @override
  $FactValuationsTable createAlias(String alias) {
    return $FactValuationsTable(attachedDatabase, alias);
  }
}

class FactValuation extends DataClass implements Insertable<FactValuation> {
  final String indexName;
  final String date;
  final double? undervalueRatio;
  final double? pePbPct;
  final double? roe;
  final double? prosperity;

  /// PE(TTM) 滚动历史分位（0–1，v1.1；与旧 pePbPct 分开存，不混语义）
  final double? pePct;

  /// PB 滚动历史分位（0–1，v1.1）
  final double? pbPct;

  /// 股息率滚动历史分位（0–1，v1.1；首版自动源无长历史，写 null）
  final double? divPct;

  /// manual / excel / migration / api / danjuan
  final String source;
  final String? batchId;
  const FactValuation({
    required this.indexName,
    required this.date,
    this.undervalueRatio,
    this.pePbPct,
    this.roe,
    this.prosperity,
    this.pePct,
    this.pbPct,
    this.divPct,
    required this.source,
    this.batchId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['index_name'] = Variable<String>(indexName);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || undervalueRatio != null) {
      map['undervalue_ratio'] = Variable<double>(undervalueRatio);
    }
    if (!nullToAbsent || pePbPct != null) {
      map['pe_pb_pct'] = Variable<double>(pePbPct);
    }
    if (!nullToAbsent || roe != null) {
      map['roe'] = Variable<double>(roe);
    }
    if (!nullToAbsent || prosperity != null) {
      map['prosperity'] = Variable<double>(prosperity);
    }
    if (!nullToAbsent || pePct != null) {
      map['pe_pct'] = Variable<double>(pePct);
    }
    if (!nullToAbsent || pbPct != null) {
      map['pb_pct'] = Variable<double>(pbPct);
    }
    if (!nullToAbsent || divPct != null) {
      map['div_pct'] = Variable<double>(divPct);
    }
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || batchId != null) {
      map['batch_id'] = Variable<String>(batchId);
    }
    return map;
  }

  FactValuationsCompanion toCompanion(bool nullToAbsent) {
    return FactValuationsCompanion(
      indexName: Value(indexName),
      date: Value(date),
      undervalueRatio: undervalueRatio == null && nullToAbsent
          ? const Value.absent()
          : Value(undervalueRatio),
      pePbPct: pePbPct == null && nullToAbsent
          ? const Value.absent()
          : Value(pePbPct),
      roe: roe == null && nullToAbsent ? const Value.absent() : Value(roe),
      prosperity: prosperity == null && nullToAbsent
          ? const Value.absent()
          : Value(prosperity),
      pePct: pePct == null && nullToAbsent
          ? const Value.absent()
          : Value(pePct),
      pbPct: pbPct == null && nullToAbsent
          ? const Value.absent()
          : Value(pbPct),
      divPct: divPct == null && nullToAbsent
          ? const Value.absent()
          : Value(divPct),
      source: Value(source),
      batchId: batchId == null && nullToAbsent
          ? const Value.absent()
          : Value(batchId),
    );
  }

  factory FactValuation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactValuation(
      indexName: serializer.fromJson<String>(json['indexName']),
      date: serializer.fromJson<String>(json['date']),
      undervalueRatio: serializer.fromJson<double?>(json['undervalueRatio']),
      pePbPct: serializer.fromJson<double?>(json['pePbPct']),
      roe: serializer.fromJson<double?>(json['roe']),
      prosperity: serializer.fromJson<double?>(json['prosperity']),
      pePct: serializer.fromJson<double?>(json['pePct']),
      pbPct: serializer.fromJson<double?>(json['pbPct']),
      divPct: serializer.fromJson<double?>(json['divPct']),
      source: serializer.fromJson<String>(json['source']),
      batchId: serializer.fromJson<String?>(json['batchId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'indexName': serializer.toJson<String>(indexName),
      'date': serializer.toJson<String>(date),
      'undervalueRatio': serializer.toJson<double?>(undervalueRatio),
      'pePbPct': serializer.toJson<double?>(pePbPct),
      'roe': serializer.toJson<double?>(roe),
      'prosperity': serializer.toJson<double?>(prosperity),
      'pePct': serializer.toJson<double?>(pePct),
      'pbPct': serializer.toJson<double?>(pbPct),
      'divPct': serializer.toJson<double?>(divPct),
      'source': serializer.toJson<String>(source),
      'batchId': serializer.toJson<String?>(batchId),
    };
  }

  FactValuation copyWith({
    String? indexName,
    String? date,
    Value<double?> undervalueRatio = const Value.absent(),
    Value<double?> pePbPct = const Value.absent(),
    Value<double?> roe = const Value.absent(),
    Value<double?> prosperity = const Value.absent(),
    Value<double?> pePct = const Value.absent(),
    Value<double?> pbPct = const Value.absent(),
    Value<double?> divPct = const Value.absent(),
    String? source,
    Value<String?> batchId = const Value.absent(),
  }) => FactValuation(
    indexName: indexName ?? this.indexName,
    date: date ?? this.date,
    undervalueRatio: undervalueRatio.present
        ? undervalueRatio.value
        : this.undervalueRatio,
    pePbPct: pePbPct.present ? pePbPct.value : this.pePbPct,
    roe: roe.present ? roe.value : this.roe,
    prosperity: prosperity.present ? prosperity.value : this.prosperity,
    pePct: pePct.present ? pePct.value : this.pePct,
    pbPct: pbPct.present ? pbPct.value : this.pbPct,
    divPct: divPct.present ? divPct.value : this.divPct,
    source: source ?? this.source,
    batchId: batchId.present ? batchId.value : this.batchId,
  );
  FactValuation copyWithCompanion(FactValuationsCompanion data) {
    return FactValuation(
      indexName: data.indexName.present ? data.indexName.value : this.indexName,
      date: data.date.present ? data.date.value : this.date,
      undervalueRatio: data.undervalueRatio.present
          ? data.undervalueRatio.value
          : this.undervalueRatio,
      pePbPct: data.pePbPct.present ? data.pePbPct.value : this.pePbPct,
      roe: data.roe.present ? data.roe.value : this.roe,
      prosperity: data.prosperity.present
          ? data.prosperity.value
          : this.prosperity,
      pePct: data.pePct.present ? data.pePct.value : this.pePct,
      pbPct: data.pbPct.present ? data.pbPct.value : this.pbPct,
      divPct: data.divPct.present ? data.divPct.value : this.divPct,
      source: data.source.present ? data.source.value : this.source,
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactValuation(')
          ..write('indexName: $indexName, ')
          ..write('date: $date, ')
          ..write('undervalueRatio: $undervalueRatio, ')
          ..write('pePbPct: $pePbPct, ')
          ..write('roe: $roe, ')
          ..write('prosperity: $prosperity, ')
          ..write('pePct: $pePct, ')
          ..write('pbPct: $pbPct, ')
          ..write('divPct: $divPct, ')
          ..write('source: $source, ')
          ..write('batchId: $batchId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    indexName,
    date,
    undervalueRatio,
    pePbPct,
    roe,
    prosperity,
    pePct,
    pbPct,
    divPct,
    source,
    batchId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactValuation &&
          other.indexName == this.indexName &&
          other.date == this.date &&
          other.undervalueRatio == this.undervalueRatio &&
          other.pePbPct == this.pePbPct &&
          other.roe == this.roe &&
          other.prosperity == this.prosperity &&
          other.pePct == this.pePct &&
          other.pbPct == this.pbPct &&
          other.divPct == this.divPct &&
          other.source == this.source &&
          other.batchId == this.batchId);
}

class FactValuationsCompanion extends UpdateCompanion<FactValuation> {
  final Value<String> indexName;
  final Value<String> date;
  final Value<double?> undervalueRatio;
  final Value<double?> pePbPct;
  final Value<double?> roe;
  final Value<double?> prosperity;
  final Value<double?> pePct;
  final Value<double?> pbPct;
  final Value<double?> divPct;
  final Value<String> source;
  final Value<String?> batchId;
  final Value<int> rowid;
  const FactValuationsCompanion({
    this.indexName = const Value.absent(),
    this.date = const Value.absent(),
    this.undervalueRatio = const Value.absent(),
    this.pePbPct = const Value.absent(),
    this.roe = const Value.absent(),
    this.prosperity = const Value.absent(),
    this.pePct = const Value.absent(),
    this.pbPct = const Value.absent(),
    this.divPct = const Value.absent(),
    this.source = const Value.absent(),
    this.batchId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FactValuationsCompanion.insert({
    required String indexName,
    required String date,
    this.undervalueRatio = const Value.absent(),
    this.pePbPct = const Value.absent(),
    this.roe = const Value.absent(),
    this.prosperity = const Value.absent(),
    this.pePct = const Value.absent(),
    this.pbPct = const Value.absent(),
    this.divPct = const Value.absent(),
    this.source = const Value.absent(),
    this.batchId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : indexName = Value(indexName),
       date = Value(date);
  static Insertable<FactValuation> custom({
    Expression<String>? indexName,
    Expression<String>? date,
    Expression<double>? undervalueRatio,
    Expression<double>? pePbPct,
    Expression<double>? roe,
    Expression<double>? prosperity,
    Expression<double>? pePct,
    Expression<double>? pbPct,
    Expression<double>? divPct,
    Expression<String>? source,
    Expression<String>? batchId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (indexName != null) 'index_name': indexName,
      if (date != null) 'date': date,
      if (undervalueRatio != null) 'undervalue_ratio': undervalueRatio,
      if (pePbPct != null) 'pe_pb_pct': pePbPct,
      if (roe != null) 'roe': roe,
      if (prosperity != null) 'prosperity': prosperity,
      if (pePct != null) 'pe_pct': pePct,
      if (pbPct != null) 'pb_pct': pbPct,
      if (divPct != null) 'div_pct': divPct,
      if (source != null) 'source': source,
      if (batchId != null) 'batch_id': batchId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FactValuationsCompanion copyWith({
    Value<String>? indexName,
    Value<String>? date,
    Value<double?>? undervalueRatio,
    Value<double?>? pePbPct,
    Value<double?>? roe,
    Value<double?>? prosperity,
    Value<double?>? pePct,
    Value<double?>? pbPct,
    Value<double?>? divPct,
    Value<String>? source,
    Value<String?>? batchId,
    Value<int>? rowid,
  }) {
    return FactValuationsCompanion(
      indexName: indexName ?? this.indexName,
      date: date ?? this.date,
      undervalueRatio: undervalueRatio ?? this.undervalueRatio,
      pePbPct: pePbPct ?? this.pePbPct,
      roe: roe ?? this.roe,
      prosperity: prosperity ?? this.prosperity,
      pePct: pePct ?? this.pePct,
      pbPct: pbPct ?? this.pbPct,
      divPct: divPct ?? this.divPct,
      source: source ?? this.source,
      batchId: batchId ?? this.batchId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (indexName.present) {
      map['index_name'] = Variable<String>(indexName.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (undervalueRatio.present) {
      map['undervalue_ratio'] = Variable<double>(undervalueRatio.value);
    }
    if (pePbPct.present) {
      map['pe_pb_pct'] = Variable<double>(pePbPct.value);
    }
    if (roe.present) {
      map['roe'] = Variable<double>(roe.value);
    }
    if (prosperity.present) {
      map['prosperity'] = Variable<double>(prosperity.value);
    }
    if (pePct.present) {
      map['pe_pct'] = Variable<double>(pePct.value);
    }
    if (pbPct.present) {
      map['pb_pct'] = Variable<double>(pbPct.value);
    }
    if (divPct.present) {
      map['div_pct'] = Variable<double>(divPct.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactValuationsCompanion(')
          ..write('indexName: $indexName, ')
          ..write('date: $date, ')
          ..write('undervalueRatio: $undervalueRatio, ')
          ..write('pePbPct: $pePbPct, ')
          ..write('roe: $roe, ')
          ..write('prosperity: $prosperity, ')
          ..write('pePct: $pePct, ')
          ..write('pbPct: $pbPct, ')
          ..write('divPct: $divPct, ')
          ..write('source: $source, ')
          ..write('batchId: $batchId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FactEventsTable extends FactEvents
    with TableInfo<$FactEventsTable, FactEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eventMeta = const VerificationMeta('event');
  @override
  late final GeneratedColumn<String> event = GeneratedColumn<String>(
    'event',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _detailMeta = const VerificationMeta('detail');
  @override
  late final GeneratedColumn<String> detail = GeneratedColumn<String>(
    'detail',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _investTypeMeta = const VerificationMeta(
    'investType',
  );
  @override
  late final GeneratedColumn<String> investType = GeneratedColumn<String>(
    'invest_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _investNameMeta = const VerificationMeta(
    'investName',
  );
  @override
  late final GeneratedColumn<String> investName = GeneratedColumn<String>(
    'invest_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _impactAmountMeta = const VerificationMeta(
    'impactAmount',
  );
  @override
  late final GeneratedColumn<double> impactAmount = GeneratedColumn<double>(
    'impact_amount',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dedupKeyMeta = const VerificationMeta(
    'dedupKey',
  );
  @override
  late final GeneratedColumn<String> dedupKey = GeneratedColumn<String>(
    'dedup_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    date,
    event,
    detail,
    investType,
    investName,
    impactAmount,
    dedupKey,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('event')) {
      context.handle(
        _eventMeta,
        event.isAcceptableOrUnknown(data['event']!, _eventMeta),
      );
    }
    if (data.containsKey('detail')) {
      context.handle(
        _detailMeta,
        detail.isAcceptableOrUnknown(data['detail']!, _detailMeta),
      );
    }
    if (data.containsKey('invest_type')) {
      context.handle(
        _investTypeMeta,
        investType.isAcceptableOrUnknown(data['invest_type']!, _investTypeMeta),
      );
    }
    if (data.containsKey('invest_name')) {
      context.handle(
        _investNameMeta,
        investName.isAcceptableOrUnknown(data['invest_name']!, _investNameMeta),
      );
    }
    if (data.containsKey('impact_amount')) {
      context.handle(
        _impactAmountMeta,
        impactAmount.isAcceptableOrUnknown(
          data['impact_amount']!,
          _impactAmountMeta,
        ),
      );
    }
    if (data.containsKey('dedup_key')) {
      context.handle(
        _dedupKeyMeta,
        dedupKey.isAcceptableOrUnknown(data['dedup_key']!, _dedupKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dedupKeyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FactEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      event: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event'],
      ),
      detail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}detail'],
      ),
      investType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invest_type'],
      ),
      investName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invest_name'],
      ),
      impactAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}impact_amount'],
      ),
      dedupKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dedup_key'],
      )!,
    );
  }

  @override
  $FactEventsTable createAlias(String alias) {
    return $FactEventsTable(attachedDatabase, alias);
  }
}

class FactEvent extends DataClass implements Insertable<FactEvent> {
  final int id;
  final String date;
  final String? event;
  final String? detail;
  final String? investType;
  final String? investName;
  final double? impactAmount;
  final String dedupKey;
  const FactEvent({
    required this.id,
    required this.date,
    this.event,
    this.detail,
    this.investType,
    this.investName,
    this.impactAmount,
    required this.dedupKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || event != null) {
      map['event'] = Variable<String>(event);
    }
    if (!nullToAbsent || detail != null) {
      map['detail'] = Variable<String>(detail);
    }
    if (!nullToAbsent || investType != null) {
      map['invest_type'] = Variable<String>(investType);
    }
    if (!nullToAbsent || investName != null) {
      map['invest_name'] = Variable<String>(investName);
    }
    if (!nullToAbsent || impactAmount != null) {
      map['impact_amount'] = Variable<double>(impactAmount);
    }
    map['dedup_key'] = Variable<String>(dedupKey);
    return map;
  }

  FactEventsCompanion toCompanion(bool nullToAbsent) {
    return FactEventsCompanion(
      id: Value(id),
      date: Value(date),
      event: event == null && nullToAbsent
          ? const Value.absent()
          : Value(event),
      detail: detail == null && nullToAbsent
          ? const Value.absent()
          : Value(detail),
      investType: investType == null && nullToAbsent
          ? const Value.absent()
          : Value(investType),
      investName: investName == null && nullToAbsent
          ? const Value.absent()
          : Value(investName),
      impactAmount: impactAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(impactAmount),
      dedupKey: Value(dedupKey),
    );
  }

  factory FactEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactEvent(
      id: serializer.fromJson<int>(json['id']),
      date: serializer.fromJson<String>(json['date']),
      event: serializer.fromJson<String?>(json['event']),
      detail: serializer.fromJson<String?>(json['detail']),
      investType: serializer.fromJson<String?>(json['investType']),
      investName: serializer.fromJson<String?>(json['investName']),
      impactAmount: serializer.fromJson<double?>(json['impactAmount']),
      dedupKey: serializer.fromJson<String>(json['dedupKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'date': serializer.toJson<String>(date),
      'event': serializer.toJson<String?>(event),
      'detail': serializer.toJson<String?>(detail),
      'investType': serializer.toJson<String?>(investType),
      'investName': serializer.toJson<String?>(investName),
      'impactAmount': serializer.toJson<double?>(impactAmount),
      'dedupKey': serializer.toJson<String>(dedupKey),
    };
  }

  FactEvent copyWith({
    int? id,
    String? date,
    Value<String?> event = const Value.absent(),
    Value<String?> detail = const Value.absent(),
    Value<String?> investType = const Value.absent(),
    Value<String?> investName = const Value.absent(),
    Value<double?> impactAmount = const Value.absent(),
    String? dedupKey,
  }) => FactEvent(
    id: id ?? this.id,
    date: date ?? this.date,
    event: event.present ? event.value : this.event,
    detail: detail.present ? detail.value : this.detail,
    investType: investType.present ? investType.value : this.investType,
    investName: investName.present ? investName.value : this.investName,
    impactAmount: impactAmount.present ? impactAmount.value : this.impactAmount,
    dedupKey: dedupKey ?? this.dedupKey,
  );
  FactEvent copyWithCompanion(FactEventsCompanion data) {
    return FactEvent(
      id: data.id.present ? data.id.value : this.id,
      date: data.date.present ? data.date.value : this.date,
      event: data.event.present ? data.event.value : this.event,
      detail: data.detail.present ? data.detail.value : this.detail,
      investType: data.investType.present
          ? data.investType.value
          : this.investType,
      investName: data.investName.present
          ? data.investName.value
          : this.investName,
      impactAmount: data.impactAmount.present
          ? data.impactAmount.value
          : this.impactAmount,
      dedupKey: data.dedupKey.present ? data.dedupKey.value : this.dedupKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactEvent(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('event: $event, ')
          ..write('detail: $detail, ')
          ..write('investType: $investType, ')
          ..write('investName: $investName, ')
          ..write('impactAmount: $impactAmount, ')
          ..write('dedupKey: $dedupKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    date,
    event,
    detail,
    investType,
    investName,
    impactAmount,
    dedupKey,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactEvent &&
          other.id == this.id &&
          other.date == this.date &&
          other.event == this.event &&
          other.detail == this.detail &&
          other.investType == this.investType &&
          other.investName == this.investName &&
          other.impactAmount == this.impactAmount &&
          other.dedupKey == this.dedupKey);
}

class FactEventsCompanion extends UpdateCompanion<FactEvent> {
  final Value<int> id;
  final Value<String> date;
  final Value<String?> event;
  final Value<String?> detail;
  final Value<String?> investType;
  final Value<String?> investName;
  final Value<double?> impactAmount;
  final Value<String> dedupKey;
  const FactEventsCompanion({
    this.id = const Value.absent(),
    this.date = const Value.absent(),
    this.event = const Value.absent(),
    this.detail = const Value.absent(),
    this.investType = const Value.absent(),
    this.investName = const Value.absent(),
    this.impactAmount = const Value.absent(),
    this.dedupKey = const Value.absent(),
  });
  FactEventsCompanion.insert({
    this.id = const Value.absent(),
    required String date,
    this.event = const Value.absent(),
    this.detail = const Value.absent(),
    this.investType = const Value.absent(),
    this.investName = const Value.absent(),
    this.impactAmount = const Value.absent(),
    required String dedupKey,
  }) : date = Value(date),
       dedupKey = Value(dedupKey);
  static Insertable<FactEvent> custom({
    Expression<int>? id,
    Expression<String>? date,
    Expression<String>? event,
    Expression<String>? detail,
    Expression<String>? investType,
    Expression<String>? investName,
    Expression<double>? impactAmount,
    Expression<String>? dedupKey,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (date != null) 'date': date,
      if (event != null) 'event': event,
      if (detail != null) 'detail': detail,
      if (investType != null) 'invest_type': investType,
      if (investName != null) 'invest_name': investName,
      if (impactAmount != null) 'impact_amount': impactAmount,
      if (dedupKey != null) 'dedup_key': dedupKey,
    });
  }

  FactEventsCompanion copyWith({
    Value<int>? id,
    Value<String>? date,
    Value<String?>? event,
    Value<String?>? detail,
    Value<String?>? investType,
    Value<String?>? investName,
    Value<double?>? impactAmount,
    Value<String>? dedupKey,
  }) {
    return FactEventsCompanion(
      id: id ?? this.id,
      date: date ?? this.date,
      event: event ?? this.event,
      detail: detail ?? this.detail,
      investType: investType ?? this.investType,
      investName: investName ?? this.investName,
      impactAmount: impactAmount ?? this.impactAmount,
      dedupKey: dedupKey ?? this.dedupKey,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (event.present) {
      map['event'] = Variable<String>(event.value);
    }
    if (detail.present) {
      map['detail'] = Variable<String>(detail.value);
    }
    if (investType.present) {
      map['invest_type'] = Variable<String>(investType.value);
    }
    if (investName.present) {
      map['invest_name'] = Variable<String>(investName.value);
    }
    if (impactAmount.present) {
      map['impact_amount'] = Variable<double>(impactAmount.value);
    }
    if (dedupKey.present) {
      map['dedup_key'] = Variable<String>(dedupKey.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactEventsCompanion(')
          ..write('id: $id, ')
          ..write('date: $date, ')
          ..write('event: $event, ')
          ..write('detail: $detail, ')
          ..write('investType: $investType, ')
          ..write('investName: $investName, ')
          ..write('impactAmount: $impactAmount, ')
          ..write('dedupKey: $dedupKey')
          ..write(')'))
        .toString();
  }
}

class $FactQuoteAdjTable extends FactQuoteAdj
    with TableInfo<$FactQuoteAdjTable, FactQuoteAdjData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactQuoteAdjTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qfqOpenMeta = const VerificationMeta(
    'qfqOpen',
  );
  @override
  late final GeneratedColumn<double> qfqOpen = GeneratedColumn<double>(
    'qfq_open',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qfqHighMeta = const VerificationMeta(
    'qfqHigh',
  );
  @override
  late final GeneratedColumn<double> qfqHigh = GeneratedColumn<double>(
    'qfq_high',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qfqLowMeta = const VerificationMeta('qfqLow');
  @override
  late final GeneratedColumn<double> qfqLow = GeneratedColumn<double>(
    'qfq_low',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qfqCloseMeta = const VerificationMeta(
    'qfqClose',
  );
  @override
  late final GeneratedColumn<double> qfqClose = GeneratedColumn<double>(
    'qfq_close',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hfqCloseMeta = const VerificationMeta(
    'hfqClose',
  );
  @override
  late final GeneratedColumn<double> hfqClose = GeneratedColumn<double>(
    'hfq_close',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rawCloseMeta = const VerificationMeta(
    'rawClose',
  );
  @override
  late final GeneratedColumn<double> rawClose = GeneratedColumn<double>(
    'raw_close',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _adjFactorMeta = const VerificationMeta(
    'adjFactor',
  );
  @override
  late final GeneratedColumn<double> adjFactor = GeneratedColumn<double>(
    'adj_factor',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _volumeMeta = const VerificationMeta('volume');
  @override
  late final GeneratedColumn<double> volume = GeneratedColumn<double>(
    'volume',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    code,
    date,
    qfqOpen,
    qfqHigh,
    qfqLow,
    qfqClose,
    hfqClose,
    rawClose,
    adjFactor,
    volume,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_quote_adj';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactQuoteAdjData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('qfq_open')) {
      context.handle(
        _qfqOpenMeta,
        qfqOpen.isAcceptableOrUnknown(data['qfq_open']!, _qfqOpenMeta),
      );
    } else if (isInserting) {
      context.missing(_qfqOpenMeta);
    }
    if (data.containsKey('qfq_high')) {
      context.handle(
        _qfqHighMeta,
        qfqHigh.isAcceptableOrUnknown(data['qfq_high']!, _qfqHighMeta),
      );
    } else if (isInserting) {
      context.missing(_qfqHighMeta);
    }
    if (data.containsKey('qfq_low')) {
      context.handle(
        _qfqLowMeta,
        qfqLow.isAcceptableOrUnknown(data['qfq_low']!, _qfqLowMeta),
      );
    } else if (isInserting) {
      context.missing(_qfqLowMeta);
    }
    if (data.containsKey('qfq_close')) {
      context.handle(
        _qfqCloseMeta,
        qfqClose.isAcceptableOrUnknown(data['qfq_close']!, _qfqCloseMeta),
      );
    } else if (isInserting) {
      context.missing(_qfqCloseMeta);
    }
    if (data.containsKey('hfq_close')) {
      context.handle(
        _hfqCloseMeta,
        hfqClose.isAcceptableOrUnknown(data['hfq_close']!, _hfqCloseMeta),
      );
    } else if (isInserting) {
      context.missing(_hfqCloseMeta);
    }
    if (data.containsKey('raw_close')) {
      context.handle(
        _rawCloseMeta,
        rawClose.isAcceptableOrUnknown(data['raw_close']!, _rawCloseMeta),
      );
    } else if (isInserting) {
      context.missing(_rawCloseMeta);
    }
    if (data.containsKey('adj_factor')) {
      context.handle(
        _adjFactorMeta,
        adjFactor.isAcceptableOrUnknown(data['adj_factor']!, _adjFactorMeta),
      );
    } else if (isInserting) {
      context.missing(_adjFactorMeta);
    }
    if (data.containsKey('volume')) {
      context.handle(
        _volumeMeta,
        volume.isAcceptableOrUnknown(data['volume']!, _volumeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code, date};
  @override
  FactQuoteAdjData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactQuoteAdjData(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      qfqOpen: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qfq_open'],
      )!,
      qfqHigh: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qfq_high'],
      )!,
      qfqLow: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qfq_low'],
      )!,
      qfqClose: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qfq_close'],
      )!,
      hfqClose: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}hfq_close'],
      )!,
      rawClose: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}raw_close'],
      )!,
      adjFactor: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}adj_factor'],
      )!,
      volume: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}volume'],
      ),
    );
  }

  @override
  $FactQuoteAdjTable createAlias(String alias) {
    return $FactQuoteAdjTable(attachedDatabase, alias);
  }
}

class FactQuoteAdjData extends DataClass
    implements Insertable<FactQuoteAdjData> {
  final String code;
  final String date;
  final double qfqOpen;
  final double qfqHigh;
  final double qfqLow;
  final double qfqClose;
  final double hfqClose;
  final double rawClose;

  /// 当日累计后复权因子（相对上市首日）
  final double adjFactor;
  final double? volume;
  const FactQuoteAdjData({
    required this.code,
    required this.date,
    required this.qfqOpen,
    required this.qfqHigh,
    required this.qfqLow,
    required this.qfqClose,
    required this.hfqClose,
    required this.rawClose,
    required this.adjFactor,
    this.volume,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    map['date'] = Variable<String>(date);
    map['qfq_open'] = Variable<double>(qfqOpen);
    map['qfq_high'] = Variable<double>(qfqHigh);
    map['qfq_low'] = Variable<double>(qfqLow);
    map['qfq_close'] = Variable<double>(qfqClose);
    map['hfq_close'] = Variable<double>(hfqClose);
    map['raw_close'] = Variable<double>(rawClose);
    map['adj_factor'] = Variable<double>(adjFactor);
    if (!nullToAbsent || volume != null) {
      map['volume'] = Variable<double>(volume);
    }
    return map;
  }

  FactQuoteAdjCompanion toCompanion(bool nullToAbsent) {
    return FactQuoteAdjCompanion(
      code: Value(code),
      date: Value(date),
      qfqOpen: Value(qfqOpen),
      qfqHigh: Value(qfqHigh),
      qfqLow: Value(qfqLow),
      qfqClose: Value(qfqClose),
      hfqClose: Value(hfqClose),
      rawClose: Value(rawClose),
      adjFactor: Value(adjFactor),
      volume: volume == null && nullToAbsent
          ? const Value.absent()
          : Value(volume),
    );
  }

  factory FactQuoteAdjData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactQuoteAdjData(
      code: serializer.fromJson<String>(json['code']),
      date: serializer.fromJson<String>(json['date']),
      qfqOpen: serializer.fromJson<double>(json['qfqOpen']),
      qfqHigh: serializer.fromJson<double>(json['qfqHigh']),
      qfqLow: serializer.fromJson<double>(json['qfqLow']),
      qfqClose: serializer.fromJson<double>(json['qfqClose']),
      hfqClose: serializer.fromJson<double>(json['hfqClose']),
      rawClose: serializer.fromJson<double>(json['rawClose']),
      adjFactor: serializer.fromJson<double>(json['adjFactor']),
      volume: serializer.fromJson<double?>(json['volume']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'date': serializer.toJson<String>(date),
      'qfqOpen': serializer.toJson<double>(qfqOpen),
      'qfqHigh': serializer.toJson<double>(qfqHigh),
      'qfqLow': serializer.toJson<double>(qfqLow),
      'qfqClose': serializer.toJson<double>(qfqClose),
      'hfqClose': serializer.toJson<double>(hfqClose),
      'rawClose': serializer.toJson<double>(rawClose),
      'adjFactor': serializer.toJson<double>(adjFactor),
      'volume': serializer.toJson<double?>(volume),
    };
  }

  FactQuoteAdjData copyWith({
    String? code,
    String? date,
    double? qfqOpen,
    double? qfqHigh,
    double? qfqLow,
    double? qfqClose,
    double? hfqClose,
    double? rawClose,
    double? adjFactor,
    Value<double?> volume = const Value.absent(),
  }) => FactQuoteAdjData(
    code: code ?? this.code,
    date: date ?? this.date,
    qfqOpen: qfqOpen ?? this.qfqOpen,
    qfqHigh: qfqHigh ?? this.qfqHigh,
    qfqLow: qfqLow ?? this.qfqLow,
    qfqClose: qfqClose ?? this.qfqClose,
    hfqClose: hfqClose ?? this.hfqClose,
    rawClose: rawClose ?? this.rawClose,
    adjFactor: adjFactor ?? this.adjFactor,
    volume: volume.present ? volume.value : this.volume,
  );
  FactQuoteAdjData copyWithCompanion(FactQuoteAdjCompanion data) {
    return FactQuoteAdjData(
      code: data.code.present ? data.code.value : this.code,
      date: data.date.present ? data.date.value : this.date,
      qfqOpen: data.qfqOpen.present ? data.qfqOpen.value : this.qfqOpen,
      qfqHigh: data.qfqHigh.present ? data.qfqHigh.value : this.qfqHigh,
      qfqLow: data.qfqLow.present ? data.qfqLow.value : this.qfqLow,
      qfqClose: data.qfqClose.present ? data.qfqClose.value : this.qfqClose,
      hfqClose: data.hfqClose.present ? data.hfqClose.value : this.hfqClose,
      rawClose: data.rawClose.present ? data.rawClose.value : this.rawClose,
      adjFactor: data.adjFactor.present ? data.adjFactor.value : this.adjFactor,
      volume: data.volume.present ? data.volume.value : this.volume,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactQuoteAdjData(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('qfqOpen: $qfqOpen, ')
          ..write('qfqHigh: $qfqHigh, ')
          ..write('qfqLow: $qfqLow, ')
          ..write('qfqClose: $qfqClose, ')
          ..write('hfqClose: $hfqClose, ')
          ..write('rawClose: $rawClose, ')
          ..write('adjFactor: $adjFactor, ')
          ..write('volume: $volume')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    code,
    date,
    qfqOpen,
    qfqHigh,
    qfqLow,
    qfqClose,
    hfqClose,
    rawClose,
    adjFactor,
    volume,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactQuoteAdjData &&
          other.code == this.code &&
          other.date == this.date &&
          other.qfqOpen == this.qfqOpen &&
          other.qfqHigh == this.qfqHigh &&
          other.qfqLow == this.qfqLow &&
          other.qfqClose == this.qfqClose &&
          other.hfqClose == this.hfqClose &&
          other.rawClose == this.rawClose &&
          other.adjFactor == this.adjFactor &&
          other.volume == this.volume);
}

class FactQuoteAdjCompanion extends UpdateCompanion<FactQuoteAdjData> {
  final Value<String> code;
  final Value<String> date;
  final Value<double> qfqOpen;
  final Value<double> qfqHigh;
  final Value<double> qfqLow;
  final Value<double> qfqClose;
  final Value<double> hfqClose;
  final Value<double> rawClose;
  final Value<double> adjFactor;
  final Value<double?> volume;
  final Value<int> rowid;
  const FactQuoteAdjCompanion({
    this.code = const Value.absent(),
    this.date = const Value.absent(),
    this.qfqOpen = const Value.absent(),
    this.qfqHigh = const Value.absent(),
    this.qfqLow = const Value.absent(),
    this.qfqClose = const Value.absent(),
    this.hfqClose = const Value.absent(),
    this.rawClose = const Value.absent(),
    this.adjFactor = const Value.absent(),
    this.volume = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FactQuoteAdjCompanion.insert({
    required String code,
    required String date,
    required double qfqOpen,
    required double qfqHigh,
    required double qfqLow,
    required double qfqClose,
    required double hfqClose,
    required double rawClose,
    required double adjFactor,
    this.volume = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       date = Value(date),
       qfqOpen = Value(qfqOpen),
       qfqHigh = Value(qfqHigh),
       qfqLow = Value(qfqLow),
       qfqClose = Value(qfqClose),
       hfqClose = Value(hfqClose),
       rawClose = Value(rawClose),
       adjFactor = Value(adjFactor);
  static Insertable<FactQuoteAdjData> custom({
    Expression<String>? code,
    Expression<String>? date,
    Expression<double>? qfqOpen,
    Expression<double>? qfqHigh,
    Expression<double>? qfqLow,
    Expression<double>? qfqClose,
    Expression<double>? hfqClose,
    Expression<double>? rawClose,
    Expression<double>? adjFactor,
    Expression<double>? volume,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (date != null) 'date': date,
      if (qfqOpen != null) 'qfq_open': qfqOpen,
      if (qfqHigh != null) 'qfq_high': qfqHigh,
      if (qfqLow != null) 'qfq_low': qfqLow,
      if (qfqClose != null) 'qfq_close': qfqClose,
      if (hfqClose != null) 'hfq_close': hfqClose,
      if (rawClose != null) 'raw_close': rawClose,
      if (adjFactor != null) 'adj_factor': adjFactor,
      if (volume != null) 'volume': volume,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FactQuoteAdjCompanion copyWith({
    Value<String>? code,
    Value<String>? date,
    Value<double>? qfqOpen,
    Value<double>? qfqHigh,
    Value<double>? qfqLow,
    Value<double>? qfqClose,
    Value<double>? hfqClose,
    Value<double>? rawClose,
    Value<double>? adjFactor,
    Value<double?>? volume,
    Value<int>? rowid,
  }) {
    return FactQuoteAdjCompanion(
      code: code ?? this.code,
      date: date ?? this.date,
      qfqOpen: qfqOpen ?? this.qfqOpen,
      qfqHigh: qfqHigh ?? this.qfqHigh,
      qfqLow: qfqLow ?? this.qfqLow,
      qfqClose: qfqClose ?? this.qfqClose,
      hfqClose: hfqClose ?? this.hfqClose,
      rawClose: rawClose ?? this.rawClose,
      adjFactor: adjFactor ?? this.adjFactor,
      volume: volume ?? this.volume,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (qfqOpen.present) {
      map['qfq_open'] = Variable<double>(qfqOpen.value);
    }
    if (qfqHigh.present) {
      map['qfq_high'] = Variable<double>(qfqHigh.value);
    }
    if (qfqLow.present) {
      map['qfq_low'] = Variable<double>(qfqLow.value);
    }
    if (qfqClose.present) {
      map['qfq_close'] = Variable<double>(qfqClose.value);
    }
    if (hfqClose.present) {
      map['hfq_close'] = Variable<double>(hfqClose.value);
    }
    if (rawClose.present) {
      map['raw_close'] = Variable<double>(rawClose.value);
    }
    if (adjFactor.present) {
      map['adj_factor'] = Variable<double>(adjFactor.value);
    }
    if (volume.present) {
      map['volume'] = Variable<double>(volume.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactQuoteAdjCompanion(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('qfqOpen: $qfqOpen, ')
          ..write('qfqHigh: $qfqHigh, ')
          ..write('qfqLow: $qfqLow, ')
          ..write('qfqClose: $qfqClose, ')
          ..write('hfqClose: $hfqClose, ')
          ..write('rawClose: $rawClose, ')
          ..write('adjFactor: $adjFactor, ')
          ..write('volume: $volume, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FactPositionDailyTable extends FactPositionDaily
    with TableInfo<$FactPositionDailyTable, FactPositionDailyData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactPositionDailyTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<int> accountId = GeneratedColumn<int>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalBuyQtyMeta = const VerificationMeta(
    'totalBuyQty',
  );
  @override
  late final GeneratedColumn<double> totalBuyQty = GeneratedColumn<double>(
    'total_buy_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalSellQtyMeta = const VerificationMeta(
    'totalSellQty',
  );
  @override
  late final GeneratedColumn<double> totalSellQty = GeneratedColumn<double>(
    'total_sell_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _holdingQtyMeta = const VerificationMeta(
    'holdingQty',
  );
  @override
  late final GeneratedColumn<double> holdingQty = GeneratedColumn<double>(
    'holding_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastFlatDateMeta = const VerificationMeta(
    'lastFlatDate',
  );
  @override
  late final GeneratedColumn<String> lastFlatDate = GeneratedColumn<String>(
    'last_flat_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _openAvgCostMeta = const VerificationMeta(
    'openAvgCost',
  );
  @override
  late final GeneratedColumn<double> openAvgCost = GeneratedColumn<double>(
    'open_avg_cost',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _todayBuyAmountMeta = const VerificationMeta(
    'todayBuyAmount',
  );
  @override
  late final GeneratedColumn<double> todayBuyAmount = GeneratedColumn<double>(
    'today_buy_amount',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _todayBuyQtyMeta = const VerificationMeta(
    'todayBuyQty',
  );
  @override
  late final GeneratedColumn<double> todayBuyQty = GeneratedColumn<double>(
    'today_buy_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _todaySellQtyMeta = const VerificationMeta(
    'todaySellQty',
  );
  @override
  late final GeneratedColumn<double> todaySellQty = GeneratedColumn<double>(
    'today_sell_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sellCostMeta = const VerificationMeta(
    'sellCost',
  );
  @override
  late final GeneratedColumn<double> sellCost = GeneratedColumn<double>(
    'sell_cost',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sellProfitMeta = const VerificationMeta(
    'sellProfit',
  );
  @override
  late final GeneratedColumn<double> sellProfit = GeneratedColumn<double>(
    'sell_profit',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _investCostMeta = const VerificationMeta(
    'investCost',
  );
  @override
  late final GeneratedColumn<double> investCost = GeneratedColumn<double>(
    'invest_cost',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _balanceMeta = const VerificationMeta(
    'balance',
  );
  @override
  late final GeneratedColumn<double> balance = GeneratedColumn<double>(
    'balance',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _todayAvgPriceMeta = const VerificationMeta(
    'todayAvgPrice',
  );
  @override
  late final GeneratedColumn<double> todayAvgPrice = GeneratedColumn<double>(
    'today_avg_price',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remarkMeta = const VerificationMeta('remark');
  @override
  late final GeneratedColumn<String> remark = GeneratedColumn<String>(
    'remark',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    accountId,
    date,
    totalBuyQty,
    totalSellQty,
    holdingQty,
    lastFlatDate,
    openAvgCost,
    todayBuyAmount,
    todayBuyQty,
    todaySellQty,
    sellCost,
    sellProfit,
    investCost,
    balance,
    todayAvgPrice,
    remark,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_position_daily';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactPositionDailyData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('total_buy_qty')) {
      context.handle(
        _totalBuyQtyMeta,
        totalBuyQty.isAcceptableOrUnknown(
          data['total_buy_qty']!,
          _totalBuyQtyMeta,
        ),
      );
    }
    if (data.containsKey('total_sell_qty')) {
      context.handle(
        _totalSellQtyMeta,
        totalSellQty.isAcceptableOrUnknown(
          data['total_sell_qty']!,
          _totalSellQtyMeta,
        ),
      );
    }
    if (data.containsKey('holding_qty')) {
      context.handle(
        _holdingQtyMeta,
        holdingQty.isAcceptableOrUnknown(data['holding_qty']!, _holdingQtyMeta),
      );
    }
    if (data.containsKey('last_flat_date')) {
      context.handle(
        _lastFlatDateMeta,
        lastFlatDate.isAcceptableOrUnknown(
          data['last_flat_date']!,
          _lastFlatDateMeta,
        ),
      );
    }
    if (data.containsKey('open_avg_cost')) {
      context.handle(
        _openAvgCostMeta,
        openAvgCost.isAcceptableOrUnknown(
          data['open_avg_cost']!,
          _openAvgCostMeta,
        ),
      );
    }
    if (data.containsKey('today_buy_amount')) {
      context.handle(
        _todayBuyAmountMeta,
        todayBuyAmount.isAcceptableOrUnknown(
          data['today_buy_amount']!,
          _todayBuyAmountMeta,
        ),
      );
    }
    if (data.containsKey('today_buy_qty')) {
      context.handle(
        _todayBuyQtyMeta,
        todayBuyQty.isAcceptableOrUnknown(
          data['today_buy_qty']!,
          _todayBuyQtyMeta,
        ),
      );
    }
    if (data.containsKey('today_sell_qty')) {
      context.handle(
        _todaySellQtyMeta,
        todaySellQty.isAcceptableOrUnknown(
          data['today_sell_qty']!,
          _todaySellQtyMeta,
        ),
      );
    }
    if (data.containsKey('sell_cost')) {
      context.handle(
        _sellCostMeta,
        sellCost.isAcceptableOrUnknown(data['sell_cost']!, _sellCostMeta),
      );
    }
    if (data.containsKey('sell_profit')) {
      context.handle(
        _sellProfitMeta,
        sellProfit.isAcceptableOrUnknown(data['sell_profit']!, _sellProfitMeta),
      );
    }
    if (data.containsKey('invest_cost')) {
      context.handle(
        _investCostMeta,
        investCost.isAcceptableOrUnknown(data['invest_cost']!, _investCostMeta),
      );
    }
    if (data.containsKey('balance')) {
      context.handle(
        _balanceMeta,
        balance.isAcceptableOrUnknown(data['balance']!, _balanceMeta),
      );
    }
    if (data.containsKey('today_avg_price')) {
      context.handle(
        _todayAvgPriceMeta,
        todayAvgPrice.isAcceptableOrUnknown(
          data['today_avg_price']!,
          _todayAvgPriceMeta,
        ),
      );
    }
    if (data.containsKey('remark')) {
      context.handle(
        _remarkMeta,
        remark.isAcceptableOrUnknown(data['remark']!, _remarkMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {accountId, date};
  @override
  FactPositionDailyData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactPositionDailyData(
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}account_id'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      totalBuyQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_buy_qty'],
      ),
      totalSellQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_sell_qty'],
      ),
      holdingQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}holding_qty'],
      ),
      lastFlatDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_flat_date'],
      ),
      openAvgCost: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}open_avg_cost'],
      ),
      todayBuyAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}today_buy_amount'],
      ),
      todayBuyQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}today_buy_qty'],
      ),
      todaySellQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}today_sell_qty'],
      ),
      sellCost: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sell_cost'],
      ),
      sellProfit: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sell_profit'],
      ),
      investCost: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}invest_cost'],
      ),
      balance: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}balance'],
      ),
      todayAvgPrice: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}today_avg_price'],
      ),
      remark: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remark'],
      ),
    );
  }

  @override
  $FactPositionDailyTable createAlias(String alias) {
    return $FactPositionDailyTable(attachedDatabase, alias);
  }
}

class FactPositionDailyData extends DataClass
    implements Insertable<FactPositionDailyData> {
  final int accountId;
  final String date;
  final double? totalBuyQty;
  final double? totalSellQty;
  final double? holdingQty;
  final String? lastFlatDate;
  final double? openAvgCost;
  final double? todayBuyAmount;
  final double? todayBuyQty;
  final double? todaySellQty;
  final double? sellCost;
  final double? sellProfit;
  final double? investCost;
  final double? balance;
  final double? todayAvgPrice;
  final String? remark;
  const FactPositionDailyData({
    required this.accountId,
    required this.date,
    this.totalBuyQty,
    this.totalSellQty,
    this.holdingQty,
    this.lastFlatDate,
    this.openAvgCost,
    this.todayBuyAmount,
    this.todayBuyQty,
    this.todaySellQty,
    this.sellCost,
    this.sellProfit,
    this.investCost,
    this.balance,
    this.todayAvgPrice,
    this.remark,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['account_id'] = Variable<int>(accountId);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || totalBuyQty != null) {
      map['total_buy_qty'] = Variable<double>(totalBuyQty);
    }
    if (!nullToAbsent || totalSellQty != null) {
      map['total_sell_qty'] = Variable<double>(totalSellQty);
    }
    if (!nullToAbsent || holdingQty != null) {
      map['holding_qty'] = Variable<double>(holdingQty);
    }
    if (!nullToAbsent || lastFlatDate != null) {
      map['last_flat_date'] = Variable<String>(lastFlatDate);
    }
    if (!nullToAbsent || openAvgCost != null) {
      map['open_avg_cost'] = Variable<double>(openAvgCost);
    }
    if (!nullToAbsent || todayBuyAmount != null) {
      map['today_buy_amount'] = Variable<double>(todayBuyAmount);
    }
    if (!nullToAbsent || todayBuyQty != null) {
      map['today_buy_qty'] = Variable<double>(todayBuyQty);
    }
    if (!nullToAbsent || todaySellQty != null) {
      map['today_sell_qty'] = Variable<double>(todaySellQty);
    }
    if (!nullToAbsent || sellCost != null) {
      map['sell_cost'] = Variable<double>(sellCost);
    }
    if (!nullToAbsent || sellProfit != null) {
      map['sell_profit'] = Variable<double>(sellProfit);
    }
    if (!nullToAbsent || investCost != null) {
      map['invest_cost'] = Variable<double>(investCost);
    }
    if (!nullToAbsent || balance != null) {
      map['balance'] = Variable<double>(balance);
    }
    if (!nullToAbsent || todayAvgPrice != null) {
      map['today_avg_price'] = Variable<double>(todayAvgPrice);
    }
    if (!nullToAbsent || remark != null) {
      map['remark'] = Variable<String>(remark);
    }
    return map;
  }

  FactPositionDailyCompanion toCompanion(bool nullToAbsent) {
    return FactPositionDailyCompanion(
      accountId: Value(accountId),
      date: Value(date),
      totalBuyQty: totalBuyQty == null && nullToAbsent
          ? const Value.absent()
          : Value(totalBuyQty),
      totalSellQty: totalSellQty == null && nullToAbsent
          ? const Value.absent()
          : Value(totalSellQty),
      holdingQty: holdingQty == null && nullToAbsent
          ? const Value.absent()
          : Value(holdingQty),
      lastFlatDate: lastFlatDate == null && nullToAbsent
          ? const Value.absent()
          : Value(lastFlatDate),
      openAvgCost: openAvgCost == null && nullToAbsent
          ? const Value.absent()
          : Value(openAvgCost),
      todayBuyAmount: todayBuyAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(todayBuyAmount),
      todayBuyQty: todayBuyQty == null && nullToAbsent
          ? const Value.absent()
          : Value(todayBuyQty),
      todaySellQty: todaySellQty == null && nullToAbsent
          ? const Value.absent()
          : Value(todaySellQty),
      sellCost: sellCost == null && nullToAbsent
          ? const Value.absent()
          : Value(sellCost),
      sellProfit: sellProfit == null && nullToAbsent
          ? const Value.absent()
          : Value(sellProfit),
      investCost: investCost == null && nullToAbsent
          ? const Value.absent()
          : Value(investCost),
      balance: balance == null && nullToAbsent
          ? const Value.absent()
          : Value(balance),
      todayAvgPrice: todayAvgPrice == null && nullToAbsent
          ? const Value.absent()
          : Value(todayAvgPrice),
      remark: remark == null && nullToAbsent
          ? const Value.absent()
          : Value(remark),
    );
  }

  factory FactPositionDailyData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactPositionDailyData(
      accountId: serializer.fromJson<int>(json['accountId']),
      date: serializer.fromJson<String>(json['date']),
      totalBuyQty: serializer.fromJson<double?>(json['totalBuyQty']),
      totalSellQty: serializer.fromJson<double?>(json['totalSellQty']),
      holdingQty: serializer.fromJson<double?>(json['holdingQty']),
      lastFlatDate: serializer.fromJson<String?>(json['lastFlatDate']),
      openAvgCost: serializer.fromJson<double?>(json['openAvgCost']),
      todayBuyAmount: serializer.fromJson<double?>(json['todayBuyAmount']),
      todayBuyQty: serializer.fromJson<double?>(json['todayBuyQty']),
      todaySellQty: serializer.fromJson<double?>(json['todaySellQty']),
      sellCost: serializer.fromJson<double?>(json['sellCost']),
      sellProfit: serializer.fromJson<double?>(json['sellProfit']),
      investCost: serializer.fromJson<double?>(json['investCost']),
      balance: serializer.fromJson<double?>(json['balance']),
      todayAvgPrice: serializer.fromJson<double?>(json['todayAvgPrice']),
      remark: serializer.fromJson<String?>(json['remark']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'accountId': serializer.toJson<int>(accountId),
      'date': serializer.toJson<String>(date),
      'totalBuyQty': serializer.toJson<double?>(totalBuyQty),
      'totalSellQty': serializer.toJson<double?>(totalSellQty),
      'holdingQty': serializer.toJson<double?>(holdingQty),
      'lastFlatDate': serializer.toJson<String?>(lastFlatDate),
      'openAvgCost': serializer.toJson<double?>(openAvgCost),
      'todayBuyAmount': serializer.toJson<double?>(todayBuyAmount),
      'todayBuyQty': serializer.toJson<double?>(todayBuyQty),
      'todaySellQty': serializer.toJson<double?>(todaySellQty),
      'sellCost': serializer.toJson<double?>(sellCost),
      'sellProfit': serializer.toJson<double?>(sellProfit),
      'investCost': serializer.toJson<double?>(investCost),
      'balance': serializer.toJson<double?>(balance),
      'todayAvgPrice': serializer.toJson<double?>(todayAvgPrice),
      'remark': serializer.toJson<String?>(remark),
    };
  }

  FactPositionDailyData copyWith({
    int? accountId,
    String? date,
    Value<double?> totalBuyQty = const Value.absent(),
    Value<double?> totalSellQty = const Value.absent(),
    Value<double?> holdingQty = const Value.absent(),
    Value<String?> lastFlatDate = const Value.absent(),
    Value<double?> openAvgCost = const Value.absent(),
    Value<double?> todayBuyAmount = const Value.absent(),
    Value<double?> todayBuyQty = const Value.absent(),
    Value<double?> todaySellQty = const Value.absent(),
    Value<double?> sellCost = const Value.absent(),
    Value<double?> sellProfit = const Value.absent(),
    Value<double?> investCost = const Value.absent(),
    Value<double?> balance = const Value.absent(),
    Value<double?> todayAvgPrice = const Value.absent(),
    Value<String?> remark = const Value.absent(),
  }) => FactPositionDailyData(
    accountId: accountId ?? this.accountId,
    date: date ?? this.date,
    totalBuyQty: totalBuyQty.present ? totalBuyQty.value : this.totalBuyQty,
    totalSellQty: totalSellQty.present ? totalSellQty.value : this.totalSellQty,
    holdingQty: holdingQty.present ? holdingQty.value : this.holdingQty,
    lastFlatDate: lastFlatDate.present ? lastFlatDate.value : this.lastFlatDate,
    openAvgCost: openAvgCost.present ? openAvgCost.value : this.openAvgCost,
    todayBuyAmount: todayBuyAmount.present
        ? todayBuyAmount.value
        : this.todayBuyAmount,
    todayBuyQty: todayBuyQty.present ? todayBuyQty.value : this.todayBuyQty,
    todaySellQty: todaySellQty.present ? todaySellQty.value : this.todaySellQty,
    sellCost: sellCost.present ? sellCost.value : this.sellCost,
    sellProfit: sellProfit.present ? sellProfit.value : this.sellProfit,
    investCost: investCost.present ? investCost.value : this.investCost,
    balance: balance.present ? balance.value : this.balance,
    todayAvgPrice: todayAvgPrice.present
        ? todayAvgPrice.value
        : this.todayAvgPrice,
    remark: remark.present ? remark.value : this.remark,
  );
  FactPositionDailyData copyWithCompanion(FactPositionDailyCompanion data) {
    return FactPositionDailyData(
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      date: data.date.present ? data.date.value : this.date,
      totalBuyQty: data.totalBuyQty.present
          ? data.totalBuyQty.value
          : this.totalBuyQty,
      totalSellQty: data.totalSellQty.present
          ? data.totalSellQty.value
          : this.totalSellQty,
      holdingQty: data.holdingQty.present
          ? data.holdingQty.value
          : this.holdingQty,
      lastFlatDate: data.lastFlatDate.present
          ? data.lastFlatDate.value
          : this.lastFlatDate,
      openAvgCost: data.openAvgCost.present
          ? data.openAvgCost.value
          : this.openAvgCost,
      todayBuyAmount: data.todayBuyAmount.present
          ? data.todayBuyAmount.value
          : this.todayBuyAmount,
      todayBuyQty: data.todayBuyQty.present
          ? data.todayBuyQty.value
          : this.todayBuyQty,
      todaySellQty: data.todaySellQty.present
          ? data.todaySellQty.value
          : this.todaySellQty,
      sellCost: data.sellCost.present ? data.sellCost.value : this.sellCost,
      sellProfit: data.sellProfit.present
          ? data.sellProfit.value
          : this.sellProfit,
      investCost: data.investCost.present
          ? data.investCost.value
          : this.investCost,
      balance: data.balance.present ? data.balance.value : this.balance,
      todayAvgPrice: data.todayAvgPrice.present
          ? data.todayAvgPrice.value
          : this.todayAvgPrice,
      remark: data.remark.present ? data.remark.value : this.remark,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactPositionDailyData(')
          ..write('accountId: $accountId, ')
          ..write('date: $date, ')
          ..write('totalBuyQty: $totalBuyQty, ')
          ..write('totalSellQty: $totalSellQty, ')
          ..write('holdingQty: $holdingQty, ')
          ..write('lastFlatDate: $lastFlatDate, ')
          ..write('openAvgCost: $openAvgCost, ')
          ..write('todayBuyAmount: $todayBuyAmount, ')
          ..write('todayBuyQty: $todayBuyQty, ')
          ..write('todaySellQty: $todaySellQty, ')
          ..write('sellCost: $sellCost, ')
          ..write('sellProfit: $sellProfit, ')
          ..write('investCost: $investCost, ')
          ..write('balance: $balance, ')
          ..write('todayAvgPrice: $todayAvgPrice, ')
          ..write('remark: $remark')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    accountId,
    date,
    totalBuyQty,
    totalSellQty,
    holdingQty,
    lastFlatDate,
    openAvgCost,
    todayBuyAmount,
    todayBuyQty,
    todaySellQty,
    sellCost,
    sellProfit,
    investCost,
    balance,
    todayAvgPrice,
    remark,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactPositionDailyData &&
          other.accountId == this.accountId &&
          other.date == this.date &&
          other.totalBuyQty == this.totalBuyQty &&
          other.totalSellQty == this.totalSellQty &&
          other.holdingQty == this.holdingQty &&
          other.lastFlatDate == this.lastFlatDate &&
          other.openAvgCost == this.openAvgCost &&
          other.todayBuyAmount == this.todayBuyAmount &&
          other.todayBuyQty == this.todayBuyQty &&
          other.todaySellQty == this.todaySellQty &&
          other.sellCost == this.sellCost &&
          other.sellProfit == this.sellProfit &&
          other.investCost == this.investCost &&
          other.balance == this.balance &&
          other.todayAvgPrice == this.todayAvgPrice &&
          other.remark == this.remark);
}

class FactPositionDailyCompanion
    extends UpdateCompanion<FactPositionDailyData> {
  final Value<int> accountId;
  final Value<String> date;
  final Value<double?> totalBuyQty;
  final Value<double?> totalSellQty;
  final Value<double?> holdingQty;
  final Value<String?> lastFlatDate;
  final Value<double?> openAvgCost;
  final Value<double?> todayBuyAmount;
  final Value<double?> todayBuyQty;
  final Value<double?> todaySellQty;
  final Value<double?> sellCost;
  final Value<double?> sellProfit;
  final Value<double?> investCost;
  final Value<double?> balance;
  final Value<double?> todayAvgPrice;
  final Value<String?> remark;
  final Value<int> rowid;
  const FactPositionDailyCompanion({
    this.accountId = const Value.absent(),
    this.date = const Value.absent(),
    this.totalBuyQty = const Value.absent(),
    this.totalSellQty = const Value.absent(),
    this.holdingQty = const Value.absent(),
    this.lastFlatDate = const Value.absent(),
    this.openAvgCost = const Value.absent(),
    this.todayBuyAmount = const Value.absent(),
    this.todayBuyQty = const Value.absent(),
    this.todaySellQty = const Value.absent(),
    this.sellCost = const Value.absent(),
    this.sellProfit = const Value.absent(),
    this.investCost = const Value.absent(),
    this.balance = const Value.absent(),
    this.todayAvgPrice = const Value.absent(),
    this.remark = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FactPositionDailyCompanion.insert({
    required int accountId,
    required String date,
    this.totalBuyQty = const Value.absent(),
    this.totalSellQty = const Value.absent(),
    this.holdingQty = const Value.absent(),
    this.lastFlatDate = const Value.absent(),
    this.openAvgCost = const Value.absent(),
    this.todayBuyAmount = const Value.absent(),
    this.todayBuyQty = const Value.absent(),
    this.todaySellQty = const Value.absent(),
    this.sellCost = const Value.absent(),
    this.sellProfit = const Value.absent(),
    this.investCost = const Value.absent(),
    this.balance = const Value.absent(),
    this.todayAvgPrice = const Value.absent(),
    this.remark = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : accountId = Value(accountId),
       date = Value(date);
  static Insertable<FactPositionDailyData> custom({
    Expression<int>? accountId,
    Expression<String>? date,
    Expression<double>? totalBuyQty,
    Expression<double>? totalSellQty,
    Expression<double>? holdingQty,
    Expression<String>? lastFlatDate,
    Expression<double>? openAvgCost,
    Expression<double>? todayBuyAmount,
    Expression<double>? todayBuyQty,
    Expression<double>? todaySellQty,
    Expression<double>? sellCost,
    Expression<double>? sellProfit,
    Expression<double>? investCost,
    Expression<double>? balance,
    Expression<double>? todayAvgPrice,
    Expression<String>? remark,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (accountId != null) 'account_id': accountId,
      if (date != null) 'date': date,
      if (totalBuyQty != null) 'total_buy_qty': totalBuyQty,
      if (totalSellQty != null) 'total_sell_qty': totalSellQty,
      if (holdingQty != null) 'holding_qty': holdingQty,
      if (lastFlatDate != null) 'last_flat_date': lastFlatDate,
      if (openAvgCost != null) 'open_avg_cost': openAvgCost,
      if (todayBuyAmount != null) 'today_buy_amount': todayBuyAmount,
      if (todayBuyQty != null) 'today_buy_qty': todayBuyQty,
      if (todaySellQty != null) 'today_sell_qty': todaySellQty,
      if (sellCost != null) 'sell_cost': sellCost,
      if (sellProfit != null) 'sell_profit': sellProfit,
      if (investCost != null) 'invest_cost': investCost,
      if (balance != null) 'balance': balance,
      if (todayAvgPrice != null) 'today_avg_price': todayAvgPrice,
      if (remark != null) 'remark': remark,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FactPositionDailyCompanion copyWith({
    Value<int>? accountId,
    Value<String>? date,
    Value<double?>? totalBuyQty,
    Value<double?>? totalSellQty,
    Value<double?>? holdingQty,
    Value<String?>? lastFlatDate,
    Value<double?>? openAvgCost,
    Value<double?>? todayBuyAmount,
    Value<double?>? todayBuyQty,
    Value<double?>? todaySellQty,
    Value<double?>? sellCost,
    Value<double?>? sellProfit,
    Value<double?>? investCost,
    Value<double?>? balance,
    Value<double?>? todayAvgPrice,
    Value<String?>? remark,
    Value<int>? rowid,
  }) {
    return FactPositionDailyCompanion(
      accountId: accountId ?? this.accountId,
      date: date ?? this.date,
      totalBuyQty: totalBuyQty ?? this.totalBuyQty,
      totalSellQty: totalSellQty ?? this.totalSellQty,
      holdingQty: holdingQty ?? this.holdingQty,
      lastFlatDate: lastFlatDate ?? this.lastFlatDate,
      openAvgCost: openAvgCost ?? this.openAvgCost,
      todayBuyAmount: todayBuyAmount ?? this.todayBuyAmount,
      todayBuyQty: todayBuyQty ?? this.todayBuyQty,
      todaySellQty: todaySellQty ?? this.todaySellQty,
      sellCost: sellCost ?? this.sellCost,
      sellProfit: sellProfit ?? this.sellProfit,
      investCost: investCost ?? this.investCost,
      balance: balance ?? this.balance,
      todayAvgPrice: todayAvgPrice ?? this.todayAvgPrice,
      remark: remark ?? this.remark,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (accountId.present) {
      map['account_id'] = Variable<int>(accountId.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (totalBuyQty.present) {
      map['total_buy_qty'] = Variable<double>(totalBuyQty.value);
    }
    if (totalSellQty.present) {
      map['total_sell_qty'] = Variable<double>(totalSellQty.value);
    }
    if (holdingQty.present) {
      map['holding_qty'] = Variable<double>(holdingQty.value);
    }
    if (lastFlatDate.present) {
      map['last_flat_date'] = Variable<String>(lastFlatDate.value);
    }
    if (openAvgCost.present) {
      map['open_avg_cost'] = Variable<double>(openAvgCost.value);
    }
    if (todayBuyAmount.present) {
      map['today_buy_amount'] = Variable<double>(todayBuyAmount.value);
    }
    if (todayBuyQty.present) {
      map['today_buy_qty'] = Variable<double>(todayBuyQty.value);
    }
    if (todaySellQty.present) {
      map['today_sell_qty'] = Variable<double>(todaySellQty.value);
    }
    if (sellCost.present) {
      map['sell_cost'] = Variable<double>(sellCost.value);
    }
    if (sellProfit.present) {
      map['sell_profit'] = Variable<double>(sellProfit.value);
    }
    if (investCost.present) {
      map['invest_cost'] = Variable<double>(investCost.value);
    }
    if (balance.present) {
      map['balance'] = Variable<double>(balance.value);
    }
    if (todayAvgPrice.present) {
      map['today_avg_price'] = Variable<double>(todayAvgPrice.value);
    }
    if (remark.present) {
      map['remark'] = Variable<String>(remark.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactPositionDailyCompanion(')
          ..write('accountId: $accountId, ')
          ..write('date: $date, ')
          ..write('totalBuyQty: $totalBuyQty, ')
          ..write('totalSellQty: $totalSellQty, ')
          ..write('holdingQty: $holdingQty, ')
          ..write('lastFlatDate: $lastFlatDate, ')
          ..write('openAvgCost: $openAvgCost, ')
          ..write('todayBuyAmount: $todayBuyAmount, ')
          ..write('todayBuyQty: $todayBuyQty, ')
          ..write('todaySellQty: $todaySellQty, ')
          ..write('sellCost: $sellCost, ')
          ..write('sellProfit: $sellProfit, ')
          ..write('investCost: $investCost, ')
          ..write('balance: $balance, ')
          ..write('todayAvgPrice: $todayAvgPrice, ')
          ..write('remark: $remark, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FactAccountDailyTable extends FactAccountDaily
    with TableInfo<$FactAccountDailyTable, FactAccountDailyData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactAccountDailyTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<int> accountId = GeneratedColumn<int>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _investCostMeta = const VerificationMeta(
    'investCost',
  );
  @override
  late final GeneratedColumn<double> investCost = GeneratedColumn<double>(
    'invest_cost',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _balanceMeta = const VerificationMeta(
    'balance',
  );
  @override
  late final GeneratedColumn<double> balance = GeneratedColumn<double>(
    'balance',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _holdingQtyMeta = const VerificationMeta(
    'holdingQty',
  );
  @override
  late final GeneratedColumn<double> holdingQty = GeneratedColumn<double>(
    'holding_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profitMeta = const VerificationMeta('profit');
  @override
  late final GeneratedColumn<double> profit = GeneratedColumn<double>(
    'profit',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastStatDateMeta = const VerificationMeta(
    'lastStatDate',
  );
  @override
  late final GeneratedColumn<String> lastStatDate = GeneratedColumn<String>(
    'last_stat_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _balanceDeltaMeta = const VerificationMeta(
    'balanceDelta',
  );
  @override
  late final GeneratedColumn<double> balanceDelta = GeneratedColumn<double>(
    'balance_delta',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _investCostDeltaMeta = const VerificationMeta(
    'investCostDelta',
  );
  @override
  late final GeneratedColumn<double> investCostDelta = GeneratedColumn<double>(
    'invest_cost_delta',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profitDeltaMeta = const VerificationMeta(
    'profitDelta',
  );
  @override
  late final GeneratedColumn<double> profitDelta = GeneratedColumn<double>(
    'profit_delta',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    accountId,
    date,
    investCost,
    balance,
    holdingQty,
    profit,
    lastStatDate,
    balanceDelta,
    investCostDelta,
    profitDelta,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_account_daily';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactAccountDailyData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('invest_cost')) {
      context.handle(
        _investCostMeta,
        investCost.isAcceptableOrUnknown(data['invest_cost']!, _investCostMeta),
      );
    }
    if (data.containsKey('balance')) {
      context.handle(
        _balanceMeta,
        balance.isAcceptableOrUnknown(data['balance']!, _balanceMeta),
      );
    }
    if (data.containsKey('holding_qty')) {
      context.handle(
        _holdingQtyMeta,
        holdingQty.isAcceptableOrUnknown(data['holding_qty']!, _holdingQtyMeta),
      );
    }
    if (data.containsKey('profit')) {
      context.handle(
        _profitMeta,
        profit.isAcceptableOrUnknown(data['profit']!, _profitMeta),
      );
    }
    if (data.containsKey('last_stat_date')) {
      context.handle(
        _lastStatDateMeta,
        lastStatDate.isAcceptableOrUnknown(
          data['last_stat_date']!,
          _lastStatDateMeta,
        ),
      );
    }
    if (data.containsKey('balance_delta')) {
      context.handle(
        _balanceDeltaMeta,
        balanceDelta.isAcceptableOrUnknown(
          data['balance_delta']!,
          _balanceDeltaMeta,
        ),
      );
    }
    if (data.containsKey('invest_cost_delta')) {
      context.handle(
        _investCostDeltaMeta,
        investCostDelta.isAcceptableOrUnknown(
          data['invest_cost_delta']!,
          _investCostDeltaMeta,
        ),
      );
    }
    if (data.containsKey('profit_delta')) {
      context.handle(
        _profitDeltaMeta,
        profitDelta.isAcceptableOrUnknown(
          data['profit_delta']!,
          _profitDeltaMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {accountId, date};
  @override
  FactAccountDailyData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactAccountDailyData(
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}account_id'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      investCost: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}invest_cost'],
      ),
      balance: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}balance'],
      ),
      holdingQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}holding_qty'],
      ),
      profit: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}profit'],
      ),
      lastStatDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_stat_date'],
      ),
      balanceDelta: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}balance_delta'],
      ),
      investCostDelta: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}invest_cost_delta'],
      ),
      profitDelta: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}profit_delta'],
      ),
    );
  }

  @override
  $FactAccountDailyTable createAlias(String alias) {
    return $FactAccountDailyTable(attachedDatabase, alias);
  }
}

class FactAccountDailyData extends DataClass
    implements Insertable<FactAccountDailyData> {
  final int accountId;
  final String date;
  final double? investCost;
  final double? balance;
  final double? holdingQty;
  final double? profit;
  final String? lastStatDate;
  final double? balanceDelta;
  final double? investCostDelta;
  final double? profitDelta;
  const FactAccountDailyData({
    required this.accountId,
    required this.date,
    this.investCost,
    this.balance,
    this.holdingQty,
    this.profit,
    this.lastStatDate,
    this.balanceDelta,
    this.investCostDelta,
    this.profitDelta,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['account_id'] = Variable<int>(accountId);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || investCost != null) {
      map['invest_cost'] = Variable<double>(investCost);
    }
    if (!nullToAbsent || balance != null) {
      map['balance'] = Variable<double>(balance);
    }
    if (!nullToAbsent || holdingQty != null) {
      map['holding_qty'] = Variable<double>(holdingQty);
    }
    if (!nullToAbsent || profit != null) {
      map['profit'] = Variable<double>(profit);
    }
    if (!nullToAbsent || lastStatDate != null) {
      map['last_stat_date'] = Variable<String>(lastStatDate);
    }
    if (!nullToAbsent || balanceDelta != null) {
      map['balance_delta'] = Variable<double>(balanceDelta);
    }
    if (!nullToAbsent || investCostDelta != null) {
      map['invest_cost_delta'] = Variable<double>(investCostDelta);
    }
    if (!nullToAbsent || profitDelta != null) {
      map['profit_delta'] = Variable<double>(profitDelta);
    }
    return map;
  }

  FactAccountDailyCompanion toCompanion(bool nullToAbsent) {
    return FactAccountDailyCompanion(
      accountId: Value(accountId),
      date: Value(date),
      investCost: investCost == null && nullToAbsent
          ? const Value.absent()
          : Value(investCost),
      balance: balance == null && nullToAbsent
          ? const Value.absent()
          : Value(balance),
      holdingQty: holdingQty == null && nullToAbsent
          ? const Value.absent()
          : Value(holdingQty),
      profit: profit == null && nullToAbsent
          ? const Value.absent()
          : Value(profit),
      lastStatDate: lastStatDate == null && nullToAbsent
          ? const Value.absent()
          : Value(lastStatDate),
      balanceDelta: balanceDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(balanceDelta),
      investCostDelta: investCostDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(investCostDelta),
      profitDelta: profitDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(profitDelta),
    );
  }

  factory FactAccountDailyData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactAccountDailyData(
      accountId: serializer.fromJson<int>(json['accountId']),
      date: serializer.fromJson<String>(json['date']),
      investCost: serializer.fromJson<double?>(json['investCost']),
      balance: serializer.fromJson<double?>(json['balance']),
      holdingQty: serializer.fromJson<double?>(json['holdingQty']),
      profit: serializer.fromJson<double?>(json['profit']),
      lastStatDate: serializer.fromJson<String?>(json['lastStatDate']),
      balanceDelta: serializer.fromJson<double?>(json['balanceDelta']),
      investCostDelta: serializer.fromJson<double?>(json['investCostDelta']),
      profitDelta: serializer.fromJson<double?>(json['profitDelta']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'accountId': serializer.toJson<int>(accountId),
      'date': serializer.toJson<String>(date),
      'investCost': serializer.toJson<double?>(investCost),
      'balance': serializer.toJson<double?>(balance),
      'holdingQty': serializer.toJson<double?>(holdingQty),
      'profit': serializer.toJson<double?>(profit),
      'lastStatDate': serializer.toJson<String?>(lastStatDate),
      'balanceDelta': serializer.toJson<double?>(balanceDelta),
      'investCostDelta': serializer.toJson<double?>(investCostDelta),
      'profitDelta': serializer.toJson<double?>(profitDelta),
    };
  }

  FactAccountDailyData copyWith({
    int? accountId,
    String? date,
    Value<double?> investCost = const Value.absent(),
    Value<double?> balance = const Value.absent(),
    Value<double?> holdingQty = const Value.absent(),
    Value<double?> profit = const Value.absent(),
    Value<String?> lastStatDate = const Value.absent(),
    Value<double?> balanceDelta = const Value.absent(),
    Value<double?> investCostDelta = const Value.absent(),
    Value<double?> profitDelta = const Value.absent(),
  }) => FactAccountDailyData(
    accountId: accountId ?? this.accountId,
    date: date ?? this.date,
    investCost: investCost.present ? investCost.value : this.investCost,
    balance: balance.present ? balance.value : this.balance,
    holdingQty: holdingQty.present ? holdingQty.value : this.holdingQty,
    profit: profit.present ? profit.value : this.profit,
    lastStatDate: lastStatDate.present ? lastStatDate.value : this.lastStatDate,
    balanceDelta: balanceDelta.present ? balanceDelta.value : this.balanceDelta,
    investCostDelta: investCostDelta.present
        ? investCostDelta.value
        : this.investCostDelta,
    profitDelta: profitDelta.present ? profitDelta.value : this.profitDelta,
  );
  FactAccountDailyData copyWithCompanion(FactAccountDailyCompanion data) {
    return FactAccountDailyData(
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      date: data.date.present ? data.date.value : this.date,
      investCost: data.investCost.present
          ? data.investCost.value
          : this.investCost,
      balance: data.balance.present ? data.balance.value : this.balance,
      holdingQty: data.holdingQty.present
          ? data.holdingQty.value
          : this.holdingQty,
      profit: data.profit.present ? data.profit.value : this.profit,
      lastStatDate: data.lastStatDate.present
          ? data.lastStatDate.value
          : this.lastStatDate,
      balanceDelta: data.balanceDelta.present
          ? data.balanceDelta.value
          : this.balanceDelta,
      investCostDelta: data.investCostDelta.present
          ? data.investCostDelta.value
          : this.investCostDelta,
      profitDelta: data.profitDelta.present
          ? data.profitDelta.value
          : this.profitDelta,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactAccountDailyData(')
          ..write('accountId: $accountId, ')
          ..write('date: $date, ')
          ..write('investCost: $investCost, ')
          ..write('balance: $balance, ')
          ..write('holdingQty: $holdingQty, ')
          ..write('profit: $profit, ')
          ..write('lastStatDate: $lastStatDate, ')
          ..write('balanceDelta: $balanceDelta, ')
          ..write('investCostDelta: $investCostDelta, ')
          ..write('profitDelta: $profitDelta')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    accountId,
    date,
    investCost,
    balance,
    holdingQty,
    profit,
    lastStatDate,
    balanceDelta,
    investCostDelta,
    profitDelta,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactAccountDailyData &&
          other.accountId == this.accountId &&
          other.date == this.date &&
          other.investCost == this.investCost &&
          other.balance == this.balance &&
          other.holdingQty == this.holdingQty &&
          other.profit == this.profit &&
          other.lastStatDate == this.lastStatDate &&
          other.balanceDelta == this.balanceDelta &&
          other.investCostDelta == this.investCostDelta &&
          other.profitDelta == this.profitDelta);
}

class FactAccountDailyCompanion extends UpdateCompanion<FactAccountDailyData> {
  final Value<int> accountId;
  final Value<String> date;
  final Value<double?> investCost;
  final Value<double?> balance;
  final Value<double?> holdingQty;
  final Value<double?> profit;
  final Value<String?> lastStatDate;
  final Value<double?> balanceDelta;
  final Value<double?> investCostDelta;
  final Value<double?> profitDelta;
  final Value<int> rowid;
  const FactAccountDailyCompanion({
    this.accountId = const Value.absent(),
    this.date = const Value.absent(),
    this.investCost = const Value.absent(),
    this.balance = const Value.absent(),
    this.holdingQty = const Value.absent(),
    this.profit = const Value.absent(),
    this.lastStatDate = const Value.absent(),
    this.balanceDelta = const Value.absent(),
    this.investCostDelta = const Value.absent(),
    this.profitDelta = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FactAccountDailyCompanion.insert({
    required int accountId,
    required String date,
    this.investCost = const Value.absent(),
    this.balance = const Value.absent(),
    this.holdingQty = const Value.absent(),
    this.profit = const Value.absent(),
    this.lastStatDate = const Value.absent(),
    this.balanceDelta = const Value.absent(),
    this.investCostDelta = const Value.absent(),
    this.profitDelta = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : accountId = Value(accountId),
       date = Value(date);
  static Insertable<FactAccountDailyData> custom({
    Expression<int>? accountId,
    Expression<String>? date,
    Expression<double>? investCost,
    Expression<double>? balance,
    Expression<double>? holdingQty,
    Expression<double>? profit,
    Expression<String>? lastStatDate,
    Expression<double>? balanceDelta,
    Expression<double>? investCostDelta,
    Expression<double>? profitDelta,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (accountId != null) 'account_id': accountId,
      if (date != null) 'date': date,
      if (investCost != null) 'invest_cost': investCost,
      if (balance != null) 'balance': balance,
      if (holdingQty != null) 'holding_qty': holdingQty,
      if (profit != null) 'profit': profit,
      if (lastStatDate != null) 'last_stat_date': lastStatDate,
      if (balanceDelta != null) 'balance_delta': balanceDelta,
      if (investCostDelta != null) 'invest_cost_delta': investCostDelta,
      if (profitDelta != null) 'profit_delta': profitDelta,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FactAccountDailyCompanion copyWith({
    Value<int>? accountId,
    Value<String>? date,
    Value<double?>? investCost,
    Value<double?>? balance,
    Value<double?>? holdingQty,
    Value<double?>? profit,
    Value<String?>? lastStatDate,
    Value<double?>? balanceDelta,
    Value<double?>? investCostDelta,
    Value<double?>? profitDelta,
    Value<int>? rowid,
  }) {
    return FactAccountDailyCompanion(
      accountId: accountId ?? this.accountId,
      date: date ?? this.date,
      investCost: investCost ?? this.investCost,
      balance: balance ?? this.balance,
      holdingQty: holdingQty ?? this.holdingQty,
      profit: profit ?? this.profit,
      lastStatDate: lastStatDate ?? this.lastStatDate,
      balanceDelta: balanceDelta ?? this.balanceDelta,
      investCostDelta: investCostDelta ?? this.investCostDelta,
      profitDelta: profitDelta ?? this.profitDelta,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (accountId.present) {
      map['account_id'] = Variable<int>(accountId.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (investCost.present) {
      map['invest_cost'] = Variable<double>(investCost.value);
    }
    if (balance.present) {
      map['balance'] = Variable<double>(balance.value);
    }
    if (holdingQty.present) {
      map['holding_qty'] = Variable<double>(holdingQty.value);
    }
    if (profit.present) {
      map['profit'] = Variable<double>(profit.value);
    }
    if (lastStatDate.present) {
      map['last_stat_date'] = Variable<String>(lastStatDate.value);
    }
    if (balanceDelta.present) {
      map['balance_delta'] = Variable<double>(balanceDelta.value);
    }
    if (investCostDelta.present) {
      map['invest_cost_delta'] = Variable<double>(investCostDelta.value);
    }
    if (profitDelta.present) {
      map['profit_delta'] = Variable<double>(profitDelta.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactAccountDailyCompanion(')
          ..write('accountId: $accountId, ')
          ..write('date: $date, ')
          ..write('investCost: $investCost, ')
          ..write('balance: $balance, ')
          ..write('holdingQty: $holdingQty, ')
          ..write('profit: $profit, ')
          ..write('lastStatDate: $lastStatDate, ')
          ..write('balanceDelta: $balanceDelta, ')
          ..write('investCostDelta: $investCostDelta, ')
          ..write('profitDelta: $profitDelta, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FactIndicatorDailyTable extends FactIndicatorDaily
    with TableInfo<$FactIndicatorDailyTable, FactIndicatorDailyData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactIndicatorDailyTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _closeQfqMeta = const VerificationMeta(
    'closeQfq',
  );
  @override
  late final GeneratedColumn<double> closeQfq = GeneratedColumn<double>(
    'close_qfq',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maShortMeta = const VerificationMeta(
    'maShort',
  );
  @override
  late final GeneratedColumn<double> maShort = GeneratedColumn<double>(
    'ma_short',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maLongMeta = const VerificationMeta('maLong');
  @override
  late final GeneratedColumn<double> maLong = GeneratedColumn<double>(
    'ma_long',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _volatilityMeta = const VerificationMeta(
    'volatility',
  );
  @override
  late final GeneratedColumn<double> volatility = GeneratedColumn<double>(
    'volatility',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _macdMeta = const VerificationMeta('macd');
  @override
  late final GeneratedColumn<double> macd = GeneratedColumn<double>(
    'macd',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _macdPctMeta = const VerificationMeta(
    'macdPct',
  );
  @override
  late final GeneratedColumn<double> macdPct = GeneratedColumn<double>(
    'macd_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _calcVersionMeta = const VerificationMeta(
    'calcVersion',
  );
  @override
  late final GeneratedColumn<String> calcVersion = GeneratedColumn<String>(
    'calc_version',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    code,
    date,
    closeQfq,
    maShort,
    maLong,
    volatility,
    macd,
    macdPct,
    payloadJson,
    calcVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_indicator_daily';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactIndicatorDailyData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('close_qfq')) {
      context.handle(
        _closeQfqMeta,
        closeQfq.isAcceptableOrUnknown(data['close_qfq']!, _closeQfqMeta),
      );
    } else if (isInserting) {
      context.missing(_closeQfqMeta);
    }
    if (data.containsKey('ma_short')) {
      context.handle(
        _maShortMeta,
        maShort.isAcceptableOrUnknown(data['ma_short']!, _maShortMeta),
      );
    }
    if (data.containsKey('ma_long')) {
      context.handle(
        _maLongMeta,
        maLong.isAcceptableOrUnknown(data['ma_long']!, _maLongMeta),
      );
    }
    if (data.containsKey('volatility')) {
      context.handle(
        _volatilityMeta,
        volatility.isAcceptableOrUnknown(data['volatility']!, _volatilityMeta),
      );
    }
    if (data.containsKey('macd')) {
      context.handle(
        _macdMeta,
        macd.isAcceptableOrUnknown(data['macd']!, _macdMeta),
      );
    }
    if (data.containsKey('macd_pct')) {
      context.handle(
        _macdPctMeta,
        macdPct.isAcceptableOrUnknown(data['macd_pct']!, _macdPctMeta),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    }
    if (data.containsKey('calc_version')) {
      context.handle(
        _calcVersionMeta,
        calcVersion.isAcceptableOrUnknown(
          data['calc_version']!,
          _calcVersionMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code, date};
  @override
  FactIndicatorDailyData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactIndicatorDailyData(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      closeQfq: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}close_qfq'],
      )!,
      maShort: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}ma_short'],
      ),
      maLong: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}ma_long'],
      ),
      volatility: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}volatility'],
      ),
      macd: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}macd'],
      ),
      macdPct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}macd_pct'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      ),
      calcVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}calc_version'],
      ),
    );
  }

  @override
  $FactIndicatorDailyTable createAlias(String alias) {
    return $FactIndicatorDailyTable(attachedDatabase, alias);
  }
}

class FactIndicatorDailyData extends DataClass
    implements Insertable<FactIndicatorDailyData> {
  final String code;
  final String date;
  final double closeQfq;
  final double? maShort;
  final double? maLong;
  final double? volatility;
  final double? macd;
  final double? macdPct;
  final String? payloadJson;
  final String? calcVersion;
  const FactIndicatorDailyData({
    required this.code,
    required this.date,
    required this.closeQfq,
    this.maShort,
    this.maLong,
    this.volatility,
    this.macd,
    this.macdPct,
    this.payloadJson,
    this.calcVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    map['date'] = Variable<String>(date);
    map['close_qfq'] = Variable<double>(closeQfq);
    if (!nullToAbsent || maShort != null) {
      map['ma_short'] = Variable<double>(maShort);
    }
    if (!nullToAbsent || maLong != null) {
      map['ma_long'] = Variable<double>(maLong);
    }
    if (!nullToAbsent || volatility != null) {
      map['volatility'] = Variable<double>(volatility);
    }
    if (!nullToAbsent || macd != null) {
      map['macd'] = Variable<double>(macd);
    }
    if (!nullToAbsent || macdPct != null) {
      map['macd_pct'] = Variable<double>(macdPct);
    }
    if (!nullToAbsent || payloadJson != null) {
      map['payload_json'] = Variable<String>(payloadJson);
    }
    if (!nullToAbsent || calcVersion != null) {
      map['calc_version'] = Variable<String>(calcVersion);
    }
    return map;
  }

  FactIndicatorDailyCompanion toCompanion(bool nullToAbsent) {
    return FactIndicatorDailyCompanion(
      code: Value(code),
      date: Value(date),
      closeQfq: Value(closeQfq),
      maShort: maShort == null && nullToAbsent
          ? const Value.absent()
          : Value(maShort),
      maLong: maLong == null && nullToAbsent
          ? const Value.absent()
          : Value(maLong),
      volatility: volatility == null && nullToAbsent
          ? const Value.absent()
          : Value(volatility),
      macd: macd == null && nullToAbsent ? const Value.absent() : Value(macd),
      macdPct: macdPct == null && nullToAbsent
          ? const Value.absent()
          : Value(macdPct),
      payloadJson: payloadJson == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadJson),
      calcVersion: calcVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(calcVersion),
    );
  }

  factory FactIndicatorDailyData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactIndicatorDailyData(
      code: serializer.fromJson<String>(json['code']),
      date: serializer.fromJson<String>(json['date']),
      closeQfq: serializer.fromJson<double>(json['closeQfq']),
      maShort: serializer.fromJson<double?>(json['maShort']),
      maLong: serializer.fromJson<double?>(json['maLong']),
      volatility: serializer.fromJson<double?>(json['volatility']),
      macd: serializer.fromJson<double?>(json['macd']),
      macdPct: serializer.fromJson<double?>(json['macdPct']),
      payloadJson: serializer.fromJson<String?>(json['payloadJson']),
      calcVersion: serializer.fromJson<String?>(json['calcVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'date': serializer.toJson<String>(date),
      'closeQfq': serializer.toJson<double>(closeQfq),
      'maShort': serializer.toJson<double?>(maShort),
      'maLong': serializer.toJson<double?>(maLong),
      'volatility': serializer.toJson<double?>(volatility),
      'macd': serializer.toJson<double?>(macd),
      'macdPct': serializer.toJson<double?>(macdPct),
      'payloadJson': serializer.toJson<String?>(payloadJson),
      'calcVersion': serializer.toJson<String?>(calcVersion),
    };
  }

  FactIndicatorDailyData copyWith({
    String? code,
    String? date,
    double? closeQfq,
    Value<double?> maShort = const Value.absent(),
    Value<double?> maLong = const Value.absent(),
    Value<double?> volatility = const Value.absent(),
    Value<double?> macd = const Value.absent(),
    Value<double?> macdPct = const Value.absent(),
    Value<String?> payloadJson = const Value.absent(),
    Value<String?> calcVersion = const Value.absent(),
  }) => FactIndicatorDailyData(
    code: code ?? this.code,
    date: date ?? this.date,
    closeQfq: closeQfq ?? this.closeQfq,
    maShort: maShort.present ? maShort.value : this.maShort,
    maLong: maLong.present ? maLong.value : this.maLong,
    volatility: volatility.present ? volatility.value : this.volatility,
    macd: macd.present ? macd.value : this.macd,
    macdPct: macdPct.present ? macdPct.value : this.macdPct,
    payloadJson: payloadJson.present ? payloadJson.value : this.payloadJson,
    calcVersion: calcVersion.present ? calcVersion.value : this.calcVersion,
  );
  FactIndicatorDailyData copyWithCompanion(FactIndicatorDailyCompanion data) {
    return FactIndicatorDailyData(
      code: data.code.present ? data.code.value : this.code,
      date: data.date.present ? data.date.value : this.date,
      closeQfq: data.closeQfq.present ? data.closeQfq.value : this.closeQfq,
      maShort: data.maShort.present ? data.maShort.value : this.maShort,
      maLong: data.maLong.present ? data.maLong.value : this.maLong,
      volatility: data.volatility.present
          ? data.volatility.value
          : this.volatility,
      macd: data.macd.present ? data.macd.value : this.macd,
      macdPct: data.macdPct.present ? data.macdPct.value : this.macdPct,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      calcVersion: data.calcVersion.present
          ? data.calcVersion.value
          : this.calcVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactIndicatorDailyData(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('closeQfq: $closeQfq, ')
          ..write('maShort: $maShort, ')
          ..write('maLong: $maLong, ')
          ..write('volatility: $volatility, ')
          ..write('macd: $macd, ')
          ..write('macdPct: $macdPct, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('calcVersion: $calcVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    code,
    date,
    closeQfq,
    maShort,
    maLong,
    volatility,
    macd,
    macdPct,
    payloadJson,
    calcVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactIndicatorDailyData &&
          other.code == this.code &&
          other.date == this.date &&
          other.closeQfq == this.closeQfq &&
          other.maShort == this.maShort &&
          other.maLong == this.maLong &&
          other.volatility == this.volatility &&
          other.macd == this.macd &&
          other.macdPct == this.macdPct &&
          other.payloadJson == this.payloadJson &&
          other.calcVersion == this.calcVersion);
}

class FactIndicatorDailyCompanion
    extends UpdateCompanion<FactIndicatorDailyData> {
  final Value<String> code;
  final Value<String> date;
  final Value<double> closeQfq;
  final Value<double?> maShort;
  final Value<double?> maLong;
  final Value<double?> volatility;
  final Value<double?> macd;
  final Value<double?> macdPct;
  final Value<String?> payloadJson;
  final Value<String?> calcVersion;
  final Value<int> rowid;
  const FactIndicatorDailyCompanion({
    this.code = const Value.absent(),
    this.date = const Value.absent(),
    this.closeQfq = const Value.absent(),
    this.maShort = const Value.absent(),
    this.maLong = const Value.absent(),
    this.volatility = const Value.absent(),
    this.macd = const Value.absent(),
    this.macdPct = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.calcVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FactIndicatorDailyCompanion.insert({
    required String code,
    required String date,
    required double closeQfq,
    this.maShort = const Value.absent(),
    this.maLong = const Value.absent(),
    this.volatility = const Value.absent(),
    this.macd = const Value.absent(),
    this.macdPct = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.calcVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       date = Value(date),
       closeQfq = Value(closeQfq);
  static Insertable<FactIndicatorDailyData> custom({
    Expression<String>? code,
    Expression<String>? date,
    Expression<double>? closeQfq,
    Expression<double>? maShort,
    Expression<double>? maLong,
    Expression<double>? volatility,
    Expression<double>? macd,
    Expression<double>? macdPct,
    Expression<String>? payloadJson,
    Expression<String>? calcVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (date != null) 'date': date,
      if (closeQfq != null) 'close_qfq': closeQfq,
      if (maShort != null) 'ma_short': maShort,
      if (maLong != null) 'ma_long': maLong,
      if (volatility != null) 'volatility': volatility,
      if (macd != null) 'macd': macd,
      if (macdPct != null) 'macd_pct': macdPct,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (calcVersion != null) 'calc_version': calcVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FactIndicatorDailyCompanion copyWith({
    Value<String>? code,
    Value<String>? date,
    Value<double>? closeQfq,
    Value<double?>? maShort,
    Value<double?>? maLong,
    Value<double?>? volatility,
    Value<double?>? macd,
    Value<double?>? macdPct,
    Value<String?>? payloadJson,
    Value<String?>? calcVersion,
    Value<int>? rowid,
  }) {
    return FactIndicatorDailyCompanion(
      code: code ?? this.code,
      date: date ?? this.date,
      closeQfq: closeQfq ?? this.closeQfq,
      maShort: maShort ?? this.maShort,
      maLong: maLong ?? this.maLong,
      volatility: volatility ?? this.volatility,
      macd: macd ?? this.macd,
      macdPct: macdPct ?? this.macdPct,
      payloadJson: payloadJson ?? this.payloadJson,
      calcVersion: calcVersion ?? this.calcVersion,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (closeQfq.present) {
      map['close_qfq'] = Variable<double>(closeQfq.value);
    }
    if (maShort.present) {
      map['ma_short'] = Variable<double>(maShort.value);
    }
    if (maLong.present) {
      map['ma_long'] = Variable<double>(maLong.value);
    }
    if (volatility.present) {
      map['volatility'] = Variable<double>(volatility.value);
    }
    if (macd.present) {
      map['macd'] = Variable<double>(macd.value);
    }
    if (macdPct.present) {
      map['macd_pct'] = Variable<double>(macdPct.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (calcVersion.present) {
      map['calc_version'] = Variable<String>(calcVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactIndicatorDailyCompanion(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('closeQfq: $closeQfq, ')
          ..write('maShort: $maShort, ')
          ..write('maLong: $maLong, ')
          ..write('volatility: $volatility, ')
          ..write('macd: $macd, ')
          ..write('macdPct: $macdPct, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('calcVersion: $calcVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FactThresholdDailyTable extends FactThresholdDaily
    with TableInfo<$FactThresholdDailyTable, FactThresholdDailyData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactThresholdDailyTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _undervalueRatioMeta = const VerificationMeta(
    'undervalueRatio',
  );
  @override
  late final GeneratedColumn<double> undervalueRatio = GeneratedColumn<double>(
    'undervalue_ratio',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _priceAdjUndervalueMeta =
      const VerificationMeta('priceAdjUndervalue');
  @override
  late final GeneratedColumn<double> priceAdjUndervalue =
      GeneratedColumn<double>(
        'price_adj_undervalue',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _stopLossThresholdMeta = const VerificationMeta(
    'stopLossThreshold',
  );
  @override
  late final GeneratedColumn<double> stopLossThreshold =
      GeneratedColumn<double>(
        'stop_loss_threshold',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _takeProfitThresholdMeta =
      const VerificationMeta('takeProfitThreshold');
  @override
  late final GeneratedColumn<double> takeProfitThreshold =
      GeneratedColumn<double>(
        'take_profit_threshold',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _baseProfitDiffThresholdMeta =
      const VerificationMeta('baseProfitDiffThreshold');
  @override
  late final GeneratedColumn<double> baseProfitDiffThreshold =
      GeneratedColumn<double>(
        'base_profit_diff_threshold',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _takeProfitProfitDiffThresholdMeta =
      const VerificationMeta('takeProfitProfitDiffThreshold');
  @override
  late final GeneratedColumn<double> takeProfitProfitDiffThreshold =
      GeneratedColumn<double>(
        'take_profit_profit_diff_threshold',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _reduceThresholdMeta = const VerificationMeta(
    'reduceThreshold',
  );
  @override
  late final GeneratedColumn<double> reduceThreshold = GeneratedColumn<double>(
    'reduce_threshold',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _buildBasePriceThresholdMeta =
      const VerificationMeta('buildBasePriceThreshold');
  @override
  late final GeneratedColumn<double> buildBasePriceThreshold =
      GeneratedColumn<double>(
        'build_base_price_threshold',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    code,
    date,
    undervalueRatio,
    priceAdjUndervalue,
    stopLossThreshold,
    takeProfitThreshold,
    baseProfitDiffThreshold,
    takeProfitProfitDiffThreshold,
    reduceThreshold,
    buildBasePriceThreshold,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_threshold_daily';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactThresholdDailyData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('undervalue_ratio')) {
      context.handle(
        _undervalueRatioMeta,
        undervalueRatio.isAcceptableOrUnknown(
          data['undervalue_ratio']!,
          _undervalueRatioMeta,
        ),
      );
    }
    if (data.containsKey('price_adj_undervalue')) {
      context.handle(
        _priceAdjUndervalueMeta,
        priceAdjUndervalue.isAcceptableOrUnknown(
          data['price_adj_undervalue']!,
          _priceAdjUndervalueMeta,
        ),
      );
    }
    if (data.containsKey('stop_loss_threshold')) {
      context.handle(
        _stopLossThresholdMeta,
        stopLossThreshold.isAcceptableOrUnknown(
          data['stop_loss_threshold']!,
          _stopLossThresholdMeta,
        ),
      );
    }
    if (data.containsKey('take_profit_threshold')) {
      context.handle(
        _takeProfitThresholdMeta,
        takeProfitThreshold.isAcceptableOrUnknown(
          data['take_profit_threshold']!,
          _takeProfitThresholdMeta,
        ),
      );
    }
    if (data.containsKey('base_profit_diff_threshold')) {
      context.handle(
        _baseProfitDiffThresholdMeta,
        baseProfitDiffThreshold.isAcceptableOrUnknown(
          data['base_profit_diff_threshold']!,
          _baseProfitDiffThresholdMeta,
        ),
      );
    }
    if (data.containsKey('take_profit_profit_diff_threshold')) {
      context.handle(
        _takeProfitProfitDiffThresholdMeta,
        takeProfitProfitDiffThreshold.isAcceptableOrUnknown(
          data['take_profit_profit_diff_threshold']!,
          _takeProfitProfitDiffThresholdMeta,
        ),
      );
    }
    if (data.containsKey('reduce_threshold')) {
      context.handle(
        _reduceThresholdMeta,
        reduceThreshold.isAcceptableOrUnknown(
          data['reduce_threshold']!,
          _reduceThresholdMeta,
        ),
      );
    }
    if (data.containsKey('build_base_price_threshold')) {
      context.handle(
        _buildBasePriceThresholdMeta,
        buildBasePriceThreshold.isAcceptableOrUnknown(
          data['build_base_price_threshold']!,
          _buildBasePriceThresholdMeta,
        ),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code, date};
  @override
  FactThresholdDailyData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactThresholdDailyData(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      undervalueRatio: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}undervalue_ratio'],
      ),
      priceAdjUndervalue: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}price_adj_undervalue'],
      ),
      stopLossThreshold: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}stop_loss_threshold'],
      ),
      takeProfitThreshold: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}take_profit_threshold'],
      ),
      baseProfitDiffThreshold: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}base_profit_diff_threshold'],
      ),
      takeProfitProfitDiffThreshold: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}take_profit_profit_diff_threshold'],
      ),
      reduceThreshold: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}reduce_threshold'],
      ),
      buildBasePriceThreshold: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}build_base_price_threshold'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      ),
    );
  }

  @override
  $FactThresholdDailyTable createAlias(String alias) {
    return $FactThresholdDailyTable(attachedDatabase, alias);
  }
}

class FactThresholdDailyData extends DataClass
    implements Insertable<FactThresholdDailyData> {
  final String code;
  final String date;
  final double? undervalueRatio;
  final double? priceAdjUndervalue;
  final double? stopLossThreshold;
  final double? takeProfitThreshold;
  final double? baseProfitDiffThreshold;
  final double? takeProfitProfitDiffThreshold;
  final double? reduceThreshold;
  final double? buildBasePriceThreshold;
  final String? payloadJson;
  const FactThresholdDailyData({
    required this.code,
    required this.date,
    this.undervalueRatio,
    this.priceAdjUndervalue,
    this.stopLossThreshold,
    this.takeProfitThreshold,
    this.baseProfitDiffThreshold,
    this.takeProfitProfitDiffThreshold,
    this.reduceThreshold,
    this.buildBasePriceThreshold,
    this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || undervalueRatio != null) {
      map['undervalue_ratio'] = Variable<double>(undervalueRatio);
    }
    if (!nullToAbsent || priceAdjUndervalue != null) {
      map['price_adj_undervalue'] = Variable<double>(priceAdjUndervalue);
    }
    if (!nullToAbsent || stopLossThreshold != null) {
      map['stop_loss_threshold'] = Variable<double>(stopLossThreshold);
    }
    if (!nullToAbsent || takeProfitThreshold != null) {
      map['take_profit_threshold'] = Variable<double>(takeProfitThreshold);
    }
    if (!nullToAbsent || baseProfitDiffThreshold != null) {
      map['base_profit_diff_threshold'] = Variable<double>(
        baseProfitDiffThreshold,
      );
    }
    if (!nullToAbsent || takeProfitProfitDiffThreshold != null) {
      map['take_profit_profit_diff_threshold'] = Variable<double>(
        takeProfitProfitDiffThreshold,
      );
    }
    if (!nullToAbsent || reduceThreshold != null) {
      map['reduce_threshold'] = Variable<double>(reduceThreshold);
    }
    if (!nullToAbsent || buildBasePriceThreshold != null) {
      map['build_base_price_threshold'] = Variable<double>(
        buildBasePriceThreshold,
      );
    }
    if (!nullToAbsent || payloadJson != null) {
      map['payload_json'] = Variable<String>(payloadJson);
    }
    return map;
  }

  FactThresholdDailyCompanion toCompanion(bool nullToAbsent) {
    return FactThresholdDailyCompanion(
      code: Value(code),
      date: Value(date),
      undervalueRatio: undervalueRatio == null && nullToAbsent
          ? const Value.absent()
          : Value(undervalueRatio),
      priceAdjUndervalue: priceAdjUndervalue == null && nullToAbsent
          ? const Value.absent()
          : Value(priceAdjUndervalue),
      stopLossThreshold: stopLossThreshold == null && nullToAbsent
          ? const Value.absent()
          : Value(stopLossThreshold),
      takeProfitThreshold: takeProfitThreshold == null && nullToAbsent
          ? const Value.absent()
          : Value(takeProfitThreshold),
      baseProfitDiffThreshold: baseProfitDiffThreshold == null && nullToAbsent
          ? const Value.absent()
          : Value(baseProfitDiffThreshold),
      takeProfitProfitDiffThreshold:
          takeProfitProfitDiffThreshold == null && nullToAbsent
          ? const Value.absent()
          : Value(takeProfitProfitDiffThreshold),
      reduceThreshold: reduceThreshold == null && nullToAbsent
          ? const Value.absent()
          : Value(reduceThreshold),
      buildBasePriceThreshold: buildBasePriceThreshold == null && nullToAbsent
          ? const Value.absent()
          : Value(buildBasePriceThreshold),
      payloadJson: payloadJson == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadJson),
    );
  }

  factory FactThresholdDailyData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactThresholdDailyData(
      code: serializer.fromJson<String>(json['code']),
      date: serializer.fromJson<String>(json['date']),
      undervalueRatio: serializer.fromJson<double?>(json['undervalueRatio']),
      priceAdjUndervalue: serializer.fromJson<double?>(
        json['priceAdjUndervalue'],
      ),
      stopLossThreshold: serializer.fromJson<double?>(
        json['stopLossThreshold'],
      ),
      takeProfitThreshold: serializer.fromJson<double?>(
        json['takeProfitThreshold'],
      ),
      baseProfitDiffThreshold: serializer.fromJson<double?>(
        json['baseProfitDiffThreshold'],
      ),
      takeProfitProfitDiffThreshold: serializer.fromJson<double?>(
        json['takeProfitProfitDiffThreshold'],
      ),
      reduceThreshold: serializer.fromJson<double?>(json['reduceThreshold']),
      buildBasePriceThreshold: serializer.fromJson<double?>(
        json['buildBasePriceThreshold'],
      ),
      payloadJson: serializer.fromJson<String?>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'date': serializer.toJson<String>(date),
      'undervalueRatio': serializer.toJson<double?>(undervalueRatio),
      'priceAdjUndervalue': serializer.toJson<double?>(priceAdjUndervalue),
      'stopLossThreshold': serializer.toJson<double?>(stopLossThreshold),
      'takeProfitThreshold': serializer.toJson<double?>(takeProfitThreshold),
      'baseProfitDiffThreshold': serializer.toJson<double?>(
        baseProfitDiffThreshold,
      ),
      'takeProfitProfitDiffThreshold': serializer.toJson<double?>(
        takeProfitProfitDiffThreshold,
      ),
      'reduceThreshold': serializer.toJson<double?>(reduceThreshold),
      'buildBasePriceThreshold': serializer.toJson<double?>(
        buildBasePriceThreshold,
      ),
      'payloadJson': serializer.toJson<String?>(payloadJson),
    };
  }

  FactThresholdDailyData copyWith({
    String? code,
    String? date,
    Value<double?> undervalueRatio = const Value.absent(),
    Value<double?> priceAdjUndervalue = const Value.absent(),
    Value<double?> stopLossThreshold = const Value.absent(),
    Value<double?> takeProfitThreshold = const Value.absent(),
    Value<double?> baseProfitDiffThreshold = const Value.absent(),
    Value<double?> takeProfitProfitDiffThreshold = const Value.absent(),
    Value<double?> reduceThreshold = const Value.absent(),
    Value<double?> buildBasePriceThreshold = const Value.absent(),
    Value<String?> payloadJson = const Value.absent(),
  }) => FactThresholdDailyData(
    code: code ?? this.code,
    date: date ?? this.date,
    undervalueRatio: undervalueRatio.present
        ? undervalueRatio.value
        : this.undervalueRatio,
    priceAdjUndervalue: priceAdjUndervalue.present
        ? priceAdjUndervalue.value
        : this.priceAdjUndervalue,
    stopLossThreshold: stopLossThreshold.present
        ? stopLossThreshold.value
        : this.stopLossThreshold,
    takeProfitThreshold: takeProfitThreshold.present
        ? takeProfitThreshold.value
        : this.takeProfitThreshold,
    baseProfitDiffThreshold: baseProfitDiffThreshold.present
        ? baseProfitDiffThreshold.value
        : this.baseProfitDiffThreshold,
    takeProfitProfitDiffThreshold: takeProfitProfitDiffThreshold.present
        ? takeProfitProfitDiffThreshold.value
        : this.takeProfitProfitDiffThreshold,
    reduceThreshold: reduceThreshold.present
        ? reduceThreshold.value
        : this.reduceThreshold,
    buildBasePriceThreshold: buildBasePriceThreshold.present
        ? buildBasePriceThreshold.value
        : this.buildBasePriceThreshold,
    payloadJson: payloadJson.present ? payloadJson.value : this.payloadJson,
  );
  FactThresholdDailyData copyWithCompanion(FactThresholdDailyCompanion data) {
    return FactThresholdDailyData(
      code: data.code.present ? data.code.value : this.code,
      date: data.date.present ? data.date.value : this.date,
      undervalueRatio: data.undervalueRatio.present
          ? data.undervalueRatio.value
          : this.undervalueRatio,
      priceAdjUndervalue: data.priceAdjUndervalue.present
          ? data.priceAdjUndervalue.value
          : this.priceAdjUndervalue,
      stopLossThreshold: data.stopLossThreshold.present
          ? data.stopLossThreshold.value
          : this.stopLossThreshold,
      takeProfitThreshold: data.takeProfitThreshold.present
          ? data.takeProfitThreshold.value
          : this.takeProfitThreshold,
      baseProfitDiffThreshold: data.baseProfitDiffThreshold.present
          ? data.baseProfitDiffThreshold.value
          : this.baseProfitDiffThreshold,
      takeProfitProfitDiffThreshold: data.takeProfitProfitDiffThreshold.present
          ? data.takeProfitProfitDiffThreshold.value
          : this.takeProfitProfitDiffThreshold,
      reduceThreshold: data.reduceThreshold.present
          ? data.reduceThreshold.value
          : this.reduceThreshold,
      buildBasePriceThreshold: data.buildBasePriceThreshold.present
          ? data.buildBasePriceThreshold.value
          : this.buildBasePriceThreshold,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactThresholdDailyData(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('undervalueRatio: $undervalueRatio, ')
          ..write('priceAdjUndervalue: $priceAdjUndervalue, ')
          ..write('stopLossThreshold: $stopLossThreshold, ')
          ..write('takeProfitThreshold: $takeProfitThreshold, ')
          ..write('baseProfitDiffThreshold: $baseProfitDiffThreshold, ')
          ..write(
            'takeProfitProfitDiffThreshold: $takeProfitProfitDiffThreshold, ',
          )
          ..write('reduceThreshold: $reduceThreshold, ')
          ..write('buildBasePriceThreshold: $buildBasePriceThreshold, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    code,
    date,
    undervalueRatio,
    priceAdjUndervalue,
    stopLossThreshold,
    takeProfitThreshold,
    baseProfitDiffThreshold,
    takeProfitProfitDiffThreshold,
    reduceThreshold,
    buildBasePriceThreshold,
    payloadJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactThresholdDailyData &&
          other.code == this.code &&
          other.date == this.date &&
          other.undervalueRatio == this.undervalueRatio &&
          other.priceAdjUndervalue == this.priceAdjUndervalue &&
          other.stopLossThreshold == this.stopLossThreshold &&
          other.takeProfitThreshold == this.takeProfitThreshold &&
          other.baseProfitDiffThreshold == this.baseProfitDiffThreshold &&
          other.takeProfitProfitDiffThreshold ==
              this.takeProfitProfitDiffThreshold &&
          other.reduceThreshold == this.reduceThreshold &&
          other.buildBasePriceThreshold == this.buildBasePriceThreshold &&
          other.payloadJson == this.payloadJson);
}

class FactThresholdDailyCompanion
    extends UpdateCompanion<FactThresholdDailyData> {
  final Value<String> code;
  final Value<String> date;
  final Value<double?> undervalueRatio;
  final Value<double?> priceAdjUndervalue;
  final Value<double?> stopLossThreshold;
  final Value<double?> takeProfitThreshold;
  final Value<double?> baseProfitDiffThreshold;
  final Value<double?> takeProfitProfitDiffThreshold;
  final Value<double?> reduceThreshold;
  final Value<double?> buildBasePriceThreshold;
  final Value<String?> payloadJson;
  final Value<int> rowid;
  const FactThresholdDailyCompanion({
    this.code = const Value.absent(),
    this.date = const Value.absent(),
    this.undervalueRatio = const Value.absent(),
    this.priceAdjUndervalue = const Value.absent(),
    this.stopLossThreshold = const Value.absent(),
    this.takeProfitThreshold = const Value.absent(),
    this.baseProfitDiffThreshold = const Value.absent(),
    this.takeProfitProfitDiffThreshold = const Value.absent(),
    this.reduceThreshold = const Value.absent(),
    this.buildBasePriceThreshold = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FactThresholdDailyCompanion.insert({
    required String code,
    required String date,
    this.undervalueRatio = const Value.absent(),
    this.priceAdjUndervalue = const Value.absent(),
    this.stopLossThreshold = const Value.absent(),
    this.takeProfitThreshold = const Value.absent(),
    this.baseProfitDiffThreshold = const Value.absent(),
    this.takeProfitProfitDiffThreshold = const Value.absent(),
    this.reduceThreshold = const Value.absent(),
    this.buildBasePriceThreshold = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       date = Value(date);
  static Insertable<FactThresholdDailyData> custom({
    Expression<String>? code,
    Expression<String>? date,
    Expression<double>? undervalueRatio,
    Expression<double>? priceAdjUndervalue,
    Expression<double>? stopLossThreshold,
    Expression<double>? takeProfitThreshold,
    Expression<double>? baseProfitDiffThreshold,
    Expression<double>? takeProfitProfitDiffThreshold,
    Expression<double>? reduceThreshold,
    Expression<double>? buildBasePriceThreshold,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (date != null) 'date': date,
      if (undervalueRatio != null) 'undervalue_ratio': undervalueRatio,
      if (priceAdjUndervalue != null)
        'price_adj_undervalue': priceAdjUndervalue,
      if (stopLossThreshold != null) 'stop_loss_threshold': stopLossThreshold,
      if (takeProfitThreshold != null)
        'take_profit_threshold': takeProfitThreshold,
      if (baseProfitDiffThreshold != null)
        'base_profit_diff_threshold': baseProfitDiffThreshold,
      if (takeProfitProfitDiffThreshold != null)
        'take_profit_profit_diff_threshold': takeProfitProfitDiffThreshold,
      if (reduceThreshold != null) 'reduce_threshold': reduceThreshold,
      if (buildBasePriceThreshold != null)
        'build_base_price_threshold': buildBasePriceThreshold,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FactThresholdDailyCompanion copyWith({
    Value<String>? code,
    Value<String>? date,
    Value<double?>? undervalueRatio,
    Value<double?>? priceAdjUndervalue,
    Value<double?>? stopLossThreshold,
    Value<double?>? takeProfitThreshold,
    Value<double?>? baseProfitDiffThreshold,
    Value<double?>? takeProfitProfitDiffThreshold,
    Value<double?>? reduceThreshold,
    Value<double?>? buildBasePriceThreshold,
    Value<String?>? payloadJson,
    Value<int>? rowid,
  }) {
    return FactThresholdDailyCompanion(
      code: code ?? this.code,
      date: date ?? this.date,
      undervalueRatio: undervalueRatio ?? this.undervalueRatio,
      priceAdjUndervalue: priceAdjUndervalue ?? this.priceAdjUndervalue,
      stopLossThreshold: stopLossThreshold ?? this.stopLossThreshold,
      takeProfitThreshold: takeProfitThreshold ?? this.takeProfitThreshold,
      baseProfitDiffThreshold:
          baseProfitDiffThreshold ?? this.baseProfitDiffThreshold,
      takeProfitProfitDiffThreshold:
          takeProfitProfitDiffThreshold ?? this.takeProfitProfitDiffThreshold,
      reduceThreshold: reduceThreshold ?? this.reduceThreshold,
      buildBasePriceThreshold:
          buildBasePriceThreshold ?? this.buildBasePriceThreshold,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (undervalueRatio.present) {
      map['undervalue_ratio'] = Variable<double>(undervalueRatio.value);
    }
    if (priceAdjUndervalue.present) {
      map['price_adj_undervalue'] = Variable<double>(priceAdjUndervalue.value);
    }
    if (stopLossThreshold.present) {
      map['stop_loss_threshold'] = Variable<double>(stopLossThreshold.value);
    }
    if (takeProfitThreshold.present) {
      map['take_profit_threshold'] = Variable<double>(
        takeProfitThreshold.value,
      );
    }
    if (baseProfitDiffThreshold.present) {
      map['base_profit_diff_threshold'] = Variable<double>(
        baseProfitDiffThreshold.value,
      );
    }
    if (takeProfitProfitDiffThreshold.present) {
      map['take_profit_profit_diff_threshold'] = Variable<double>(
        takeProfitProfitDiffThreshold.value,
      );
    }
    if (reduceThreshold.present) {
      map['reduce_threshold'] = Variable<double>(reduceThreshold.value);
    }
    if (buildBasePriceThreshold.present) {
      map['build_base_price_threshold'] = Variable<double>(
        buildBasePriceThreshold.value,
      );
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactThresholdDailyCompanion(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('undervalueRatio: $undervalueRatio, ')
          ..write('priceAdjUndervalue: $priceAdjUndervalue, ')
          ..write('stopLossThreshold: $stopLossThreshold, ')
          ..write('takeProfitThreshold: $takeProfitThreshold, ')
          ..write('baseProfitDiffThreshold: $baseProfitDiffThreshold, ')
          ..write(
            'takeProfitProfitDiffThreshold: $takeProfitProfitDiffThreshold, ',
          )
          ..write('reduceThreshold: $reduceThreshold, ')
          ..write('buildBasePriceThreshold: $buildBasePriceThreshold, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FactDecisionDailyTable extends FactDecisionDaily
    with TableInfo<$FactDecisionDailyTable, FactDecisionDailyData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FactDecisionDailyTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _investAmountMeta = const VerificationMeta(
    'investAmount',
  );
  @override
  late final GeneratedColumn<double> investAmount = GeneratedColumn<double>(
    'invest_amount',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _availableInvestAmountMeta =
      const VerificationMeta('availableInvestAmount');
  @override
  late final GeneratedColumn<double> availableInvestAmount =
      GeneratedColumn<double>(
        'available_invest_amount',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _availablePositionMeta = const VerificationMeta(
    'availablePosition',
  );
  @override
  late final GeneratedColumn<double> availablePosition =
      GeneratedColumn<double>(
        'available_position',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _upStepMeta = const VerificationMeta('upStep');
  @override
  late final GeneratedColumn<double> upStep = GeneratedColumn<double>(
    'up_step',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _downStepMeta = const VerificationMeta(
    'downStep',
  );
  @override
  late final GeneratedColumn<double> downStep = GeneratedColumn<double>(
    'down_step',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _buyOrderQtyMeta = const VerificationMeta(
    'buyOrderQty',
  );
  @override
  late final GeneratedColumn<double> buyOrderQty = GeneratedColumn<double>(
    'buy_order_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sellOrderQtyMeta = const VerificationMeta(
    'sellOrderQty',
  );
  @override
  late final GeneratedColumn<double> sellOrderQty = GeneratedColumn<double>(
    'sell_order_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _buildBaseFlagMeta = const VerificationMeta(
    'buildBaseFlag',
  );
  @override
  late final GeneratedColumn<bool> buildBaseFlag = GeneratedColumn<bool>(
    'build_base_flag',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("build_base_flag" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _buildBaseQtyMeta = const VerificationMeta(
    'buildBaseQty',
  );
  @override
  late final GeneratedColumn<double> buildBaseQty = GeneratedColumn<double>(
    'build_base_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _buildBaseAmountMeta = const VerificationMeta(
    'buildBaseAmount',
  );
  @override
  late final GeneratedColumn<double> buildBaseAmount = GeneratedColumn<double>(
    'build_base_amount',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _adjustFlagMeta = const VerificationMeta(
    'adjustFlag',
  );
  @override
  late final GeneratedColumn<bool> adjustFlag = GeneratedColumn<bool>(
    'adjust_flag',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("adjust_flag" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _paramSetIdMeta = const VerificationMeta(
    'paramSetId',
  );
  @override
  late final GeneratedColumn<int> paramSetId = GeneratedColumn<int>(
    'param_set_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    code,
    date,
    investAmount,
    availableInvestAmount,
    availablePosition,
    upStep,
    downStep,
    buyOrderQty,
    sellOrderQty,
    buildBaseFlag,
    buildBaseQty,
    buildBaseAmount,
    adjustFlag,
    paramSetId,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fact_decision_daily';
  @override
  VerificationContext validateIntegrity(
    Insertable<FactDecisionDailyData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('invest_amount')) {
      context.handle(
        _investAmountMeta,
        investAmount.isAcceptableOrUnknown(
          data['invest_amount']!,
          _investAmountMeta,
        ),
      );
    }
    if (data.containsKey('available_invest_amount')) {
      context.handle(
        _availableInvestAmountMeta,
        availableInvestAmount.isAcceptableOrUnknown(
          data['available_invest_amount']!,
          _availableInvestAmountMeta,
        ),
      );
    }
    if (data.containsKey('available_position')) {
      context.handle(
        _availablePositionMeta,
        availablePosition.isAcceptableOrUnknown(
          data['available_position']!,
          _availablePositionMeta,
        ),
      );
    }
    if (data.containsKey('up_step')) {
      context.handle(
        _upStepMeta,
        upStep.isAcceptableOrUnknown(data['up_step']!, _upStepMeta),
      );
    }
    if (data.containsKey('down_step')) {
      context.handle(
        _downStepMeta,
        downStep.isAcceptableOrUnknown(data['down_step']!, _downStepMeta),
      );
    }
    if (data.containsKey('buy_order_qty')) {
      context.handle(
        _buyOrderQtyMeta,
        buyOrderQty.isAcceptableOrUnknown(
          data['buy_order_qty']!,
          _buyOrderQtyMeta,
        ),
      );
    }
    if (data.containsKey('sell_order_qty')) {
      context.handle(
        _sellOrderQtyMeta,
        sellOrderQty.isAcceptableOrUnknown(
          data['sell_order_qty']!,
          _sellOrderQtyMeta,
        ),
      );
    }
    if (data.containsKey('build_base_flag')) {
      context.handle(
        _buildBaseFlagMeta,
        buildBaseFlag.isAcceptableOrUnknown(
          data['build_base_flag']!,
          _buildBaseFlagMeta,
        ),
      );
    }
    if (data.containsKey('build_base_qty')) {
      context.handle(
        _buildBaseQtyMeta,
        buildBaseQty.isAcceptableOrUnknown(
          data['build_base_qty']!,
          _buildBaseQtyMeta,
        ),
      );
    }
    if (data.containsKey('build_base_amount')) {
      context.handle(
        _buildBaseAmountMeta,
        buildBaseAmount.isAcceptableOrUnknown(
          data['build_base_amount']!,
          _buildBaseAmountMeta,
        ),
      );
    }
    if (data.containsKey('adjust_flag')) {
      context.handle(
        _adjustFlagMeta,
        adjustFlag.isAcceptableOrUnknown(data['adjust_flag']!, _adjustFlagMeta),
      );
    }
    if (data.containsKey('param_set_id')) {
      context.handle(
        _paramSetIdMeta,
        paramSetId.isAcceptableOrUnknown(
          data['param_set_id']!,
          _paramSetIdMeta,
        ),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code, date};
  @override
  FactDecisionDailyData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FactDecisionDailyData(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      investAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}invest_amount'],
      ),
      availableInvestAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}available_invest_amount'],
      ),
      availablePosition: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}available_position'],
      ),
      upStep: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}up_step'],
      ),
      downStep: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}down_step'],
      ),
      buyOrderQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}buy_order_qty'],
      ),
      sellOrderQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sell_order_qty'],
      ),
      buildBaseFlag: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}build_base_flag'],
      )!,
      buildBaseQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}build_base_qty'],
      ),
      buildBaseAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}build_base_amount'],
      ),
      adjustFlag: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}adjust_flag'],
      )!,
      paramSetId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}param_set_id'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      ),
    );
  }

  @override
  $FactDecisionDailyTable createAlias(String alias) {
    return $FactDecisionDailyTable(attachedDatabase, alias);
  }
}

class FactDecisionDailyData extends DataClass
    implements Insertable<FactDecisionDailyData> {
  final String code;
  final String date;
  final double? investAmount;
  final double? availableInvestAmount;
  final double? availablePosition;
  final double? upStep;
  final double? downStep;
  final double? buyOrderQty;
  final double? sellOrderQty;
  final bool buildBaseFlag;
  final double? buildBaseQty;
  final double? buildBaseAmount;
  final bool adjustFlag;
  final int? paramSetId;
  final String? payloadJson;
  const FactDecisionDailyData({
    required this.code,
    required this.date,
    this.investAmount,
    this.availableInvestAmount,
    this.availablePosition,
    this.upStep,
    this.downStep,
    this.buyOrderQty,
    this.sellOrderQty,
    required this.buildBaseFlag,
    this.buildBaseQty,
    this.buildBaseAmount,
    required this.adjustFlag,
    this.paramSetId,
    this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || investAmount != null) {
      map['invest_amount'] = Variable<double>(investAmount);
    }
    if (!nullToAbsent || availableInvestAmount != null) {
      map['available_invest_amount'] = Variable<double>(availableInvestAmount);
    }
    if (!nullToAbsent || availablePosition != null) {
      map['available_position'] = Variable<double>(availablePosition);
    }
    if (!nullToAbsent || upStep != null) {
      map['up_step'] = Variable<double>(upStep);
    }
    if (!nullToAbsent || downStep != null) {
      map['down_step'] = Variable<double>(downStep);
    }
    if (!nullToAbsent || buyOrderQty != null) {
      map['buy_order_qty'] = Variable<double>(buyOrderQty);
    }
    if (!nullToAbsent || sellOrderQty != null) {
      map['sell_order_qty'] = Variable<double>(sellOrderQty);
    }
    map['build_base_flag'] = Variable<bool>(buildBaseFlag);
    if (!nullToAbsent || buildBaseQty != null) {
      map['build_base_qty'] = Variable<double>(buildBaseQty);
    }
    if (!nullToAbsent || buildBaseAmount != null) {
      map['build_base_amount'] = Variable<double>(buildBaseAmount);
    }
    map['adjust_flag'] = Variable<bool>(adjustFlag);
    if (!nullToAbsent || paramSetId != null) {
      map['param_set_id'] = Variable<int>(paramSetId);
    }
    if (!nullToAbsent || payloadJson != null) {
      map['payload_json'] = Variable<String>(payloadJson);
    }
    return map;
  }

  FactDecisionDailyCompanion toCompanion(bool nullToAbsent) {
    return FactDecisionDailyCompanion(
      code: Value(code),
      date: Value(date),
      investAmount: investAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(investAmount),
      availableInvestAmount: availableInvestAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(availableInvestAmount),
      availablePosition: availablePosition == null && nullToAbsent
          ? const Value.absent()
          : Value(availablePosition),
      upStep: upStep == null && nullToAbsent
          ? const Value.absent()
          : Value(upStep),
      downStep: downStep == null && nullToAbsent
          ? const Value.absent()
          : Value(downStep),
      buyOrderQty: buyOrderQty == null && nullToAbsent
          ? const Value.absent()
          : Value(buyOrderQty),
      sellOrderQty: sellOrderQty == null && nullToAbsent
          ? const Value.absent()
          : Value(sellOrderQty),
      buildBaseFlag: Value(buildBaseFlag),
      buildBaseQty: buildBaseQty == null && nullToAbsent
          ? const Value.absent()
          : Value(buildBaseQty),
      buildBaseAmount: buildBaseAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(buildBaseAmount),
      adjustFlag: Value(adjustFlag),
      paramSetId: paramSetId == null && nullToAbsent
          ? const Value.absent()
          : Value(paramSetId),
      payloadJson: payloadJson == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadJson),
    );
  }

  factory FactDecisionDailyData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FactDecisionDailyData(
      code: serializer.fromJson<String>(json['code']),
      date: serializer.fromJson<String>(json['date']),
      investAmount: serializer.fromJson<double?>(json['investAmount']),
      availableInvestAmount: serializer.fromJson<double?>(
        json['availableInvestAmount'],
      ),
      availablePosition: serializer.fromJson<double?>(
        json['availablePosition'],
      ),
      upStep: serializer.fromJson<double?>(json['upStep']),
      downStep: serializer.fromJson<double?>(json['downStep']),
      buyOrderQty: serializer.fromJson<double?>(json['buyOrderQty']),
      sellOrderQty: serializer.fromJson<double?>(json['sellOrderQty']),
      buildBaseFlag: serializer.fromJson<bool>(json['buildBaseFlag']),
      buildBaseQty: serializer.fromJson<double?>(json['buildBaseQty']),
      buildBaseAmount: serializer.fromJson<double?>(json['buildBaseAmount']),
      adjustFlag: serializer.fromJson<bool>(json['adjustFlag']),
      paramSetId: serializer.fromJson<int?>(json['paramSetId']),
      payloadJson: serializer.fromJson<String?>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'date': serializer.toJson<String>(date),
      'investAmount': serializer.toJson<double?>(investAmount),
      'availableInvestAmount': serializer.toJson<double?>(
        availableInvestAmount,
      ),
      'availablePosition': serializer.toJson<double?>(availablePosition),
      'upStep': serializer.toJson<double?>(upStep),
      'downStep': serializer.toJson<double?>(downStep),
      'buyOrderQty': serializer.toJson<double?>(buyOrderQty),
      'sellOrderQty': serializer.toJson<double?>(sellOrderQty),
      'buildBaseFlag': serializer.toJson<bool>(buildBaseFlag),
      'buildBaseQty': serializer.toJson<double?>(buildBaseQty),
      'buildBaseAmount': serializer.toJson<double?>(buildBaseAmount),
      'adjustFlag': serializer.toJson<bool>(adjustFlag),
      'paramSetId': serializer.toJson<int?>(paramSetId),
      'payloadJson': serializer.toJson<String?>(payloadJson),
    };
  }

  FactDecisionDailyData copyWith({
    String? code,
    String? date,
    Value<double?> investAmount = const Value.absent(),
    Value<double?> availableInvestAmount = const Value.absent(),
    Value<double?> availablePosition = const Value.absent(),
    Value<double?> upStep = const Value.absent(),
    Value<double?> downStep = const Value.absent(),
    Value<double?> buyOrderQty = const Value.absent(),
    Value<double?> sellOrderQty = const Value.absent(),
    bool? buildBaseFlag,
    Value<double?> buildBaseQty = const Value.absent(),
    Value<double?> buildBaseAmount = const Value.absent(),
    bool? adjustFlag,
    Value<int?> paramSetId = const Value.absent(),
    Value<String?> payloadJson = const Value.absent(),
  }) => FactDecisionDailyData(
    code: code ?? this.code,
    date: date ?? this.date,
    investAmount: investAmount.present ? investAmount.value : this.investAmount,
    availableInvestAmount: availableInvestAmount.present
        ? availableInvestAmount.value
        : this.availableInvestAmount,
    availablePosition: availablePosition.present
        ? availablePosition.value
        : this.availablePosition,
    upStep: upStep.present ? upStep.value : this.upStep,
    downStep: downStep.present ? downStep.value : this.downStep,
    buyOrderQty: buyOrderQty.present ? buyOrderQty.value : this.buyOrderQty,
    sellOrderQty: sellOrderQty.present ? sellOrderQty.value : this.sellOrderQty,
    buildBaseFlag: buildBaseFlag ?? this.buildBaseFlag,
    buildBaseQty: buildBaseQty.present ? buildBaseQty.value : this.buildBaseQty,
    buildBaseAmount: buildBaseAmount.present
        ? buildBaseAmount.value
        : this.buildBaseAmount,
    adjustFlag: adjustFlag ?? this.adjustFlag,
    paramSetId: paramSetId.present ? paramSetId.value : this.paramSetId,
    payloadJson: payloadJson.present ? payloadJson.value : this.payloadJson,
  );
  FactDecisionDailyData copyWithCompanion(FactDecisionDailyCompanion data) {
    return FactDecisionDailyData(
      code: data.code.present ? data.code.value : this.code,
      date: data.date.present ? data.date.value : this.date,
      investAmount: data.investAmount.present
          ? data.investAmount.value
          : this.investAmount,
      availableInvestAmount: data.availableInvestAmount.present
          ? data.availableInvestAmount.value
          : this.availableInvestAmount,
      availablePosition: data.availablePosition.present
          ? data.availablePosition.value
          : this.availablePosition,
      upStep: data.upStep.present ? data.upStep.value : this.upStep,
      downStep: data.downStep.present ? data.downStep.value : this.downStep,
      buyOrderQty: data.buyOrderQty.present
          ? data.buyOrderQty.value
          : this.buyOrderQty,
      sellOrderQty: data.sellOrderQty.present
          ? data.sellOrderQty.value
          : this.sellOrderQty,
      buildBaseFlag: data.buildBaseFlag.present
          ? data.buildBaseFlag.value
          : this.buildBaseFlag,
      buildBaseQty: data.buildBaseQty.present
          ? data.buildBaseQty.value
          : this.buildBaseQty,
      buildBaseAmount: data.buildBaseAmount.present
          ? data.buildBaseAmount.value
          : this.buildBaseAmount,
      adjustFlag: data.adjustFlag.present
          ? data.adjustFlag.value
          : this.adjustFlag,
      paramSetId: data.paramSetId.present
          ? data.paramSetId.value
          : this.paramSetId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FactDecisionDailyData(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('investAmount: $investAmount, ')
          ..write('availableInvestAmount: $availableInvestAmount, ')
          ..write('availablePosition: $availablePosition, ')
          ..write('upStep: $upStep, ')
          ..write('downStep: $downStep, ')
          ..write('buyOrderQty: $buyOrderQty, ')
          ..write('sellOrderQty: $sellOrderQty, ')
          ..write('buildBaseFlag: $buildBaseFlag, ')
          ..write('buildBaseQty: $buildBaseQty, ')
          ..write('buildBaseAmount: $buildBaseAmount, ')
          ..write('adjustFlag: $adjustFlag, ')
          ..write('paramSetId: $paramSetId, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    code,
    date,
    investAmount,
    availableInvestAmount,
    availablePosition,
    upStep,
    downStep,
    buyOrderQty,
    sellOrderQty,
    buildBaseFlag,
    buildBaseQty,
    buildBaseAmount,
    adjustFlag,
    paramSetId,
    payloadJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FactDecisionDailyData &&
          other.code == this.code &&
          other.date == this.date &&
          other.investAmount == this.investAmount &&
          other.availableInvestAmount == this.availableInvestAmount &&
          other.availablePosition == this.availablePosition &&
          other.upStep == this.upStep &&
          other.downStep == this.downStep &&
          other.buyOrderQty == this.buyOrderQty &&
          other.sellOrderQty == this.sellOrderQty &&
          other.buildBaseFlag == this.buildBaseFlag &&
          other.buildBaseQty == this.buildBaseQty &&
          other.buildBaseAmount == this.buildBaseAmount &&
          other.adjustFlag == this.adjustFlag &&
          other.paramSetId == this.paramSetId &&
          other.payloadJson == this.payloadJson);
}

class FactDecisionDailyCompanion
    extends UpdateCompanion<FactDecisionDailyData> {
  final Value<String> code;
  final Value<String> date;
  final Value<double?> investAmount;
  final Value<double?> availableInvestAmount;
  final Value<double?> availablePosition;
  final Value<double?> upStep;
  final Value<double?> downStep;
  final Value<double?> buyOrderQty;
  final Value<double?> sellOrderQty;
  final Value<bool> buildBaseFlag;
  final Value<double?> buildBaseQty;
  final Value<double?> buildBaseAmount;
  final Value<bool> adjustFlag;
  final Value<int?> paramSetId;
  final Value<String?> payloadJson;
  final Value<int> rowid;
  const FactDecisionDailyCompanion({
    this.code = const Value.absent(),
    this.date = const Value.absent(),
    this.investAmount = const Value.absent(),
    this.availableInvestAmount = const Value.absent(),
    this.availablePosition = const Value.absent(),
    this.upStep = const Value.absent(),
    this.downStep = const Value.absent(),
    this.buyOrderQty = const Value.absent(),
    this.sellOrderQty = const Value.absent(),
    this.buildBaseFlag = const Value.absent(),
    this.buildBaseQty = const Value.absent(),
    this.buildBaseAmount = const Value.absent(),
    this.adjustFlag = const Value.absent(),
    this.paramSetId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FactDecisionDailyCompanion.insert({
    required String code,
    required String date,
    this.investAmount = const Value.absent(),
    this.availableInvestAmount = const Value.absent(),
    this.availablePosition = const Value.absent(),
    this.upStep = const Value.absent(),
    this.downStep = const Value.absent(),
    this.buyOrderQty = const Value.absent(),
    this.sellOrderQty = const Value.absent(),
    this.buildBaseFlag = const Value.absent(),
    this.buildBaseQty = const Value.absent(),
    this.buildBaseAmount = const Value.absent(),
    this.adjustFlag = const Value.absent(),
    this.paramSetId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       date = Value(date);
  static Insertable<FactDecisionDailyData> custom({
    Expression<String>? code,
    Expression<String>? date,
    Expression<double>? investAmount,
    Expression<double>? availableInvestAmount,
    Expression<double>? availablePosition,
    Expression<double>? upStep,
    Expression<double>? downStep,
    Expression<double>? buyOrderQty,
    Expression<double>? sellOrderQty,
    Expression<bool>? buildBaseFlag,
    Expression<double>? buildBaseQty,
    Expression<double>? buildBaseAmount,
    Expression<bool>? adjustFlag,
    Expression<int>? paramSetId,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (date != null) 'date': date,
      if (investAmount != null) 'invest_amount': investAmount,
      if (availableInvestAmount != null)
        'available_invest_amount': availableInvestAmount,
      if (availablePosition != null) 'available_position': availablePosition,
      if (upStep != null) 'up_step': upStep,
      if (downStep != null) 'down_step': downStep,
      if (buyOrderQty != null) 'buy_order_qty': buyOrderQty,
      if (sellOrderQty != null) 'sell_order_qty': sellOrderQty,
      if (buildBaseFlag != null) 'build_base_flag': buildBaseFlag,
      if (buildBaseQty != null) 'build_base_qty': buildBaseQty,
      if (buildBaseAmount != null) 'build_base_amount': buildBaseAmount,
      if (adjustFlag != null) 'adjust_flag': adjustFlag,
      if (paramSetId != null) 'param_set_id': paramSetId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FactDecisionDailyCompanion copyWith({
    Value<String>? code,
    Value<String>? date,
    Value<double?>? investAmount,
    Value<double?>? availableInvestAmount,
    Value<double?>? availablePosition,
    Value<double?>? upStep,
    Value<double?>? downStep,
    Value<double?>? buyOrderQty,
    Value<double?>? sellOrderQty,
    Value<bool>? buildBaseFlag,
    Value<double?>? buildBaseQty,
    Value<double?>? buildBaseAmount,
    Value<bool>? adjustFlag,
    Value<int?>? paramSetId,
    Value<String?>? payloadJson,
    Value<int>? rowid,
  }) {
    return FactDecisionDailyCompanion(
      code: code ?? this.code,
      date: date ?? this.date,
      investAmount: investAmount ?? this.investAmount,
      availableInvestAmount:
          availableInvestAmount ?? this.availableInvestAmount,
      availablePosition: availablePosition ?? this.availablePosition,
      upStep: upStep ?? this.upStep,
      downStep: downStep ?? this.downStep,
      buyOrderQty: buyOrderQty ?? this.buyOrderQty,
      sellOrderQty: sellOrderQty ?? this.sellOrderQty,
      buildBaseFlag: buildBaseFlag ?? this.buildBaseFlag,
      buildBaseQty: buildBaseQty ?? this.buildBaseQty,
      buildBaseAmount: buildBaseAmount ?? this.buildBaseAmount,
      adjustFlag: adjustFlag ?? this.adjustFlag,
      paramSetId: paramSetId ?? this.paramSetId,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (investAmount.present) {
      map['invest_amount'] = Variable<double>(investAmount.value);
    }
    if (availableInvestAmount.present) {
      map['available_invest_amount'] = Variable<double>(
        availableInvestAmount.value,
      );
    }
    if (availablePosition.present) {
      map['available_position'] = Variable<double>(availablePosition.value);
    }
    if (upStep.present) {
      map['up_step'] = Variable<double>(upStep.value);
    }
    if (downStep.present) {
      map['down_step'] = Variable<double>(downStep.value);
    }
    if (buyOrderQty.present) {
      map['buy_order_qty'] = Variable<double>(buyOrderQty.value);
    }
    if (sellOrderQty.present) {
      map['sell_order_qty'] = Variable<double>(sellOrderQty.value);
    }
    if (buildBaseFlag.present) {
      map['build_base_flag'] = Variable<bool>(buildBaseFlag.value);
    }
    if (buildBaseQty.present) {
      map['build_base_qty'] = Variable<double>(buildBaseQty.value);
    }
    if (buildBaseAmount.present) {
      map['build_base_amount'] = Variable<double>(buildBaseAmount.value);
    }
    if (adjustFlag.present) {
      map['adjust_flag'] = Variable<bool>(adjustFlag.value);
    }
    if (paramSetId.present) {
      map['param_set_id'] = Variable<int>(paramSetId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FactDecisionDailyCompanion(')
          ..write('code: $code, ')
          ..write('date: $date, ')
          ..write('investAmount: $investAmount, ')
          ..write('availableInvestAmount: $availableInvestAmount, ')
          ..write('availablePosition: $availablePosition, ')
          ..write('upStep: $upStep, ')
          ..write('downStep: $downStep, ')
          ..write('buyOrderQty: $buyOrderQty, ')
          ..write('sellOrderQty: $sellOrderQty, ')
          ..write('buildBaseFlag: $buildBaseFlag, ')
          ..write('buildBaseQty: $buildBaseQty, ')
          ..write('buildBaseAmount: $buildBaseAmount, ')
          ..write('adjustFlag: $adjustFlag, ')
          ..write('paramSetId: $paramSetId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ParamSetsTable extends ParamSets
    with TableInfo<$ParamSetsTable, ParamSet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ParamSetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paramsJsonMeta = const VerificationMeta(
    'paramsJson',
  );
  @override
  late final GeneratedColumn<String> paramsJson = GeneratedColumn<String>(
    'params_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta(
    'isDefault',
  );
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_default" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    paramsJson,
    version,
    isDefault,
    note,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'param_sets';
  @override
  VerificationContext validateIntegrity(
    Insertable<ParamSet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('params_json')) {
      context.handle(
        _paramsJsonMeta,
        paramsJson.isAcceptableOrUnknown(data['params_json']!, _paramsJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_paramsJsonMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_default')) {
      context.handle(
        _isDefaultMeta,
        isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ParamSet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ParamSet(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      paramsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}params_json'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDefault: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_default'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ParamSetsTable createAlias(String alias) {
    return $ParamSetsTable(attachedDatabase, alias);
  }
}

class ParamSet extends DataClass implements Insertable<ParamSet> {
  final int id;
  final String name;
  final String paramsJson;
  final int version;
  final bool isDefault;
  final String? note;
  final String createdAt;
  const ParamSet({
    required this.id,
    required this.name,
    required this.paramsJson,
    required this.version,
    required this.isDefault,
    this.note,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['params_json'] = Variable<String>(paramsJson);
    map['version'] = Variable<int>(version);
    map['is_default'] = Variable<bool>(isDefault);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  ParamSetsCompanion toCompanion(bool nullToAbsent) {
    return ParamSetsCompanion(
      id: Value(id),
      name: Value(name),
      paramsJson: Value(paramsJson),
      version: Value(version),
      isDefault: Value(isDefault),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      createdAt: Value(createdAt),
    );
  }

  factory ParamSet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ParamSet(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      paramsJson: serializer.fromJson<String>(json['paramsJson']),
      version: serializer.fromJson<int>(json['version']),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
      note: serializer.fromJson<String?>(json['note']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'paramsJson': serializer.toJson<String>(paramsJson),
      'version': serializer.toJson<int>(version),
      'isDefault': serializer.toJson<bool>(isDefault),
      'note': serializer.toJson<String?>(note),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  ParamSet copyWith({
    int? id,
    String? name,
    String? paramsJson,
    int? version,
    bool? isDefault,
    Value<String?> note = const Value.absent(),
    String? createdAt,
  }) => ParamSet(
    id: id ?? this.id,
    name: name ?? this.name,
    paramsJson: paramsJson ?? this.paramsJson,
    version: version ?? this.version,
    isDefault: isDefault ?? this.isDefault,
    note: note.present ? note.value : this.note,
    createdAt: createdAt ?? this.createdAt,
  );
  ParamSet copyWithCompanion(ParamSetsCompanion data) {
    return ParamSet(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      paramsJson: data.paramsJson.present
          ? data.paramsJson.value
          : this.paramsJson,
      version: data.version.present ? data.version.value : this.version,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ParamSet(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('paramsJson: $paramsJson, ')
          ..write('version: $version, ')
          ..write('isDefault: $isDefault, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, paramsJson, version, isDefault, note, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ParamSet &&
          other.id == this.id &&
          other.name == this.name &&
          other.paramsJson == this.paramsJson &&
          other.version == this.version &&
          other.isDefault == this.isDefault &&
          other.note == this.note &&
          other.createdAt == this.createdAt);
}

class ParamSetsCompanion extends UpdateCompanion<ParamSet> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> paramsJson;
  final Value<int> version;
  final Value<bool> isDefault;
  final Value<String?> note;
  final Value<String> createdAt;
  const ParamSetsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.paramsJson = const Value.absent(),
    this.version = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  ParamSetsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String paramsJson,
    this.version = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.note = const Value.absent(),
    required String createdAt,
  }) : name = Value(name),
       paramsJson = Value(paramsJson),
       createdAt = Value(createdAt);
  static Insertable<ParamSet> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? paramsJson,
    Expression<int>? version,
    Expression<bool>? isDefault,
    Expression<String>? note,
    Expression<String>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (paramsJson != null) 'params_json': paramsJson,
      if (version != null) 'version': version,
      if (isDefault != null) 'is_default': isDefault,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  ParamSetsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? paramsJson,
    Value<int>? version,
    Value<bool>? isDefault,
    Value<String?>? note,
    Value<String>? createdAt,
  }) {
    return ParamSetsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      paramsJson: paramsJson ?? this.paramsJson,
      version: version ?? this.version,
      isDefault: isDefault ?? this.isDefault,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (paramsJson.present) {
      map['params_json'] = Variable<String>(paramsJson.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ParamSetsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('paramsJson: $paramsJson, ')
          ..write('version: $version, ')
          ..write('isDefault: $isDefault, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $SuggestionVersionsTable extends SuggestionVersions
    with TableInfo<$SuggestionVersionsTable, SuggestionVersion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SuggestionVersionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _effectiveDateMeta = const VerificationMeta(
    'effectiveDate',
  );
  @override
  late final GeneratedColumn<String> effectiveDate = GeneratedColumn<String>(
    'effective_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paramSetIdMeta = const VerificationMeta(
    'paramSetId',
  );
  @override
  late final GeneratedColumn<int> paramSetId = GeneratedColumn<int>(
    'param_set_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _generatedAtMeta = const VerificationMeta(
    'generatedAt',
  );
  @override
  late final GeneratedColumn<String> generatedAt = GeneratedColumn<String>(
    'generated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('draft'),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('app'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    effectiveDate,
    paramSetId,
    generatedAt,
    note,
    status,
    source,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'suggestion_versions';
  @override
  VerificationContext validateIntegrity(
    Insertable<SuggestionVersion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('effective_date')) {
      context.handle(
        _effectiveDateMeta,
        effectiveDate.isAcceptableOrUnknown(
          data['effective_date']!,
          _effectiveDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_effectiveDateMeta);
    }
    if (data.containsKey('param_set_id')) {
      context.handle(
        _paramSetIdMeta,
        paramSetId.isAcceptableOrUnknown(
          data['param_set_id']!,
          _paramSetIdMeta,
        ),
      );
    }
    if (data.containsKey('generated_at')) {
      context.handle(
        _generatedAtMeta,
        generatedAt.isAcceptableOrUnknown(
          data['generated_at']!,
          _generatedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_generatedAtMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SuggestionVersion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SuggestionVersion(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      effectiveDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}effective_date'],
      )!,
      paramSetId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}param_set_id'],
      ),
      generatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}generated_at'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $SuggestionVersionsTable createAlias(String alias) {
    return $SuggestionVersionsTable(attachedDatabase, alias);
  }
}

class SuggestionVersion extends DataClass
    implements Insertable<SuggestionVersion> {
  final int id;
  final String effectiveDate;
  final int? paramSetId;
  final String generatedAt;
  final String? note;

  /// draft / adopted / migrated
  final String status;
  final String source;
  const SuggestionVersion({
    required this.id,
    required this.effectiveDate,
    this.paramSetId,
    required this.generatedAt,
    this.note,
    required this.status,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['effective_date'] = Variable<String>(effectiveDate);
    if (!nullToAbsent || paramSetId != null) {
      map['param_set_id'] = Variable<int>(paramSetId);
    }
    map['generated_at'] = Variable<String>(generatedAt);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['status'] = Variable<String>(status);
    map['source'] = Variable<String>(source);
    return map;
  }

  SuggestionVersionsCompanion toCompanion(bool nullToAbsent) {
    return SuggestionVersionsCompanion(
      id: Value(id),
      effectiveDate: Value(effectiveDate),
      paramSetId: paramSetId == null && nullToAbsent
          ? const Value.absent()
          : Value(paramSetId),
      generatedAt: Value(generatedAt),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      status: Value(status),
      source: Value(source),
    );
  }

  factory SuggestionVersion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SuggestionVersion(
      id: serializer.fromJson<int>(json['id']),
      effectiveDate: serializer.fromJson<String>(json['effectiveDate']),
      paramSetId: serializer.fromJson<int?>(json['paramSetId']),
      generatedAt: serializer.fromJson<String>(json['generatedAt']),
      note: serializer.fromJson<String?>(json['note']),
      status: serializer.fromJson<String>(json['status']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'effectiveDate': serializer.toJson<String>(effectiveDate),
      'paramSetId': serializer.toJson<int?>(paramSetId),
      'generatedAt': serializer.toJson<String>(generatedAt),
      'note': serializer.toJson<String?>(note),
      'status': serializer.toJson<String>(status),
      'source': serializer.toJson<String>(source),
    };
  }

  SuggestionVersion copyWith({
    int? id,
    String? effectiveDate,
    Value<int?> paramSetId = const Value.absent(),
    String? generatedAt,
    Value<String?> note = const Value.absent(),
    String? status,
    String? source,
  }) => SuggestionVersion(
    id: id ?? this.id,
    effectiveDate: effectiveDate ?? this.effectiveDate,
    paramSetId: paramSetId.present ? paramSetId.value : this.paramSetId,
    generatedAt: generatedAt ?? this.generatedAt,
    note: note.present ? note.value : this.note,
    status: status ?? this.status,
    source: source ?? this.source,
  );
  SuggestionVersion copyWithCompanion(SuggestionVersionsCompanion data) {
    return SuggestionVersion(
      id: data.id.present ? data.id.value : this.id,
      effectiveDate: data.effectiveDate.present
          ? data.effectiveDate.value
          : this.effectiveDate,
      paramSetId: data.paramSetId.present
          ? data.paramSetId.value
          : this.paramSetId,
      generatedAt: data.generatedAt.present
          ? data.generatedAt.value
          : this.generatedAt,
      note: data.note.present ? data.note.value : this.note,
      status: data.status.present ? data.status.value : this.status,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SuggestionVersion(')
          ..write('id: $id, ')
          ..write('effectiveDate: $effectiveDate, ')
          ..write('paramSetId: $paramSetId, ')
          ..write('generatedAt: $generatedAt, ')
          ..write('note: $note, ')
          ..write('status: $status, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    effectiveDate,
    paramSetId,
    generatedAt,
    note,
    status,
    source,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SuggestionVersion &&
          other.id == this.id &&
          other.effectiveDate == this.effectiveDate &&
          other.paramSetId == this.paramSetId &&
          other.generatedAt == this.generatedAt &&
          other.note == this.note &&
          other.status == this.status &&
          other.source == this.source);
}

class SuggestionVersionsCompanion extends UpdateCompanion<SuggestionVersion> {
  final Value<int> id;
  final Value<String> effectiveDate;
  final Value<int?> paramSetId;
  final Value<String> generatedAt;
  final Value<String?> note;
  final Value<String> status;
  final Value<String> source;
  const SuggestionVersionsCompanion({
    this.id = const Value.absent(),
    this.effectiveDate = const Value.absent(),
    this.paramSetId = const Value.absent(),
    this.generatedAt = const Value.absent(),
    this.note = const Value.absent(),
    this.status = const Value.absent(),
    this.source = const Value.absent(),
  });
  SuggestionVersionsCompanion.insert({
    this.id = const Value.absent(),
    required String effectiveDate,
    this.paramSetId = const Value.absent(),
    required String generatedAt,
    this.note = const Value.absent(),
    this.status = const Value.absent(),
    this.source = const Value.absent(),
  }) : effectiveDate = Value(effectiveDate),
       generatedAt = Value(generatedAt);
  static Insertable<SuggestionVersion> custom({
    Expression<int>? id,
    Expression<String>? effectiveDate,
    Expression<int>? paramSetId,
    Expression<String>? generatedAt,
    Expression<String>? note,
    Expression<String>? status,
    Expression<String>? source,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (effectiveDate != null) 'effective_date': effectiveDate,
      if (paramSetId != null) 'param_set_id': paramSetId,
      if (generatedAt != null) 'generated_at': generatedAt,
      if (note != null) 'note': note,
      if (status != null) 'status': status,
      if (source != null) 'source': source,
    });
  }

  SuggestionVersionsCompanion copyWith({
    Value<int>? id,
    Value<String>? effectiveDate,
    Value<int?>? paramSetId,
    Value<String>? generatedAt,
    Value<String?>? note,
    Value<String>? status,
    Value<String>? source,
  }) {
    return SuggestionVersionsCompanion(
      id: id ?? this.id,
      effectiveDate: effectiveDate ?? this.effectiveDate,
      paramSetId: paramSetId ?? this.paramSetId,
      generatedAt: generatedAt ?? this.generatedAt,
      note: note ?? this.note,
      status: status ?? this.status,
      source: source ?? this.source,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (effectiveDate.present) {
      map['effective_date'] = Variable<String>(effectiveDate.value);
    }
    if (paramSetId.present) {
      map['param_set_id'] = Variable<int>(paramSetId.value);
    }
    if (generatedAt.present) {
      map['generated_at'] = Variable<String>(generatedAt.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SuggestionVersionsCompanion(')
          ..write('id: $id, ')
          ..write('effectiveDate: $effectiveDate, ')
          ..write('paramSetId: $paramSetId, ')
          ..write('generatedAt: $generatedAt, ')
          ..write('note: $note, ')
          ..write('status: $status, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }
}

class $SuggestionItemsTable extends SuggestionItems
    with TableInfo<$SuggestionItemsTable, SuggestionItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SuggestionItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<int> versionId = GeneratedColumn<int>(
    'version_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _holderMeta = const VerificationMeta('holder');
  @override
  late final GeneratedColumn<String> holder = GeneratedColumn<String>(
    'holder',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _channelMeta = const VerificationMeta(
    'channel',
  );
  @override
  late final GeneratedColumn<String> channel = GeneratedColumn<String>(
    'channel',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _investTypeMeta = const VerificationMeta(
    'investType',
  );
  @override
  late final GeneratedColumn<String> investType = GeneratedColumn<String>(
    'invest_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _upStepMeta = const VerificationMeta('upStep');
  @override
  late final GeneratedColumn<double> upStep = GeneratedColumn<double>(
    'up_step',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _downStepMeta = const VerificationMeta(
    'downStep',
  );
  @override
  late final GeneratedColumn<double> downStep = GeneratedColumn<double>(
    'down_step',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _buyOrderQtyMeta = const VerificationMeta(
    'buyOrderQty',
  );
  @override
  late final GeneratedColumn<double> buyOrderQty = GeneratedColumn<double>(
    'buy_order_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sellOrderQtyMeta = const VerificationMeta(
    'sellOrderQty',
  );
  @override
  late final GeneratedColumn<double> sellOrderQty = GeneratedColumn<double>(
    'sell_order_qty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _holdingReturnMeta = const VerificationMeta(
    'holdingReturn',
  );
  @override
  late final GeneratedColumn<double> holdingReturn = GeneratedColumn<double>(
    'holding_return',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _incrReturnMeta = const VerificationMeta(
    'incrReturn',
  );
  @override
  late final GeneratedColumn<double> incrReturn = GeneratedColumn<double>(
    'incr_return',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _changeFlagMeta = const VerificationMeta(
    'changeFlag',
  );
  @override
  late final GeneratedColumn<String> changeFlag = GeneratedColumn<String>(
    'change_flag',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('none'),
  );
  static const VerificationMeta _oldValuesJsonMeta = const VerificationMeta(
    'oldValuesJson',
  );
  @override
  late final GeneratedColumn<String> oldValuesJson = GeneratedColumn<String>(
    'old_values_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    versionId,
    code,
    name,
    holder,
    channel,
    investType,
    upStep,
    downStep,
    buyOrderQty,
    sellOrderQty,
    holdingReturn,
    incrReturn,
    changeFlag,
    oldValuesJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'suggestion_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<SuggestionItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_versionIdMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('holder')) {
      context.handle(
        _holderMeta,
        holder.isAcceptableOrUnknown(data['holder']!, _holderMeta),
      );
    }
    if (data.containsKey('channel')) {
      context.handle(
        _channelMeta,
        channel.isAcceptableOrUnknown(data['channel']!, _channelMeta),
      );
    }
    if (data.containsKey('invest_type')) {
      context.handle(
        _investTypeMeta,
        investType.isAcceptableOrUnknown(data['invest_type']!, _investTypeMeta),
      );
    }
    if (data.containsKey('up_step')) {
      context.handle(
        _upStepMeta,
        upStep.isAcceptableOrUnknown(data['up_step']!, _upStepMeta),
      );
    }
    if (data.containsKey('down_step')) {
      context.handle(
        _downStepMeta,
        downStep.isAcceptableOrUnknown(data['down_step']!, _downStepMeta),
      );
    }
    if (data.containsKey('buy_order_qty')) {
      context.handle(
        _buyOrderQtyMeta,
        buyOrderQty.isAcceptableOrUnknown(
          data['buy_order_qty']!,
          _buyOrderQtyMeta,
        ),
      );
    }
    if (data.containsKey('sell_order_qty')) {
      context.handle(
        _sellOrderQtyMeta,
        sellOrderQty.isAcceptableOrUnknown(
          data['sell_order_qty']!,
          _sellOrderQtyMeta,
        ),
      );
    }
    if (data.containsKey('holding_return')) {
      context.handle(
        _holdingReturnMeta,
        holdingReturn.isAcceptableOrUnknown(
          data['holding_return']!,
          _holdingReturnMeta,
        ),
      );
    }
    if (data.containsKey('incr_return')) {
      context.handle(
        _incrReturnMeta,
        incrReturn.isAcceptableOrUnknown(data['incr_return']!, _incrReturnMeta),
      );
    }
    if (data.containsKey('change_flag')) {
      context.handle(
        _changeFlagMeta,
        changeFlag.isAcceptableOrUnknown(data['change_flag']!, _changeFlagMeta),
      );
    }
    if (data.containsKey('old_values_json')) {
      context.handle(
        _oldValuesJsonMeta,
        oldValuesJson.isAcceptableOrUnknown(
          data['old_values_json']!,
          _oldValuesJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {versionId, code},
  ];
  @override
  SuggestionItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SuggestionItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version_id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      ),
      holder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}holder'],
      ),
      channel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}channel'],
      ),
      investType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invest_type'],
      ),
      upStep: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}up_step'],
      ),
      downStep: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}down_step'],
      ),
      buyOrderQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}buy_order_qty'],
      ),
      sellOrderQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sell_order_qty'],
      ),
      holdingReturn: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}holding_return'],
      ),
      incrReturn: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}incr_return'],
      ),
      changeFlag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}change_flag'],
      )!,
      oldValuesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}old_values_json'],
      ),
    );
  }

  @override
  $SuggestionItemsTable createAlias(String alias) {
    return $SuggestionItemsTable(attachedDatabase, alias);
  }
}

class SuggestionItem extends DataClass implements Insertable<SuggestionItem> {
  final int id;
  final int versionId;
  final String code;
  final String? name;
  final String? holder;
  final String? channel;
  final String? investType;
  final double? upStep;
  final double? downStep;
  final double? buyOrderQty;
  final double? sellOrderQty;
  final double? holdingReturn;
  final double? incrReturn;

  /// none / added / removed / changed
  final String changeFlag;
  final String? oldValuesJson;
  const SuggestionItem({
    required this.id,
    required this.versionId,
    required this.code,
    this.name,
    this.holder,
    this.channel,
    this.investType,
    this.upStep,
    this.downStep,
    this.buyOrderQty,
    this.sellOrderQty,
    this.holdingReturn,
    this.incrReturn,
    required this.changeFlag,
    this.oldValuesJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['version_id'] = Variable<int>(versionId);
    map['code'] = Variable<String>(code);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    if (!nullToAbsent || holder != null) {
      map['holder'] = Variable<String>(holder);
    }
    if (!nullToAbsent || channel != null) {
      map['channel'] = Variable<String>(channel);
    }
    if (!nullToAbsent || investType != null) {
      map['invest_type'] = Variable<String>(investType);
    }
    if (!nullToAbsent || upStep != null) {
      map['up_step'] = Variable<double>(upStep);
    }
    if (!nullToAbsent || downStep != null) {
      map['down_step'] = Variable<double>(downStep);
    }
    if (!nullToAbsent || buyOrderQty != null) {
      map['buy_order_qty'] = Variable<double>(buyOrderQty);
    }
    if (!nullToAbsent || sellOrderQty != null) {
      map['sell_order_qty'] = Variable<double>(sellOrderQty);
    }
    if (!nullToAbsent || holdingReturn != null) {
      map['holding_return'] = Variable<double>(holdingReturn);
    }
    if (!nullToAbsent || incrReturn != null) {
      map['incr_return'] = Variable<double>(incrReturn);
    }
    map['change_flag'] = Variable<String>(changeFlag);
    if (!nullToAbsent || oldValuesJson != null) {
      map['old_values_json'] = Variable<String>(oldValuesJson);
    }
    return map;
  }

  SuggestionItemsCompanion toCompanion(bool nullToAbsent) {
    return SuggestionItemsCompanion(
      id: Value(id),
      versionId: Value(versionId),
      code: Value(code),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      holder: holder == null && nullToAbsent
          ? const Value.absent()
          : Value(holder),
      channel: channel == null && nullToAbsent
          ? const Value.absent()
          : Value(channel),
      investType: investType == null && nullToAbsent
          ? const Value.absent()
          : Value(investType),
      upStep: upStep == null && nullToAbsent
          ? const Value.absent()
          : Value(upStep),
      downStep: downStep == null && nullToAbsent
          ? const Value.absent()
          : Value(downStep),
      buyOrderQty: buyOrderQty == null && nullToAbsent
          ? const Value.absent()
          : Value(buyOrderQty),
      sellOrderQty: sellOrderQty == null && nullToAbsent
          ? const Value.absent()
          : Value(sellOrderQty),
      holdingReturn: holdingReturn == null && nullToAbsent
          ? const Value.absent()
          : Value(holdingReturn),
      incrReturn: incrReturn == null && nullToAbsent
          ? const Value.absent()
          : Value(incrReturn),
      changeFlag: Value(changeFlag),
      oldValuesJson: oldValuesJson == null && nullToAbsent
          ? const Value.absent()
          : Value(oldValuesJson),
    );
  }

  factory SuggestionItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SuggestionItem(
      id: serializer.fromJson<int>(json['id']),
      versionId: serializer.fromJson<int>(json['versionId']),
      code: serializer.fromJson<String>(json['code']),
      name: serializer.fromJson<String?>(json['name']),
      holder: serializer.fromJson<String?>(json['holder']),
      channel: serializer.fromJson<String?>(json['channel']),
      investType: serializer.fromJson<String?>(json['investType']),
      upStep: serializer.fromJson<double?>(json['upStep']),
      downStep: serializer.fromJson<double?>(json['downStep']),
      buyOrderQty: serializer.fromJson<double?>(json['buyOrderQty']),
      sellOrderQty: serializer.fromJson<double?>(json['sellOrderQty']),
      holdingReturn: serializer.fromJson<double?>(json['holdingReturn']),
      incrReturn: serializer.fromJson<double?>(json['incrReturn']),
      changeFlag: serializer.fromJson<String>(json['changeFlag']),
      oldValuesJson: serializer.fromJson<String?>(json['oldValuesJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'versionId': serializer.toJson<int>(versionId),
      'code': serializer.toJson<String>(code),
      'name': serializer.toJson<String?>(name),
      'holder': serializer.toJson<String?>(holder),
      'channel': serializer.toJson<String?>(channel),
      'investType': serializer.toJson<String?>(investType),
      'upStep': serializer.toJson<double?>(upStep),
      'downStep': serializer.toJson<double?>(downStep),
      'buyOrderQty': serializer.toJson<double?>(buyOrderQty),
      'sellOrderQty': serializer.toJson<double?>(sellOrderQty),
      'holdingReturn': serializer.toJson<double?>(holdingReturn),
      'incrReturn': serializer.toJson<double?>(incrReturn),
      'changeFlag': serializer.toJson<String>(changeFlag),
      'oldValuesJson': serializer.toJson<String?>(oldValuesJson),
    };
  }

  SuggestionItem copyWith({
    int? id,
    int? versionId,
    String? code,
    Value<String?> name = const Value.absent(),
    Value<String?> holder = const Value.absent(),
    Value<String?> channel = const Value.absent(),
    Value<String?> investType = const Value.absent(),
    Value<double?> upStep = const Value.absent(),
    Value<double?> downStep = const Value.absent(),
    Value<double?> buyOrderQty = const Value.absent(),
    Value<double?> sellOrderQty = const Value.absent(),
    Value<double?> holdingReturn = const Value.absent(),
    Value<double?> incrReturn = const Value.absent(),
    String? changeFlag,
    Value<String?> oldValuesJson = const Value.absent(),
  }) => SuggestionItem(
    id: id ?? this.id,
    versionId: versionId ?? this.versionId,
    code: code ?? this.code,
    name: name.present ? name.value : this.name,
    holder: holder.present ? holder.value : this.holder,
    channel: channel.present ? channel.value : this.channel,
    investType: investType.present ? investType.value : this.investType,
    upStep: upStep.present ? upStep.value : this.upStep,
    downStep: downStep.present ? downStep.value : this.downStep,
    buyOrderQty: buyOrderQty.present ? buyOrderQty.value : this.buyOrderQty,
    sellOrderQty: sellOrderQty.present ? sellOrderQty.value : this.sellOrderQty,
    holdingReturn: holdingReturn.present
        ? holdingReturn.value
        : this.holdingReturn,
    incrReturn: incrReturn.present ? incrReturn.value : this.incrReturn,
    changeFlag: changeFlag ?? this.changeFlag,
    oldValuesJson: oldValuesJson.present
        ? oldValuesJson.value
        : this.oldValuesJson,
  );
  SuggestionItem copyWithCompanion(SuggestionItemsCompanion data) {
    return SuggestionItem(
      id: data.id.present ? data.id.value : this.id,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      holder: data.holder.present ? data.holder.value : this.holder,
      channel: data.channel.present ? data.channel.value : this.channel,
      investType: data.investType.present
          ? data.investType.value
          : this.investType,
      upStep: data.upStep.present ? data.upStep.value : this.upStep,
      downStep: data.downStep.present ? data.downStep.value : this.downStep,
      buyOrderQty: data.buyOrderQty.present
          ? data.buyOrderQty.value
          : this.buyOrderQty,
      sellOrderQty: data.sellOrderQty.present
          ? data.sellOrderQty.value
          : this.sellOrderQty,
      holdingReturn: data.holdingReturn.present
          ? data.holdingReturn.value
          : this.holdingReturn,
      incrReturn: data.incrReturn.present
          ? data.incrReturn.value
          : this.incrReturn,
      changeFlag: data.changeFlag.present
          ? data.changeFlag.value
          : this.changeFlag,
      oldValuesJson: data.oldValuesJson.present
          ? data.oldValuesJson.value
          : this.oldValuesJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SuggestionItem(')
          ..write('id: $id, ')
          ..write('versionId: $versionId, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('holder: $holder, ')
          ..write('channel: $channel, ')
          ..write('investType: $investType, ')
          ..write('upStep: $upStep, ')
          ..write('downStep: $downStep, ')
          ..write('buyOrderQty: $buyOrderQty, ')
          ..write('sellOrderQty: $sellOrderQty, ')
          ..write('holdingReturn: $holdingReturn, ')
          ..write('incrReturn: $incrReturn, ')
          ..write('changeFlag: $changeFlag, ')
          ..write('oldValuesJson: $oldValuesJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    versionId,
    code,
    name,
    holder,
    channel,
    investType,
    upStep,
    downStep,
    buyOrderQty,
    sellOrderQty,
    holdingReturn,
    incrReturn,
    changeFlag,
    oldValuesJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SuggestionItem &&
          other.id == this.id &&
          other.versionId == this.versionId &&
          other.code == this.code &&
          other.name == this.name &&
          other.holder == this.holder &&
          other.channel == this.channel &&
          other.investType == this.investType &&
          other.upStep == this.upStep &&
          other.downStep == this.downStep &&
          other.buyOrderQty == this.buyOrderQty &&
          other.sellOrderQty == this.sellOrderQty &&
          other.holdingReturn == this.holdingReturn &&
          other.incrReturn == this.incrReturn &&
          other.changeFlag == this.changeFlag &&
          other.oldValuesJson == this.oldValuesJson);
}

class SuggestionItemsCompanion extends UpdateCompanion<SuggestionItem> {
  final Value<int> id;
  final Value<int> versionId;
  final Value<String> code;
  final Value<String?> name;
  final Value<String?> holder;
  final Value<String?> channel;
  final Value<String?> investType;
  final Value<double?> upStep;
  final Value<double?> downStep;
  final Value<double?> buyOrderQty;
  final Value<double?> sellOrderQty;
  final Value<double?> holdingReturn;
  final Value<double?> incrReturn;
  final Value<String> changeFlag;
  final Value<String?> oldValuesJson;
  const SuggestionItemsCompanion({
    this.id = const Value.absent(),
    this.versionId = const Value.absent(),
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.holder = const Value.absent(),
    this.channel = const Value.absent(),
    this.investType = const Value.absent(),
    this.upStep = const Value.absent(),
    this.downStep = const Value.absent(),
    this.buyOrderQty = const Value.absent(),
    this.sellOrderQty = const Value.absent(),
    this.holdingReturn = const Value.absent(),
    this.incrReturn = const Value.absent(),
    this.changeFlag = const Value.absent(),
    this.oldValuesJson = const Value.absent(),
  });
  SuggestionItemsCompanion.insert({
    this.id = const Value.absent(),
    required int versionId,
    required String code,
    this.name = const Value.absent(),
    this.holder = const Value.absent(),
    this.channel = const Value.absent(),
    this.investType = const Value.absent(),
    this.upStep = const Value.absent(),
    this.downStep = const Value.absent(),
    this.buyOrderQty = const Value.absent(),
    this.sellOrderQty = const Value.absent(),
    this.holdingReturn = const Value.absent(),
    this.incrReturn = const Value.absent(),
    this.changeFlag = const Value.absent(),
    this.oldValuesJson = const Value.absent(),
  }) : versionId = Value(versionId),
       code = Value(code);
  static Insertable<SuggestionItem> custom({
    Expression<int>? id,
    Expression<int>? versionId,
    Expression<String>? code,
    Expression<String>? name,
    Expression<String>? holder,
    Expression<String>? channel,
    Expression<String>? investType,
    Expression<double>? upStep,
    Expression<double>? downStep,
    Expression<double>? buyOrderQty,
    Expression<double>? sellOrderQty,
    Expression<double>? holdingReturn,
    Expression<double>? incrReturn,
    Expression<String>? changeFlag,
    Expression<String>? oldValuesJson,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (versionId != null) 'version_id': versionId,
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (holder != null) 'holder': holder,
      if (channel != null) 'channel': channel,
      if (investType != null) 'invest_type': investType,
      if (upStep != null) 'up_step': upStep,
      if (downStep != null) 'down_step': downStep,
      if (buyOrderQty != null) 'buy_order_qty': buyOrderQty,
      if (sellOrderQty != null) 'sell_order_qty': sellOrderQty,
      if (holdingReturn != null) 'holding_return': holdingReturn,
      if (incrReturn != null) 'incr_return': incrReturn,
      if (changeFlag != null) 'change_flag': changeFlag,
      if (oldValuesJson != null) 'old_values_json': oldValuesJson,
    });
  }

  SuggestionItemsCompanion copyWith({
    Value<int>? id,
    Value<int>? versionId,
    Value<String>? code,
    Value<String?>? name,
    Value<String?>? holder,
    Value<String?>? channel,
    Value<String?>? investType,
    Value<double?>? upStep,
    Value<double?>? downStep,
    Value<double?>? buyOrderQty,
    Value<double?>? sellOrderQty,
    Value<double?>? holdingReturn,
    Value<double?>? incrReturn,
    Value<String>? changeFlag,
    Value<String?>? oldValuesJson,
  }) {
    return SuggestionItemsCompanion(
      id: id ?? this.id,
      versionId: versionId ?? this.versionId,
      code: code ?? this.code,
      name: name ?? this.name,
      holder: holder ?? this.holder,
      channel: channel ?? this.channel,
      investType: investType ?? this.investType,
      upStep: upStep ?? this.upStep,
      downStep: downStep ?? this.downStep,
      buyOrderQty: buyOrderQty ?? this.buyOrderQty,
      sellOrderQty: sellOrderQty ?? this.sellOrderQty,
      holdingReturn: holdingReturn ?? this.holdingReturn,
      incrReturn: incrReturn ?? this.incrReturn,
      changeFlag: changeFlag ?? this.changeFlag,
      oldValuesJson: oldValuesJson ?? this.oldValuesJson,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<int>(versionId.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (holder.present) {
      map['holder'] = Variable<String>(holder.value);
    }
    if (channel.present) {
      map['channel'] = Variable<String>(channel.value);
    }
    if (investType.present) {
      map['invest_type'] = Variable<String>(investType.value);
    }
    if (upStep.present) {
      map['up_step'] = Variable<double>(upStep.value);
    }
    if (downStep.present) {
      map['down_step'] = Variable<double>(downStep.value);
    }
    if (buyOrderQty.present) {
      map['buy_order_qty'] = Variable<double>(buyOrderQty.value);
    }
    if (sellOrderQty.present) {
      map['sell_order_qty'] = Variable<double>(sellOrderQty.value);
    }
    if (holdingReturn.present) {
      map['holding_return'] = Variable<double>(holdingReturn.value);
    }
    if (incrReturn.present) {
      map['incr_return'] = Variable<double>(incrReturn.value);
    }
    if (changeFlag.present) {
      map['change_flag'] = Variable<String>(changeFlag.value);
    }
    if (oldValuesJson.present) {
      map['old_values_json'] = Variable<String>(oldValuesJson.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SuggestionItemsCompanion(')
          ..write('id: $id, ')
          ..write('versionId: $versionId, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('holder: $holder, ')
          ..write('channel: $channel, ')
          ..write('investType: $investType, ')
          ..write('upStep: $upStep, ')
          ..write('downStep: $downStep, ')
          ..write('buyOrderQty: $buyOrderQty, ')
          ..write('sellOrderQty: $sellOrderQty, ')
          ..write('holdingReturn: $holdingReturn, ')
          ..write('incrReturn: $incrReturn, ')
          ..write('changeFlag: $changeFlag, ')
          ..write('oldValuesJson: $oldValuesJson')
          ..write(')'))
        .toString();
  }
}

class $CalcStatesTable extends CalcStates
    with TableInfo<$CalcStatesTable, CalcState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalcStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _layerMeta = const VerificationMeta('layer');
  @override
  late final GeneratedColumn<String> layer = GeneratedColumn<String>(
    'layer',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastDateMeta = const VerificationMeta(
    'lastDate',
  );
  @override
  late final GeneratedColumn<String> lastDate = GeneratedColumn<String>(
    'last_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastRunAtMeta = const VerificationMeta(
    'lastRunAt',
  );
  @override
  late final GeneratedColumn<String> lastRunAt = GeneratedColumn<String>(
    'last_run_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('idle'),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    layer,
    lastDate,
    lastRunAt,
    status,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calc_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<CalcState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('layer')) {
      context.handle(
        _layerMeta,
        layer.isAcceptableOrUnknown(data['layer']!, _layerMeta),
      );
    } else if (isInserting) {
      context.missing(_layerMeta);
    }
    if (data.containsKey('last_date')) {
      context.handle(
        _lastDateMeta,
        lastDate.isAcceptableOrUnknown(data['last_date']!, _lastDateMeta),
      );
    }
    if (data.containsKey('last_run_at')) {
      context.handle(
        _lastRunAtMeta,
        lastRunAt.isAcceptableOrUnknown(data['last_run_at']!, _lastRunAtMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {layer};
  @override
  CalcState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CalcState(
      layer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}layer'],
      )!,
      lastDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_date'],
      ),
      lastRunAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_run_at'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $CalcStatesTable createAlias(String alias) {
    return $CalcStatesTable(attachedDatabase, alias);
  }
}

class CalcState extends DataClass implements Insertable<CalcState> {
  /// 层：L0 / L1 / L2 / L3 / L4 / L5 / L6
  final String layer;
  final String? lastDate;
  final String? lastRunAt;
  final String status;
  final String? note;
  const CalcState({
    required this.layer,
    this.lastDate,
    this.lastRunAt,
    required this.status,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['layer'] = Variable<String>(layer);
    if (!nullToAbsent || lastDate != null) {
      map['last_date'] = Variable<String>(lastDate);
    }
    if (!nullToAbsent || lastRunAt != null) {
      map['last_run_at'] = Variable<String>(lastRunAt);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  CalcStatesCompanion toCompanion(bool nullToAbsent) {
    return CalcStatesCompanion(
      layer: Value(layer),
      lastDate: lastDate == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDate),
      lastRunAt: lastRunAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastRunAt),
      status: Value(status),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory CalcState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CalcState(
      layer: serializer.fromJson<String>(json['layer']),
      lastDate: serializer.fromJson<String?>(json['lastDate']),
      lastRunAt: serializer.fromJson<String?>(json['lastRunAt']),
      status: serializer.fromJson<String>(json['status']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'layer': serializer.toJson<String>(layer),
      'lastDate': serializer.toJson<String?>(lastDate),
      'lastRunAt': serializer.toJson<String?>(lastRunAt),
      'status': serializer.toJson<String>(status),
      'note': serializer.toJson<String?>(note),
    };
  }

  CalcState copyWith({
    String? layer,
    Value<String?> lastDate = const Value.absent(),
    Value<String?> lastRunAt = const Value.absent(),
    String? status,
    Value<String?> note = const Value.absent(),
  }) => CalcState(
    layer: layer ?? this.layer,
    lastDate: lastDate.present ? lastDate.value : this.lastDate,
    lastRunAt: lastRunAt.present ? lastRunAt.value : this.lastRunAt,
    status: status ?? this.status,
    note: note.present ? note.value : this.note,
  );
  CalcState copyWithCompanion(CalcStatesCompanion data) {
    return CalcState(
      layer: data.layer.present ? data.layer.value : this.layer,
      lastDate: data.lastDate.present ? data.lastDate.value : this.lastDate,
      lastRunAt: data.lastRunAt.present ? data.lastRunAt.value : this.lastRunAt,
      status: data.status.present ? data.status.value : this.status,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CalcState(')
          ..write('layer: $layer, ')
          ..write('lastDate: $lastDate, ')
          ..write('lastRunAt: $lastRunAt, ')
          ..write('status: $status, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(layer, lastDate, lastRunAt, status, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CalcState &&
          other.layer == this.layer &&
          other.lastDate == this.lastDate &&
          other.lastRunAt == this.lastRunAt &&
          other.status == this.status &&
          other.note == this.note);
}

class CalcStatesCompanion extends UpdateCompanion<CalcState> {
  final Value<String> layer;
  final Value<String?> lastDate;
  final Value<String?> lastRunAt;
  final Value<String> status;
  final Value<String?> note;
  final Value<int> rowid;
  const CalcStatesCompanion({
    this.layer = const Value.absent(),
    this.lastDate = const Value.absent(),
    this.lastRunAt = const Value.absent(),
    this.status = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CalcStatesCompanion.insert({
    required String layer,
    this.lastDate = const Value.absent(),
    this.lastRunAt = const Value.absent(),
    this.status = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : layer = Value(layer);
  static Insertable<CalcState> custom({
    Expression<String>? layer,
    Expression<String>? lastDate,
    Expression<String>? lastRunAt,
    Expression<String>? status,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (layer != null) 'layer': layer,
      if (lastDate != null) 'last_date': lastDate,
      if (lastRunAt != null) 'last_run_at': lastRunAt,
      if (status != null) 'status': status,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CalcStatesCompanion copyWith({
    Value<String>? layer,
    Value<String?>? lastDate,
    Value<String?>? lastRunAt,
    Value<String>? status,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return CalcStatesCompanion(
      layer: layer ?? this.layer,
      lastDate: lastDate ?? this.lastDate,
      lastRunAt: lastRunAt ?? this.lastRunAt,
      status: status ?? this.status,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (layer.present) {
      map['layer'] = Variable<String>(layer.value);
    }
    if (lastDate.present) {
      map['last_date'] = Variable<String>(lastDate.value);
    }
    if (lastRunAt.present) {
      map['last_run_at'] = Variable<String>(lastRunAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalcStatesCompanion(')
          ..write('layer: $layer, ')
          ..write('lastDate: $lastDate, ')
          ..write('lastRunAt: $lastRunAt, ')
          ..write('status: $status, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecalcQueueTable extends RecalcQueue
    with TableInfo<$RecalcQueueTable, RecalcQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecalcQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _layerMeta = const VerificationMeta('layer');
  @override
  late final GeneratedColumn<String> layer = GeneratedColumn<String>(
    'layer',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromDateMeta = const VerificationMeta(
    'fromDate',
  );
  @override
  late final GeneratedColumn<String> fromDate = GeneratedColumn<String>(
    'from_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('queued'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    layer,
    scope,
    fromDate,
    reason,
    state,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recalc_queue';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecalcQueueData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('layer')) {
      context.handle(
        _layerMeta,
        layer.isAcceptableOrUnknown(data['layer']!, _layerMeta),
      );
    } else if (isInserting) {
      context.missing(_layerMeta);
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeMeta);
    }
    if (data.containsKey('from_date')) {
      context.handle(
        _fromDateMeta,
        fromDate.isAcceptableOrUnknown(data['from_date']!, _fromDateMeta),
      );
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecalcQueueData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecalcQueueData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      layer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}layer'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      )!,
      fromDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}from_date'],
      ),
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      ),
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      ),
    );
  }

  @override
  $RecalcQueueTable createAlias(String alias) {
    return $RecalcQueueTable(attachedDatabase, alias);
  }
}

class RecalcQueueData extends DataClass implements Insertable<RecalcQueueData> {
  final int id;
  final String layer;

  /// 标的/账户，或 'all'
  final String scope;
  final String? fromDate;
  final String? reason;

  /// queued / running / done / failed
  final String state;
  final String createdAt;
  final String? updatedAt;
  const RecalcQueueData({
    required this.id,
    required this.layer,
    required this.scope,
    this.fromDate,
    this.reason,
    required this.state,
    required this.createdAt,
    this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['layer'] = Variable<String>(layer);
    map['scope'] = Variable<String>(scope);
    if (!nullToAbsent || fromDate != null) {
      map['from_date'] = Variable<String>(fromDate);
    }
    if (!nullToAbsent || reason != null) {
      map['reason'] = Variable<String>(reason);
    }
    map['state'] = Variable<String>(state);
    map['created_at'] = Variable<String>(createdAt);
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<String>(updatedAt);
    }
    return map;
  }

  RecalcQueueCompanion toCompanion(bool nullToAbsent) {
    return RecalcQueueCompanion(
      id: Value(id),
      layer: Value(layer),
      scope: Value(scope),
      fromDate: fromDate == null && nullToAbsent
          ? const Value.absent()
          : Value(fromDate),
      reason: reason == null && nullToAbsent
          ? const Value.absent()
          : Value(reason),
      state: Value(state),
      createdAt: Value(createdAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
    );
  }

  factory RecalcQueueData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecalcQueueData(
      id: serializer.fromJson<int>(json['id']),
      layer: serializer.fromJson<String>(json['layer']),
      scope: serializer.fromJson<String>(json['scope']),
      fromDate: serializer.fromJson<String?>(json['fromDate']),
      reason: serializer.fromJson<String?>(json['reason']),
      state: serializer.fromJson<String>(json['state']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      updatedAt: serializer.fromJson<String?>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'layer': serializer.toJson<String>(layer),
      'scope': serializer.toJson<String>(scope),
      'fromDate': serializer.toJson<String?>(fromDate),
      'reason': serializer.toJson<String?>(reason),
      'state': serializer.toJson<String>(state),
      'createdAt': serializer.toJson<String>(createdAt),
      'updatedAt': serializer.toJson<String?>(updatedAt),
    };
  }

  RecalcQueueData copyWith({
    int? id,
    String? layer,
    String? scope,
    Value<String?> fromDate = const Value.absent(),
    Value<String?> reason = const Value.absent(),
    String? state,
    String? createdAt,
    Value<String?> updatedAt = const Value.absent(),
  }) => RecalcQueueData(
    id: id ?? this.id,
    layer: layer ?? this.layer,
    scope: scope ?? this.scope,
    fromDate: fromDate.present ? fromDate.value : this.fromDate,
    reason: reason.present ? reason.value : this.reason,
    state: state ?? this.state,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
  );
  RecalcQueueData copyWithCompanion(RecalcQueueCompanion data) {
    return RecalcQueueData(
      id: data.id.present ? data.id.value : this.id,
      layer: data.layer.present ? data.layer.value : this.layer,
      scope: data.scope.present ? data.scope.value : this.scope,
      fromDate: data.fromDate.present ? data.fromDate.value : this.fromDate,
      reason: data.reason.present ? data.reason.value : this.reason,
      state: data.state.present ? data.state.value : this.state,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecalcQueueData(')
          ..write('id: $id, ')
          ..write('layer: $layer, ')
          ..write('scope: $scope, ')
          ..write('fromDate: $fromDate, ')
          ..write('reason: $reason, ')
          ..write('state: $state, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    layer,
    scope,
    fromDate,
    reason,
    state,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecalcQueueData &&
          other.id == this.id &&
          other.layer == this.layer &&
          other.scope == this.scope &&
          other.fromDate == this.fromDate &&
          other.reason == this.reason &&
          other.state == this.state &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class RecalcQueueCompanion extends UpdateCompanion<RecalcQueueData> {
  final Value<int> id;
  final Value<String> layer;
  final Value<String> scope;
  final Value<String?> fromDate;
  final Value<String?> reason;
  final Value<String> state;
  final Value<String> createdAt;
  final Value<String?> updatedAt;
  const RecalcQueueCompanion({
    this.id = const Value.absent(),
    this.layer = const Value.absent(),
    this.scope = const Value.absent(),
    this.fromDate = const Value.absent(),
    this.reason = const Value.absent(),
    this.state = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  RecalcQueueCompanion.insert({
    this.id = const Value.absent(),
    required String layer,
    required String scope,
    this.fromDate = const Value.absent(),
    this.reason = const Value.absent(),
    this.state = const Value.absent(),
    required String createdAt,
    this.updatedAt = const Value.absent(),
  }) : layer = Value(layer),
       scope = Value(scope),
       createdAt = Value(createdAt);
  static Insertable<RecalcQueueData> custom({
    Expression<int>? id,
    Expression<String>? layer,
    Expression<String>? scope,
    Expression<String>? fromDate,
    Expression<String>? reason,
    Expression<String>? state,
    Expression<String>? createdAt,
    Expression<String>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (layer != null) 'layer': layer,
      if (scope != null) 'scope': scope,
      if (fromDate != null) 'from_date': fromDate,
      if (reason != null) 'reason': reason,
      if (state != null) 'state': state,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  RecalcQueueCompanion copyWith({
    Value<int>? id,
    Value<String>? layer,
    Value<String>? scope,
    Value<String?>? fromDate,
    Value<String?>? reason,
    Value<String>? state,
    Value<String>? createdAt,
    Value<String?>? updatedAt,
  }) {
    return RecalcQueueCompanion(
      id: id ?? this.id,
      layer: layer ?? this.layer,
      scope: scope ?? this.scope,
      fromDate: fromDate ?? this.fromDate,
      reason: reason ?? this.reason,
      state: state ?? this.state,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (layer.present) {
      map['layer'] = Variable<String>(layer.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (fromDate.present) {
      map['from_date'] = Variable<String>(fromDate.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecalcQueueCompanion(')
          ..write('id: $id, ')
          ..write('layer: $layer, ')
          ..write('scope: $scope, ')
          ..write('fromDate: $fromDate, ')
          ..write('reason: $reason, ')
          ..write('state: $state, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $SyncLogsTable extends SyncLogs with TableInfo<$SyncLogsTable, SyncLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetMeta = const VerificationMeta('target');
  @override
  late final GeneratedColumn<String> target = GeneratedColumn<String>(
    'target',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<String> startedAt = GeneratedColumn<String>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<String> finishedAt = GeneratedColumn<String>(
    'finished_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rowsMeta = const VerificationMeta('rows');
  @override
  late final GeneratedColumn<int> rows = GeneratedColumn<int>(
    'rows',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _okMeta = const VerificationMeta('ok');
  @override
  late final GeneratedColumn<bool> ok = GeneratedColumn<bool>(
    'ok',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("ok" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _messageMeta = const VerificationMeta(
    'message',
  );
  @override
  late final GeneratedColumn<String> message = GeneratedColumn<String>(
    'message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    target,
    startedAt,
    finishedAt,
    rows,
    ok,
    message,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('target')) {
      context.handle(
        _targetMeta,
        target.isAcceptableOrUnknown(data['target']!, _targetMeta),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    }
    if (data.containsKey('rows')) {
      context.handle(
        _rowsMeta,
        rows.isAcceptableOrUnknown(data['rows']!, _rowsMeta),
      );
    }
    if (data.containsKey('ok')) {
      context.handle(_okMeta, ok.isAcceptableOrUnknown(data['ok']!, _okMeta));
    }
    if (data.containsKey('message')) {
      context.handle(
        _messageMeta,
        message.isAcceptableOrUnknown(data['message']!, _messageMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      target: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}started_at'],
      )!,
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}finished_at'],
      ),
      rows: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rows'],
      ),
      ok: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}ok'],
      )!,
      message: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message'],
      ),
    );
  }

  @override
  $SyncLogsTable createAlias(String alias) {
    return $SyncLogsTable(attachedDatabase, alias);
  }
}

class SyncLog extends DataClass implements Insertable<SyncLog> {
  final int id;
  final String kind;
  final String? target;
  final String startedAt;
  final String? finishedAt;
  final int? rows;
  final bool ok;
  final String? message;
  const SyncLog({
    required this.id,
    required this.kind,
    this.target,
    required this.startedAt,
    this.finishedAt,
    this.rows,
    required this.ok,
    this.message,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || target != null) {
      map['target'] = Variable<String>(target);
    }
    map['started_at'] = Variable<String>(startedAt);
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<String>(finishedAt);
    }
    if (!nullToAbsent || rows != null) {
      map['rows'] = Variable<int>(rows);
    }
    map['ok'] = Variable<bool>(ok);
    if (!nullToAbsent || message != null) {
      map['message'] = Variable<String>(message);
    }
    return map;
  }

  SyncLogsCompanion toCompanion(bool nullToAbsent) {
    return SyncLogsCompanion(
      id: Value(id),
      kind: Value(kind),
      target: target == null && nullToAbsent
          ? const Value.absent()
          : Value(target),
      startedAt: Value(startedAt),
      finishedAt: finishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedAt),
      rows: rows == null && nullToAbsent ? const Value.absent() : Value(rows),
      ok: Value(ok),
      message: message == null && nullToAbsent
          ? const Value.absent()
          : Value(message),
    );
  }

  factory SyncLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncLog(
      id: serializer.fromJson<int>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      target: serializer.fromJson<String?>(json['target']),
      startedAt: serializer.fromJson<String>(json['startedAt']),
      finishedAt: serializer.fromJson<String?>(json['finishedAt']),
      rows: serializer.fromJson<int?>(json['rows']),
      ok: serializer.fromJson<bool>(json['ok']),
      message: serializer.fromJson<String?>(json['message']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'kind': serializer.toJson<String>(kind),
      'target': serializer.toJson<String?>(target),
      'startedAt': serializer.toJson<String>(startedAt),
      'finishedAt': serializer.toJson<String?>(finishedAt),
      'rows': serializer.toJson<int?>(rows),
      'ok': serializer.toJson<bool>(ok),
      'message': serializer.toJson<String?>(message),
    };
  }

  SyncLog copyWith({
    int? id,
    String? kind,
    Value<String?> target = const Value.absent(),
    String? startedAt,
    Value<String?> finishedAt = const Value.absent(),
    Value<int?> rows = const Value.absent(),
    bool? ok,
    Value<String?> message = const Value.absent(),
  }) => SyncLog(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    target: target.present ? target.value : this.target,
    startedAt: startedAt ?? this.startedAt,
    finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
    rows: rows.present ? rows.value : this.rows,
    ok: ok ?? this.ok,
    message: message.present ? message.value : this.message,
  );
  SyncLog copyWithCompanion(SyncLogsCompanion data) {
    return SyncLog(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      target: data.target.present ? data.target.value : this.target,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
      rows: data.rows.present ? data.rows.value : this.rows,
      ok: data.ok.present ? data.ok.value : this.ok,
      message: data.message.present ? data.message.value : this.message,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncLog(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('target: $target, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('rows: $rows, ')
          ..write('ok: $ok, ')
          ..write('message: $message')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, kind, target, startedAt, finishedAt, rows, ok, message);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncLog &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.target == this.target &&
          other.startedAt == this.startedAt &&
          other.finishedAt == this.finishedAt &&
          other.rows == this.rows &&
          other.ok == this.ok &&
          other.message == this.message);
}

class SyncLogsCompanion extends UpdateCompanion<SyncLog> {
  final Value<int> id;
  final Value<String> kind;
  final Value<String?> target;
  final Value<String> startedAt;
  final Value<String?> finishedAt;
  final Value<int?> rows;
  final Value<bool> ok;
  final Value<String?> message;
  const SyncLogsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.target = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.rows = const Value.absent(),
    this.ok = const Value.absent(),
    this.message = const Value.absent(),
  });
  SyncLogsCompanion.insert({
    this.id = const Value.absent(),
    required String kind,
    this.target = const Value.absent(),
    required String startedAt,
    this.finishedAt = const Value.absent(),
    this.rows = const Value.absent(),
    this.ok = const Value.absent(),
    this.message = const Value.absent(),
  }) : kind = Value(kind),
       startedAt = Value(startedAt);
  static Insertable<SyncLog> custom({
    Expression<int>? id,
    Expression<String>? kind,
    Expression<String>? target,
    Expression<String>? startedAt,
    Expression<String>? finishedAt,
    Expression<int>? rows,
    Expression<bool>? ok,
    Expression<String>? message,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (target != null) 'target': target,
      if (startedAt != null) 'started_at': startedAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (rows != null) 'rows': rows,
      if (ok != null) 'ok': ok,
      if (message != null) 'message': message,
    });
  }

  SyncLogsCompanion copyWith({
    Value<int>? id,
    Value<String>? kind,
    Value<String?>? target,
    Value<String>? startedAt,
    Value<String?>? finishedAt,
    Value<int?>? rows,
    Value<bool>? ok,
    Value<String?>? message,
  }) {
    return SyncLogsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      target: target ?? this.target,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      rows: rows ?? this.rows,
      ok: ok ?? this.ok,
      message: message ?? this.message,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (target.present) {
      map['target'] = Variable<String>(target.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<String>(startedAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<String>(finishedAt.value);
    }
    if (rows.present) {
      map['rows'] = Variable<int>(rows.value);
    }
    if (ok.present) {
      map['ok'] = Variable<bool>(ok.value);
    }
    if (message.present) {
      map['message'] = Variable<String>(message.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncLogsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('target: $target, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('rows: $rows, ')
          ..write('ok: $ok, ')
          ..write('message: $message')
          ..write(')'))
        .toString();
  }
}

class $ImportBatchesTable extends ImportBatches
    with TableInfo<$ImportBatchesTable, ImportBatche> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ImportBatchesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceFileMeta = const VerificationMeta(
    'sourceFile',
  );
  @override
  late final GeneratedColumn<String> sourceFile = GeneratedColumn<String>(
    'source_file',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<String> startedAt = GeneratedColumn<String>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<String> finishedAt = GeneratedColumn<String>(
    'finished_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalRowsMeta = const VerificationMeta(
    'totalRows',
  );
  @override
  late final GeneratedColumn<int> totalRows = GeneratedColumn<int>(
    'total_rows',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _insertedRowsMeta = const VerificationMeta(
    'insertedRows',
  );
  @override
  late final GeneratedColumn<int> insertedRows = GeneratedColumn<int>(
    'inserted_rows',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedRowsMeta = const VerificationMeta(
    'updatedRows',
  );
  @override
  late final GeneratedColumn<int> updatedRows = GeneratedColumn<int>(
    'updated_rows',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _skippedRowsMeta = const VerificationMeta(
    'skippedRows',
  );
  @override
  late final GeneratedColumn<int> skippedRows = GeneratedColumn<int>(
    'skipped_rows',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _okMeta = const VerificationMeta('ok');
  @override
  late final GeneratedColumn<bool> ok = GeneratedColumn<bool>(
    'ok',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("ok" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _messageMeta = const VerificationMeta(
    'message',
  );
  @override
  late final GeneratedColumn<String> message = GeneratedColumn<String>(
    'message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    sourceFile,
    startedAt,
    finishedAt,
    totalRows,
    insertedRows,
    updatedRows,
    skippedRows,
    ok,
    message,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'import_batches';
  @override
  VerificationContext validateIntegrity(
    Insertable<ImportBatche> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('source_file')) {
      context.handle(
        _sourceFileMeta,
        sourceFile.isAcceptableOrUnknown(data['source_file']!, _sourceFileMeta),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    }
    if (data.containsKey('total_rows')) {
      context.handle(
        _totalRowsMeta,
        totalRows.isAcceptableOrUnknown(data['total_rows']!, _totalRowsMeta),
      );
    }
    if (data.containsKey('inserted_rows')) {
      context.handle(
        _insertedRowsMeta,
        insertedRows.isAcceptableOrUnknown(
          data['inserted_rows']!,
          _insertedRowsMeta,
        ),
      );
    }
    if (data.containsKey('updated_rows')) {
      context.handle(
        _updatedRowsMeta,
        updatedRows.isAcceptableOrUnknown(
          data['updated_rows']!,
          _updatedRowsMeta,
        ),
      );
    }
    if (data.containsKey('skipped_rows')) {
      context.handle(
        _skippedRowsMeta,
        skippedRows.isAcceptableOrUnknown(
          data['skipped_rows']!,
          _skippedRowsMeta,
        ),
      );
    }
    if (data.containsKey('ok')) {
      context.handle(_okMeta, ok.isAcceptableOrUnknown(data['ok']!, _okMeta));
    }
    if (data.containsKey('message')) {
      context.handle(
        _messageMeta,
        message.isAcceptableOrUnknown(data['message']!, _messageMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ImportBatche map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImportBatche(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      sourceFile: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_file'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}started_at'],
      )!,
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}finished_at'],
      ),
      totalRows: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_rows'],
      ),
      insertedRows: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}inserted_rows'],
      ),
      updatedRows: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_rows'],
      ),
      skippedRows: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}skipped_rows'],
      ),
      ok: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}ok'],
      )!,
      message: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message'],
      ),
    );
  }

  @override
  $ImportBatchesTable createAlias(String alias) {
    return $ImportBatchesTable(attachedDatabase, alias);
  }
}

class ImportBatche extends DataClass implements Insertable<ImportBatche> {
  final String id;
  final String kind;
  final String? sourceFile;
  final String startedAt;
  final String? finishedAt;
  final int? totalRows;
  final int? insertedRows;
  final int? updatedRows;
  final int? skippedRows;
  final bool ok;
  final String? message;
  const ImportBatche({
    required this.id,
    required this.kind,
    this.sourceFile,
    required this.startedAt,
    this.finishedAt,
    this.totalRows,
    this.insertedRows,
    this.updatedRows,
    this.skippedRows,
    required this.ok,
    this.message,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || sourceFile != null) {
      map['source_file'] = Variable<String>(sourceFile);
    }
    map['started_at'] = Variable<String>(startedAt);
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<String>(finishedAt);
    }
    if (!nullToAbsent || totalRows != null) {
      map['total_rows'] = Variable<int>(totalRows);
    }
    if (!nullToAbsent || insertedRows != null) {
      map['inserted_rows'] = Variable<int>(insertedRows);
    }
    if (!nullToAbsent || updatedRows != null) {
      map['updated_rows'] = Variable<int>(updatedRows);
    }
    if (!nullToAbsent || skippedRows != null) {
      map['skipped_rows'] = Variable<int>(skippedRows);
    }
    map['ok'] = Variable<bool>(ok);
    if (!nullToAbsent || message != null) {
      map['message'] = Variable<String>(message);
    }
    return map;
  }

  ImportBatchesCompanion toCompanion(bool nullToAbsent) {
    return ImportBatchesCompanion(
      id: Value(id),
      kind: Value(kind),
      sourceFile: sourceFile == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceFile),
      startedAt: Value(startedAt),
      finishedAt: finishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedAt),
      totalRows: totalRows == null && nullToAbsent
          ? const Value.absent()
          : Value(totalRows),
      insertedRows: insertedRows == null && nullToAbsent
          ? const Value.absent()
          : Value(insertedRows),
      updatedRows: updatedRows == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedRows),
      skippedRows: skippedRows == null && nullToAbsent
          ? const Value.absent()
          : Value(skippedRows),
      ok: Value(ok),
      message: message == null && nullToAbsent
          ? const Value.absent()
          : Value(message),
    );
  }

  factory ImportBatche.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImportBatche(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      sourceFile: serializer.fromJson<String?>(json['sourceFile']),
      startedAt: serializer.fromJson<String>(json['startedAt']),
      finishedAt: serializer.fromJson<String?>(json['finishedAt']),
      totalRows: serializer.fromJson<int?>(json['totalRows']),
      insertedRows: serializer.fromJson<int?>(json['insertedRows']),
      updatedRows: serializer.fromJson<int?>(json['updatedRows']),
      skippedRows: serializer.fromJson<int?>(json['skippedRows']),
      ok: serializer.fromJson<bool>(json['ok']),
      message: serializer.fromJson<String?>(json['message']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'sourceFile': serializer.toJson<String?>(sourceFile),
      'startedAt': serializer.toJson<String>(startedAt),
      'finishedAt': serializer.toJson<String?>(finishedAt),
      'totalRows': serializer.toJson<int?>(totalRows),
      'insertedRows': serializer.toJson<int?>(insertedRows),
      'updatedRows': serializer.toJson<int?>(updatedRows),
      'skippedRows': serializer.toJson<int?>(skippedRows),
      'ok': serializer.toJson<bool>(ok),
      'message': serializer.toJson<String?>(message),
    };
  }

  ImportBatche copyWith({
    String? id,
    String? kind,
    Value<String?> sourceFile = const Value.absent(),
    String? startedAt,
    Value<String?> finishedAt = const Value.absent(),
    Value<int?> totalRows = const Value.absent(),
    Value<int?> insertedRows = const Value.absent(),
    Value<int?> updatedRows = const Value.absent(),
    Value<int?> skippedRows = const Value.absent(),
    bool? ok,
    Value<String?> message = const Value.absent(),
  }) => ImportBatche(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    sourceFile: sourceFile.present ? sourceFile.value : this.sourceFile,
    startedAt: startedAt ?? this.startedAt,
    finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
    totalRows: totalRows.present ? totalRows.value : this.totalRows,
    insertedRows: insertedRows.present ? insertedRows.value : this.insertedRows,
    updatedRows: updatedRows.present ? updatedRows.value : this.updatedRows,
    skippedRows: skippedRows.present ? skippedRows.value : this.skippedRows,
    ok: ok ?? this.ok,
    message: message.present ? message.value : this.message,
  );
  ImportBatche copyWithCompanion(ImportBatchesCompanion data) {
    return ImportBatche(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      sourceFile: data.sourceFile.present
          ? data.sourceFile.value
          : this.sourceFile,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
      totalRows: data.totalRows.present ? data.totalRows.value : this.totalRows,
      insertedRows: data.insertedRows.present
          ? data.insertedRows.value
          : this.insertedRows,
      updatedRows: data.updatedRows.present
          ? data.updatedRows.value
          : this.updatedRows,
      skippedRows: data.skippedRows.present
          ? data.skippedRows.value
          : this.skippedRows,
      ok: data.ok.present ? data.ok.value : this.ok,
      message: data.message.present ? data.message.value : this.message,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImportBatche(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('sourceFile: $sourceFile, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('totalRows: $totalRows, ')
          ..write('insertedRows: $insertedRows, ')
          ..write('updatedRows: $updatedRows, ')
          ..write('skippedRows: $skippedRows, ')
          ..write('ok: $ok, ')
          ..write('message: $message')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    sourceFile,
    startedAt,
    finishedAt,
    totalRows,
    insertedRows,
    updatedRows,
    skippedRows,
    ok,
    message,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImportBatche &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.sourceFile == this.sourceFile &&
          other.startedAt == this.startedAt &&
          other.finishedAt == this.finishedAt &&
          other.totalRows == this.totalRows &&
          other.insertedRows == this.insertedRows &&
          other.updatedRows == this.updatedRows &&
          other.skippedRows == this.skippedRows &&
          other.ok == this.ok &&
          other.message == this.message);
}

class ImportBatchesCompanion extends UpdateCompanion<ImportBatche> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String?> sourceFile;
  final Value<String> startedAt;
  final Value<String?> finishedAt;
  final Value<int?> totalRows;
  final Value<int?> insertedRows;
  final Value<int?> updatedRows;
  final Value<int?> skippedRows;
  final Value<bool> ok;
  final Value<String?> message;
  final Value<int> rowid;
  const ImportBatchesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.sourceFile = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.totalRows = const Value.absent(),
    this.insertedRows = const Value.absent(),
    this.updatedRows = const Value.absent(),
    this.skippedRows = const Value.absent(),
    this.ok = const Value.absent(),
    this.message = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ImportBatchesCompanion.insert({
    required String id,
    required String kind,
    this.sourceFile = const Value.absent(),
    required String startedAt,
    this.finishedAt = const Value.absent(),
    this.totalRows = const Value.absent(),
    this.insertedRows = const Value.absent(),
    this.updatedRows = const Value.absent(),
    this.skippedRows = const Value.absent(),
    this.ok = const Value.absent(),
    this.message = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       startedAt = Value(startedAt);
  static Insertable<ImportBatche> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? sourceFile,
    Expression<String>? startedAt,
    Expression<String>? finishedAt,
    Expression<int>? totalRows,
    Expression<int>? insertedRows,
    Expression<int>? updatedRows,
    Expression<int>? skippedRows,
    Expression<bool>? ok,
    Expression<String>? message,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (sourceFile != null) 'source_file': sourceFile,
      if (startedAt != null) 'started_at': startedAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (totalRows != null) 'total_rows': totalRows,
      if (insertedRows != null) 'inserted_rows': insertedRows,
      if (updatedRows != null) 'updated_rows': updatedRows,
      if (skippedRows != null) 'skipped_rows': skippedRows,
      if (ok != null) 'ok': ok,
      if (message != null) 'message': message,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ImportBatchesCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String?>? sourceFile,
    Value<String>? startedAt,
    Value<String?>? finishedAt,
    Value<int?>? totalRows,
    Value<int?>? insertedRows,
    Value<int?>? updatedRows,
    Value<int?>? skippedRows,
    Value<bool>? ok,
    Value<String?>? message,
    Value<int>? rowid,
  }) {
    return ImportBatchesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      sourceFile: sourceFile ?? this.sourceFile,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      totalRows: totalRows ?? this.totalRows,
      insertedRows: insertedRows ?? this.insertedRows,
      updatedRows: updatedRows ?? this.updatedRows,
      skippedRows: skippedRows ?? this.skippedRows,
      ok: ok ?? this.ok,
      message: message ?? this.message,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (sourceFile.present) {
      map['source_file'] = Variable<String>(sourceFile.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<String>(startedAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<String>(finishedAt.value);
    }
    if (totalRows.present) {
      map['total_rows'] = Variable<int>(totalRows.value);
    }
    if (insertedRows.present) {
      map['inserted_rows'] = Variable<int>(insertedRows.value);
    }
    if (updatedRows.present) {
      map['updated_rows'] = Variable<int>(updatedRows.value);
    }
    if (skippedRows.present) {
      map['skipped_rows'] = Variable<int>(skippedRows.value);
    }
    if (ok.present) {
      map['ok'] = Variable<bool>(ok.value);
    }
    if (message.present) {
      map['message'] = Variable<String>(message.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ImportBatchesCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('sourceFile: $sourceFile, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('totalRows: $totalRows, ')
          ..write('insertedRows: $insertedRows, ')
          ..write('updatedRows: $updatedRows, ')
          ..write('skippedRows: $skippedRows, ')
          ..write('ok: $ok, ')
          ..write('message: $message, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppMetaTable extends AppMeta with TableInfo<$AppMetaTable, AppMetaData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppMetaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppMetaData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppMetaData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppMetaData(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppMetaTable createAlias(String alias) {
    return $AppMetaTable(attachedDatabase, alias);
  }
}

class AppMetaData extends DataClass implements Insertable<AppMetaData> {
  final String key;
  final String value;
  const AppMetaData({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppMetaCompanion toCompanion(bool nullToAbsent) {
    return AppMetaCompanion(key: Value(key), value: Value(value));
  }

  factory AppMetaData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppMetaData(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppMetaData copyWith({String? key, String? value}) =>
      AppMetaData(key: key ?? this.key, value: value ?? this.value);
  AppMetaData copyWithCompanion(AppMetaCompanion data) {
    return AppMetaData(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppMetaData(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppMetaData &&
          other.key == this.key &&
          other.value == this.value);
}

class AppMetaCompanion extends UpdateCompanion<AppMetaData> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppMetaCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppMetaCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppMetaData> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppMetaCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppMetaCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppMetaCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TrackedInstrumentsTable extends TrackedInstruments
    with TableInfo<$TrackedInstrumentsTable, TrackedInstrument> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackedInstrumentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [code, note, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tracked_instruments';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackedInstrument> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code};
  @override
  TrackedInstrument map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackedInstrument(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $TrackedInstrumentsTable createAlias(String alias) {
    return $TrackedInstrumentsTable(attachedDatabase, alias);
  }
}

class TrackedInstrument extends DataClass
    implements Insertable<TrackedInstrument> {
  final String code;
  final String? note;
  final String createdAt;
  const TrackedInstrument({
    required this.code,
    this.note,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  TrackedInstrumentsCompanion toCompanion(bool nullToAbsent) {
    return TrackedInstrumentsCompanion(
      code: Value(code),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      createdAt: Value(createdAt),
    );
  }

  factory TrackedInstrument.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackedInstrument(
      code: serializer.fromJson<String>(json['code']),
      note: serializer.fromJson<String?>(json['note']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'note': serializer.toJson<String?>(note),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  TrackedInstrument copyWith({
    String? code,
    Value<String?> note = const Value.absent(),
    String? createdAt,
  }) => TrackedInstrument(
    code: code ?? this.code,
    note: note.present ? note.value : this.note,
    createdAt: createdAt ?? this.createdAt,
  );
  TrackedInstrument copyWithCompanion(TrackedInstrumentsCompanion data) {
    return TrackedInstrument(
      code: data.code.present ? data.code.value : this.code,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackedInstrument(')
          ..write('code: $code, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(code, note, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackedInstrument &&
          other.code == this.code &&
          other.note == this.note &&
          other.createdAt == this.createdAt);
}

class TrackedInstrumentsCompanion extends UpdateCompanion<TrackedInstrument> {
  final Value<String> code;
  final Value<String?> note;
  final Value<String> createdAt;
  final Value<int> rowid;
  const TrackedInstrumentsCompanion({
    this.code = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrackedInstrumentsCompanion.insert({
    required String code,
    this.note = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       createdAt = Value(createdAt);
  static Insertable<TrackedInstrument> custom({
    Expression<String>? code,
    Expression<String>? note,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrackedInstrumentsCompanion copyWith({
    Value<String>? code,
    Value<String?>? note,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return TrackedInstrumentsCompanion(
      code: code ?? this.code,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackedInstrumentsCompanion(')
          ..write('code: $code, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BtRunsTable extends BtRuns with TableInfo<$BtRunsTable, BtRun> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BtRunsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('未命名回测'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startDateMeta = const VerificationMeta(
    'startDate',
  );
  @override
  late final GeneratedColumn<String> startDate = GeneratedColumn<String>(
    'start_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endDateMeta = const VerificationMeta(
    'endDate',
  );
  @override
  late final GeneratedColumn<String> endDate = GeneratedColumn<String>(
    'end_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codesJsonMeta = const VerificationMeta(
    'codesJson',
  );
  @override
  late final GeneratedColumn<String> codesJson = GeneratedColumn<String>(
    'codes_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _configJsonMeta = const VerificationMeta(
    'configJson',
  );
  @override
  late final GeneratedColumn<String> configJson = GeneratedColumn<String>(
    'config_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paramsJsonMeta = const VerificationMeta(
    'paramsJson',
  );
  @override
  late final GeneratedColumn<String> paramsJson = GeneratedColumn<String>(
    'params_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paramNameMeta = const VerificationMeta(
    'paramName',
  );
  @override
  late final GeneratedColumn<String> paramName = GeneratedColumn<String>(
    'param_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paramVersionMeta = const VerificationMeta(
    'paramVersion',
  );
  @override
  late final GeneratedColumn<int> paramVersion = GeneratedColumn<int>(
    'param_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _initialCapitalMeta = const VerificationMeta(
    'initialCapital',
  );
  @override
  late final GeneratedColumn<double> initialCapital = GeneratedColumn<double>(
    'initial_capital',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endEquityMeta = const VerificationMeta(
    'endEquity',
  );
  @override
  late final GeneratedColumn<double> endEquity = GeneratedColumn<double>(
    'end_equity',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalReturnMeta = const VerificationMeta(
    'totalReturn',
  );
  @override
  late final GeneratedColumn<double> totalReturn = GeneratedColumn<double>(
    'total_return',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _annualizedReturnMeta = const VerificationMeta(
    'annualizedReturn',
  );
  @override
  late final GeneratedColumn<double> annualizedReturn = GeneratedColumn<double>(
    'annualized_return',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maxDrawdownMeta = const VerificationMeta(
    'maxDrawdown',
  );
  @override
  late final GeneratedColumn<double> maxDrawdown = GeneratedColumn<double>(
    'max_drawdown',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _winRateMeta = const VerificationMeta(
    'winRate',
  );
  @override
  late final GeneratedColumn<double> winRate = GeneratedColumn<double>(
    'win_rate',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _turnoverRateMeta = const VerificationMeta(
    'turnoverRate',
  );
  @override
  late final GeneratedColumn<double> turnoverRate = GeneratedColumn<double>(
    'turnover_rate',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tradeCountMeta = const VerificationMeta(
    'tradeCount',
  );
  @override
  late final GeneratedColumn<int> tradeCount = GeneratedColumn<int>(
    'trade_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalFeeMeta = const VerificationMeta(
    'totalFee',
  );
  @override
  late final GeneratedColumn<double> totalFee = GeneratedColumn<double>(
    'total_fee',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _realizedPnlMeta = const VerificationMeta(
    'realizedPnl',
  );
  @override
  late final GeneratedColumn<double> realizedPnl = GeneratedColumn<double>(
    'realized_pnl',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unrealizedPnlMeta = const VerificationMeta(
    'unrealizedPnl',
  );
  @override
  late final GeneratedColumn<double> unrealizedPnl = GeneratedColumn<double>(
    'unrealized_pnl',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _benchmarkReturnMeta = const VerificationMeta(
    'benchmarkReturn',
  );
  @override
  late final GeneratedColumn<double> benchmarkReturn = GeneratedColumn<double>(
    'benchmark_return',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _benchmarkAvailableMeta =
      const VerificationMeta('benchmarkAvailable');
  @override
  late final GeneratedColumn<bool> benchmarkAvailable = GeneratedColumn<bool>(
    'benchmark_available',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("benchmark_available" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dataFingerprintMeta = const VerificationMeta(
    'dataFingerprint',
  );
  @override
  late final GeneratedColumn<String> dataFingerprint = GeneratedColumn<String>(
    'data_fingerprint',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _calcVersionMeta = const VerificationMeta(
    'calcVersion',
  );
  @override
  late final GeneratedColumn<String> calcVersion = GeneratedColumn<String>(
    'calc_version',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('done'),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    createdAt,
    startDate,
    endDate,
    codesJson,
    configJson,
    paramsJson,
    paramName,
    paramVersion,
    initialCapital,
    endEquity,
    totalReturn,
    annualizedReturn,
    maxDrawdown,
    winRate,
    turnoverRate,
    tradeCount,
    totalFee,
    realizedPnl,
    unrealizedPnl,
    benchmarkReturn,
    benchmarkAvailable,
    dataFingerprint,
    calcVersion,
    status,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bt_runs';
  @override
  VerificationContext validateIntegrity(
    Insertable<BtRun> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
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
    } else if (isInserting) {
      context.missing(_endDateMeta);
    }
    if (data.containsKey('codes_json')) {
      context.handle(
        _codesJsonMeta,
        codesJson.isAcceptableOrUnknown(data['codes_json']!, _codesJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_codesJsonMeta);
    }
    if (data.containsKey('config_json')) {
      context.handle(
        _configJsonMeta,
        configJson.isAcceptableOrUnknown(data['config_json']!, _configJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_configJsonMeta);
    }
    if (data.containsKey('params_json')) {
      context.handle(
        _paramsJsonMeta,
        paramsJson.isAcceptableOrUnknown(data['params_json']!, _paramsJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_paramsJsonMeta);
    }
    if (data.containsKey('param_name')) {
      context.handle(
        _paramNameMeta,
        paramName.isAcceptableOrUnknown(data['param_name']!, _paramNameMeta),
      );
    }
    if (data.containsKey('param_version')) {
      context.handle(
        _paramVersionMeta,
        paramVersion.isAcceptableOrUnknown(
          data['param_version']!,
          _paramVersionMeta,
        ),
      );
    }
    if (data.containsKey('initial_capital')) {
      context.handle(
        _initialCapitalMeta,
        initialCapital.isAcceptableOrUnknown(
          data['initial_capital']!,
          _initialCapitalMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_initialCapitalMeta);
    }
    if (data.containsKey('end_equity')) {
      context.handle(
        _endEquityMeta,
        endEquity.isAcceptableOrUnknown(data['end_equity']!, _endEquityMeta),
      );
    } else if (isInserting) {
      context.missing(_endEquityMeta);
    }
    if (data.containsKey('total_return')) {
      context.handle(
        _totalReturnMeta,
        totalReturn.isAcceptableOrUnknown(
          data['total_return']!,
          _totalReturnMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_totalReturnMeta);
    }
    if (data.containsKey('annualized_return')) {
      context.handle(
        _annualizedReturnMeta,
        annualizedReturn.isAcceptableOrUnknown(
          data['annualized_return']!,
          _annualizedReturnMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_annualizedReturnMeta);
    }
    if (data.containsKey('max_drawdown')) {
      context.handle(
        _maxDrawdownMeta,
        maxDrawdown.isAcceptableOrUnknown(
          data['max_drawdown']!,
          _maxDrawdownMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_maxDrawdownMeta);
    }
    if (data.containsKey('win_rate')) {
      context.handle(
        _winRateMeta,
        winRate.isAcceptableOrUnknown(data['win_rate']!, _winRateMeta),
      );
    }
    if (data.containsKey('turnover_rate')) {
      context.handle(
        _turnoverRateMeta,
        turnoverRate.isAcceptableOrUnknown(
          data['turnover_rate']!,
          _turnoverRateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_turnoverRateMeta);
    }
    if (data.containsKey('trade_count')) {
      context.handle(
        _tradeCountMeta,
        tradeCount.isAcceptableOrUnknown(data['trade_count']!, _tradeCountMeta),
      );
    } else if (isInserting) {
      context.missing(_tradeCountMeta);
    }
    if (data.containsKey('total_fee')) {
      context.handle(
        _totalFeeMeta,
        totalFee.isAcceptableOrUnknown(data['total_fee']!, _totalFeeMeta),
      );
    } else if (isInserting) {
      context.missing(_totalFeeMeta);
    }
    if (data.containsKey('realized_pnl')) {
      context.handle(
        _realizedPnlMeta,
        realizedPnl.isAcceptableOrUnknown(
          data['realized_pnl']!,
          _realizedPnlMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_realizedPnlMeta);
    }
    if (data.containsKey('unrealized_pnl')) {
      context.handle(
        _unrealizedPnlMeta,
        unrealizedPnl.isAcceptableOrUnknown(
          data['unrealized_pnl']!,
          _unrealizedPnlMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_unrealizedPnlMeta);
    }
    if (data.containsKey('benchmark_return')) {
      context.handle(
        _benchmarkReturnMeta,
        benchmarkReturn.isAcceptableOrUnknown(
          data['benchmark_return']!,
          _benchmarkReturnMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_benchmarkReturnMeta);
    }
    if (data.containsKey('benchmark_available')) {
      context.handle(
        _benchmarkAvailableMeta,
        benchmarkAvailable.isAcceptableOrUnknown(
          data['benchmark_available']!,
          _benchmarkAvailableMeta,
        ),
      );
    }
    if (data.containsKey('data_fingerprint')) {
      context.handle(
        _dataFingerprintMeta,
        dataFingerprint.isAcceptableOrUnknown(
          data['data_fingerprint']!,
          _dataFingerprintMeta,
        ),
      );
    }
    if (data.containsKey('calc_version')) {
      context.handle(
        _calcVersionMeta,
        calcVersion.isAcceptableOrUnknown(
          data['calc_version']!,
          _calcVersionMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BtRun map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BtRun(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      startDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_date'],
      )!,
      endDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_date'],
      )!,
      codesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}codes_json'],
      )!,
      configJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}config_json'],
      )!,
      paramsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}params_json'],
      )!,
      paramName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}param_name'],
      ),
      paramVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}param_version'],
      ),
      initialCapital: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}initial_capital'],
      )!,
      endEquity: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}end_equity'],
      )!,
      totalReturn: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_return'],
      )!,
      annualizedReturn: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}annualized_return'],
      )!,
      maxDrawdown: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}max_drawdown'],
      )!,
      winRate: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}win_rate'],
      ),
      turnoverRate: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}turnover_rate'],
      )!,
      tradeCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}trade_count'],
      )!,
      totalFee: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_fee'],
      )!,
      realizedPnl: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}realized_pnl'],
      )!,
      unrealizedPnl: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}unrealized_pnl'],
      )!,
      benchmarkReturn: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}benchmark_return'],
      )!,
      benchmarkAvailable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}benchmark_available'],
      )!,
      dataFingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}data_fingerprint'],
      ),
      calcVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}calc_version'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $BtRunsTable createAlias(String alias) {
    return $BtRunsTable(attachedDatabase, alias);
  }
}

class BtRun extends DataClass implements Insertable<BtRun> {
  final int id;
  final String name;
  final String createdAt;
  final String startDate;
  final String endDate;
  final String codesJson;
  final String configJson;
  final String paramsJson;
  final String? paramName;
  final int? paramVersion;
  final double initialCapital;
  final double endEquity;
  final double totalReturn;
  final double annualizedReturn;
  final double maxDrawdown;
  final double? winRate;
  final double turnoverRate;
  final int tradeCount;
  final double totalFee;
  final double realizedPnl;
  final double unrealizedPnl;
  final double benchmarkReturn;
  final bool benchmarkAvailable;
  final String? dataFingerprint;
  final String? calcVersion;
  final String status;
  final String? note;
  const BtRun({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.startDate,
    required this.endDate,
    required this.codesJson,
    required this.configJson,
    required this.paramsJson,
    this.paramName,
    this.paramVersion,
    required this.initialCapital,
    required this.endEquity,
    required this.totalReturn,
    required this.annualizedReturn,
    required this.maxDrawdown,
    this.winRate,
    required this.turnoverRate,
    required this.tradeCount,
    required this.totalFee,
    required this.realizedPnl,
    required this.unrealizedPnl,
    required this.benchmarkReturn,
    required this.benchmarkAvailable,
    this.dataFingerprint,
    this.calcVersion,
    required this.status,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<String>(createdAt);
    map['start_date'] = Variable<String>(startDate);
    map['end_date'] = Variable<String>(endDate);
    map['codes_json'] = Variable<String>(codesJson);
    map['config_json'] = Variable<String>(configJson);
    map['params_json'] = Variable<String>(paramsJson);
    if (!nullToAbsent || paramName != null) {
      map['param_name'] = Variable<String>(paramName);
    }
    if (!nullToAbsent || paramVersion != null) {
      map['param_version'] = Variable<int>(paramVersion);
    }
    map['initial_capital'] = Variable<double>(initialCapital);
    map['end_equity'] = Variable<double>(endEquity);
    map['total_return'] = Variable<double>(totalReturn);
    map['annualized_return'] = Variable<double>(annualizedReturn);
    map['max_drawdown'] = Variable<double>(maxDrawdown);
    if (!nullToAbsent || winRate != null) {
      map['win_rate'] = Variable<double>(winRate);
    }
    map['turnover_rate'] = Variable<double>(turnoverRate);
    map['trade_count'] = Variable<int>(tradeCount);
    map['total_fee'] = Variable<double>(totalFee);
    map['realized_pnl'] = Variable<double>(realizedPnl);
    map['unrealized_pnl'] = Variable<double>(unrealizedPnl);
    map['benchmark_return'] = Variable<double>(benchmarkReturn);
    map['benchmark_available'] = Variable<bool>(benchmarkAvailable);
    if (!nullToAbsent || dataFingerprint != null) {
      map['data_fingerprint'] = Variable<String>(dataFingerprint);
    }
    if (!nullToAbsent || calcVersion != null) {
      map['calc_version'] = Variable<String>(calcVersion);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  BtRunsCompanion toCompanion(bool nullToAbsent) {
    return BtRunsCompanion(
      id: Value(id),
      name: Value(name),
      createdAt: Value(createdAt),
      startDate: Value(startDate),
      endDate: Value(endDate),
      codesJson: Value(codesJson),
      configJson: Value(configJson),
      paramsJson: Value(paramsJson),
      paramName: paramName == null && nullToAbsent
          ? const Value.absent()
          : Value(paramName),
      paramVersion: paramVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(paramVersion),
      initialCapital: Value(initialCapital),
      endEquity: Value(endEquity),
      totalReturn: Value(totalReturn),
      annualizedReturn: Value(annualizedReturn),
      maxDrawdown: Value(maxDrawdown),
      winRate: winRate == null && nullToAbsent
          ? const Value.absent()
          : Value(winRate),
      turnoverRate: Value(turnoverRate),
      tradeCount: Value(tradeCount),
      totalFee: Value(totalFee),
      realizedPnl: Value(realizedPnl),
      unrealizedPnl: Value(unrealizedPnl),
      benchmarkReturn: Value(benchmarkReturn),
      benchmarkAvailable: Value(benchmarkAvailable),
      dataFingerprint: dataFingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(dataFingerprint),
      calcVersion: calcVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(calcVersion),
      status: Value(status),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory BtRun.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BtRun(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      startDate: serializer.fromJson<String>(json['startDate']),
      endDate: serializer.fromJson<String>(json['endDate']),
      codesJson: serializer.fromJson<String>(json['codesJson']),
      configJson: serializer.fromJson<String>(json['configJson']),
      paramsJson: serializer.fromJson<String>(json['paramsJson']),
      paramName: serializer.fromJson<String?>(json['paramName']),
      paramVersion: serializer.fromJson<int?>(json['paramVersion']),
      initialCapital: serializer.fromJson<double>(json['initialCapital']),
      endEquity: serializer.fromJson<double>(json['endEquity']),
      totalReturn: serializer.fromJson<double>(json['totalReturn']),
      annualizedReturn: serializer.fromJson<double>(json['annualizedReturn']),
      maxDrawdown: serializer.fromJson<double>(json['maxDrawdown']),
      winRate: serializer.fromJson<double?>(json['winRate']),
      turnoverRate: serializer.fromJson<double>(json['turnoverRate']),
      tradeCount: serializer.fromJson<int>(json['tradeCount']),
      totalFee: serializer.fromJson<double>(json['totalFee']),
      realizedPnl: serializer.fromJson<double>(json['realizedPnl']),
      unrealizedPnl: serializer.fromJson<double>(json['unrealizedPnl']),
      benchmarkReturn: serializer.fromJson<double>(json['benchmarkReturn']),
      benchmarkAvailable: serializer.fromJson<bool>(json['benchmarkAvailable']),
      dataFingerprint: serializer.fromJson<String?>(json['dataFingerprint']),
      calcVersion: serializer.fromJson<String?>(json['calcVersion']),
      status: serializer.fromJson<String>(json['status']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<String>(createdAt),
      'startDate': serializer.toJson<String>(startDate),
      'endDate': serializer.toJson<String>(endDate),
      'codesJson': serializer.toJson<String>(codesJson),
      'configJson': serializer.toJson<String>(configJson),
      'paramsJson': serializer.toJson<String>(paramsJson),
      'paramName': serializer.toJson<String?>(paramName),
      'paramVersion': serializer.toJson<int?>(paramVersion),
      'initialCapital': serializer.toJson<double>(initialCapital),
      'endEquity': serializer.toJson<double>(endEquity),
      'totalReturn': serializer.toJson<double>(totalReturn),
      'annualizedReturn': serializer.toJson<double>(annualizedReturn),
      'maxDrawdown': serializer.toJson<double>(maxDrawdown),
      'winRate': serializer.toJson<double?>(winRate),
      'turnoverRate': serializer.toJson<double>(turnoverRate),
      'tradeCount': serializer.toJson<int>(tradeCount),
      'totalFee': serializer.toJson<double>(totalFee),
      'realizedPnl': serializer.toJson<double>(realizedPnl),
      'unrealizedPnl': serializer.toJson<double>(unrealizedPnl),
      'benchmarkReturn': serializer.toJson<double>(benchmarkReturn),
      'benchmarkAvailable': serializer.toJson<bool>(benchmarkAvailable),
      'dataFingerprint': serializer.toJson<String?>(dataFingerprint),
      'calcVersion': serializer.toJson<String?>(calcVersion),
      'status': serializer.toJson<String>(status),
      'note': serializer.toJson<String?>(note),
    };
  }

  BtRun copyWith({
    int? id,
    String? name,
    String? createdAt,
    String? startDate,
    String? endDate,
    String? codesJson,
    String? configJson,
    String? paramsJson,
    Value<String?> paramName = const Value.absent(),
    Value<int?> paramVersion = const Value.absent(),
    double? initialCapital,
    double? endEquity,
    double? totalReturn,
    double? annualizedReturn,
    double? maxDrawdown,
    Value<double?> winRate = const Value.absent(),
    double? turnoverRate,
    int? tradeCount,
    double? totalFee,
    double? realizedPnl,
    double? unrealizedPnl,
    double? benchmarkReturn,
    bool? benchmarkAvailable,
    Value<String?> dataFingerprint = const Value.absent(),
    Value<String?> calcVersion = const Value.absent(),
    String? status,
    Value<String?> note = const Value.absent(),
  }) => BtRun(
    id: id ?? this.id,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    codesJson: codesJson ?? this.codesJson,
    configJson: configJson ?? this.configJson,
    paramsJson: paramsJson ?? this.paramsJson,
    paramName: paramName.present ? paramName.value : this.paramName,
    paramVersion: paramVersion.present ? paramVersion.value : this.paramVersion,
    initialCapital: initialCapital ?? this.initialCapital,
    endEquity: endEquity ?? this.endEquity,
    totalReturn: totalReturn ?? this.totalReturn,
    annualizedReturn: annualizedReturn ?? this.annualizedReturn,
    maxDrawdown: maxDrawdown ?? this.maxDrawdown,
    winRate: winRate.present ? winRate.value : this.winRate,
    turnoverRate: turnoverRate ?? this.turnoverRate,
    tradeCount: tradeCount ?? this.tradeCount,
    totalFee: totalFee ?? this.totalFee,
    realizedPnl: realizedPnl ?? this.realizedPnl,
    unrealizedPnl: unrealizedPnl ?? this.unrealizedPnl,
    benchmarkReturn: benchmarkReturn ?? this.benchmarkReturn,
    benchmarkAvailable: benchmarkAvailable ?? this.benchmarkAvailable,
    dataFingerprint: dataFingerprint.present
        ? dataFingerprint.value
        : this.dataFingerprint,
    calcVersion: calcVersion.present ? calcVersion.value : this.calcVersion,
    status: status ?? this.status,
    note: note.present ? note.value : this.note,
  );
  BtRun copyWithCompanion(BtRunsCompanion data) {
    return BtRun(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
      codesJson: data.codesJson.present ? data.codesJson.value : this.codesJson,
      configJson: data.configJson.present
          ? data.configJson.value
          : this.configJson,
      paramsJson: data.paramsJson.present
          ? data.paramsJson.value
          : this.paramsJson,
      paramName: data.paramName.present ? data.paramName.value : this.paramName,
      paramVersion: data.paramVersion.present
          ? data.paramVersion.value
          : this.paramVersion,
      initialCapital: data.initialCapital.present
          ? data.initialCapital.value
          : this.initialCapital,
      endEquity: data.endEquity.present ? data.endEquity.value : this.endEquity,
      totalReturn: data.totalReturn.present
          ? data.totalReturn.value
          : this.totalReturn,
      annualizedReturn: data.annualizedReturn.present
          ? data.annualizedReturn.value
          : this.annualizedReturn,
      maxDrawdown: data.maxDrawdown.present
          ? data.maxDrawdown.value
          : this.maxDrawdown,
      winRate: data.winRate.present ? data.winRate.value : this.winRate,
      turnoverRate: data.turnoverRate.present
          ? data.turnoverRate.value
          : this.turnoverRate,
      tradeCount: data.tradeCount.present
          ? data.tradeCount.value
          : this.tradeCount,
      totalFee: data.totalFee.present ? data.totalFee.value : this.totalFee,
      realizedPnl: data.realizedPnl.present
          ? data.realizedPnl.value
          : this.realizedPnl,
      unrealizedPnl: data.unrealizedPnl.present
          ? data.unrealizedPnl.value
          : this.unrealizedPnl,
      benchmarkReturn: data.benchmarkReturn.present
          ? data.benchmarkReturn.value
          : this.benchmarkReturn,
      benchmarkAvailable: data.benchmarkAvailable.present
          ? data.benchmarkAvailable.value
          : this.benchmarkAvailable,
      dataFingerprint: data.dataFingerprint.present
          ? data.dataFingerprint.value
          : this.dataFingerprint,
      calcVersion: data.calcVersion.present
          ? data.calcVersion.value
          : this.calcVersion,
      status: data.status.present ? data.status.value : this.status,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BtRun(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('codesJson: $codesJson, ')
          ..write('configJson: $configJson, ')
          ..write('paramsJson: $paramsJson, ')
          ..write('paramName: $paramName, ')
          ..write('paramVersion: $paramVersion, ')
          ..write('initialCapital: $initialCapital, ')
          ..write('endEquity: $endEquity, ')
          ..write('totalReturn: $totalReturn, ')
          ..write('annualizedReturn: $annualizedReturn, ')
          ..write('maxDrawdown: $maxDrawdown, ')
          ..write('winRate: $winRate, ')
          ..write('turnoverRate: $turnoverRate, ')
          ..write('tradeCount: $tradeCount, ')
          ..write('totalFee: $totalFee, ')
          ..write('realizedPnl: $realizedPnl, ')
          ..write('unrealizedPnl: $unrealizedPnl, ')
          ..write('benchmarkReturn: $benchmarkReturn, ')
          ..write('benchmarkAvailable: $benchmarkAvailable, ')
          ..write('dataFingerprint: $dataFingerprint, ')
          ..write('calcVersion: $calcVersion, ')
          ..write('status: $status, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    name,
    createdAt,
    startDate,
    endDate,
    codesJson,
    configJson,
    paramsJson,
    paramName,
    paramVersion,
    initialCapital,
    endEquity,
    totalReturn,
    annualizedReturn,
    maxDrawdown,
    winRate,
    turnoverRate,
    tradeCount,
    totalFee,
    realizedPnl,
    unrealizedPnl,
    benchmarkReturn,
    benchmarkAvailable,
    dataFingerprint,
    calcVersion,
    status,
    note,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BtRun &&
          other.id == this.id &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.startDate == this.startDate &&
          other.endDate == this.endDate &&
          other.codesJson == this.codesJson &&
          other.configJson == this.configJson &&
          other.paramsJson == this.paramsJson &&
          other.paramName == this.paramName &&
          other.paramVersion == this.paramVersion &&
          other.initialCapital == this.initialCapital &&
          other.endEquity == this.endEquity &&
          other.totalReturn == this.totalReturn &&
          other.annualizedReturn == this.annualizedReturn &&
          other.maxDrawdown == this.maxDrawdown &&
          other.winRate == this.winRate &&
          other.turnoverRate == this.turnoverRate &&
          other.tradeCount == this.tradeCount &&
          other.totalFee == this.totalFee &&
          other.realizedPnl == this.realizedPnl &&
          other.unrealizedPnl == this.unrealizedPnl &&
          other.benchmarkReturn == this.benchmarkReturn &&
          other.benchmarkAvailable == this.benchmarkAvailable &&
          other.dataFingerprint == this.dataFingerprint &&
          other.calcVersion == this.calcVersion &&
          other.status == this.status &&
          other.note == this.note);
}

class BtRunsCompanion extends UpdateCompanion<BtRun> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> createdAt;
  final Value<String> startDate;
  final Value<String> endDate;
  final Value<String> codesJson;
  final Value<String> configJson;
  final Value<String> paramsJson;
  final Value<String?> paramName;
  final Value<int?> paramVersion;
  final Value<double> initialCapital;
  final Value<double> endEquity;
  final Value<double> totalReturn;
  final Value<double> annualizedReturn;
  final Value<double> maxDrawdown;
  final Value<double?> winRate;
  final Value<double> turnoverRate;
  final Value<int> tradeCount;
  final Value<double> totalFee;
  final Value<double> realizedPnl;
  final Value<double> unrealizedPnl;
  final Value<double> benchmarkReturn;
  final Value<bool> benchmarkAvailable;
  final Value<String?> dataFingerprint;
  final Value<String?> calcVersion;
  final Value<String> status;
  final Value<String?> note;
  const BtRunsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.codesJson = const Value.absent(),
    this.configJson = const Value.absent(),
    this.paramsJson = const Value.absent(),
    this.paramName = const Value.absent(),
    this.paramVersion = const Value.absent(),
    this.initialCapital = const Value.absent(),
    this.endEquity = const Value.absent(),
    this.totalReturn = const Value.absent(),
    this.annualizedReturn = const Value.absent(),
    this.maxDrawdown = const Value.absent(),
    this.winRate = const Value.absent(),
    this.turnoverRate = const Value.absent(),
    this.tradeCount = const Value.absent(),
    this.totalFee = const Value.absent(),
    this.realizedPnl = const Value.absent(),
    this.unrealizedPnl = const Value.absent(),
    this.benchmarkReturn = const Value.absent(),
    this.benchmarkAvailable = const Value.absent(),
    this.dataFingerprint = const Value.absent(),
    this.calcVersion = const Value.absent(),
    this.status = const Value.absent(),
    this.note = const Value.absent(),
  });
  BtRunsCompanion.insert({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    required String createdAt,
    required String startDate,
    required String endDate,
    required String codesJson,
    required String configJson,
    required String paramsJson,
    this.paramName = const Value.absent(),
    this.paramVersion = const Value.absent(),
    required double initialCapital,
    required double endEquity,
    required double totalReturn,
    required double annualizedReturn,
    required double maxDrawdown,
    this.winRate = const Value.absent(),
    required double turnoverRate,
    required int tradeCount,
    required double totalFee,
    required double realizedPnl,
    required double unrealizedPnl,
    required double benchmarkReturn,
    this.benchmarkAvailable = const Value.absent(),
    this.dataFingerprint = const Value.absent(),
    this.calcVersion = const Value.absent(),
    this.status = const Value.absent(),
    this.note = const Value.absent(),
  }) : createdAt = Value(createdAt),
       startDate = Value(startDate),
       endDate = Value(endDate),
       codesJson = Value(codesJson),
       configJson = Value(configJson),
       paramsJson = Value(paramsJson),
       initialCapital = Value(initialCapital),
       endEquity = Value(endEquity),
       totalReturn = Value(totalReturn),
       annualizedReturn = Value(annualizedReturn),
       maxDrawdown = Value(maxDrawdown),
       turnoverRate = Value(turnoverRate),
       tradeCount = Value(tradeCount),
       totalFee = Value(totalFee),
       realizedPnl = Value(realizedPnl),
       unrealizedPnl = Value(unrealizedPnl),
       benchmarkReturn = Value(benchmarkReturn);
  static Insertable<BtRun> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? createdAt,
    Expression<String>? startDate,
    Expression<String>? endDate,
    Expression<String>? codesJson,
    Expression<String>? configJson,
    Expression<String>? paramsJson,
    Expression<String>? paramName,
    Expression<int>? paramVersion,
    Expression<double>? initialCapital,
    Expression<double>? endEquity,
    Expression<double>? totalReturn,
    Expression<double>? annualizedReturn,
    Expression<double>? maxDrawdown,
    Expression<double>? winRate,
    Expression<double>? turnoverRate,
    Expression<int>? tradeCount,
    Expression<double>? totalFee,
    Expression<double>? realizedPnl,
    Expression<double>? unrealizedPnl,
    Expression<double>? benchmarkReturn,
    Expression<bool>? benchmarkAvailable,
    Expression<String>? dataFingerprint,
    Expression<String>? calcVersion,
    Expression<String>? status,
    Expression<String>? note,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
      if (codesJson != null) 'codes_json': codesJson,
      if (configJson != null) 'config_json': configJson,
      if (paramsJson != null) 'params_json': paramsJson,
      if (paramName != null) 'param_name': paramName,
      if (paramVersion != null) 'param_version': paramVersion,
      if (initialCapital != null) 'initial_capital': initialCapital,
      if (endEquity != null) 'end_equity': endEquity,
      if (totalReturn != null) 'total_return': totalReturn,
      if (annualizedReturn != null) 'annualized_return': annualizedReturn,
      if (maxDrawdown != null) 'max_drawdown': maxDrawdown,
      if (winRate != null) 'win_rate': winRate,
      if (turnoverRate != null) 'turnover_rate': turnoverRate,
      if (tradeCount != null) 'trade_count': tradeCount,
      if (totalFee != null) 'total_fee': totalFee,
      if (realizedPnl != null) 'realized_pnl': realizedPnl,
      if (unrealizedPnl != null) 'unrealized_pnl': unrealizedPnl,
      if (benchmarkReturn != null) 'benchmark_return': benchmarkReturn,
      if (benchmarkAvailable != null) 'benchmark_available': benchmarkAvailable,
      if (dataFingerprint != null) 'data_fingerprint': dataFingerprint,
      if (calcVersion != null) 'calc_version': calcVersion,
      if (status != null) 'status': status,
      if (note != null) 'note': note,
    });
  }

  BtRunsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? createdAt,
    Value<String>? startDate,
    Value<String>? endDate,
    Value<String>? codesJson,
    Value<String>? configJson,
    Value<String>? paramsJson,
    Value<String?>? paramName,
    Value<int?>? paramVersion,
    Value<double>? initialCapital,
    Value<double>? endEquity,
    Value<double>? totalReturn,
    Value<double>? annualizedReturn,
    Value<double>? maxDrawdown,
    Value<double?>? winRate,
    Value<double>? turnoverRate,
    Value<int>? tradeCount,
    Value<double>? totalFee,
    Value<double>? realizedPnl,
    Value<double>? unrealizedPnl,
    Value<double>? benchmarkReturn,
    Value<bool>? benchmarkAvailable,
    Value<String?>? dataFingerprint,
    Value<String?>? calcVersion,
    Value<String>? status,
    Value<String?>? note,
  }) {
    return BtRunsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      codesJson: codesJson ?? this.codesJson,
      configJson: configJson ?? this.configJson,
      paramsJson: paramsJson ?? this.paramsJson,
      paramName: paramName ?? this.paramName,
      paramVersion: paramVersion ?? this.paramVersion,
      initialCapital: initialCapital ?? this.initialCapital,
      endEquity: endEquity ?? this.endEquity,
      totalReturn: totalReturn ?? this.totalReturn,
      annualizedReturn: annualizedReturn ?? this.annualizedReturn,
      maxDrawdown: maxDrawdown ?? this.maxDrawdown,
      winRate: winRate ?? this.winRate,
      turnoverRate: turnoverRate ?? this.turnoverRate,
      tradeCount: tradeCount ?? this.tradeCount,
      totalFee: totalFee ?? this.totalFee,
      realizedPnl: realizedPnl ?? this.realizedPnl,
      unrealizedPnl: unrealizedPnl ?? this.unrealizedPnl,
      benchmarkReturn: benchmarkReturn ?? this.benchmarkReturn,
      benchmarkAvailable: benchmarkAvailable ?? this.benchmarkAvailable,
      dataFingerprint: dataFingerprint ?? this.dataFingerprint,
      calcVersion: calcVersion ?? this.calcVersion,
      status: status ?? this.status,
      note: note ?? this.note,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<String>(startDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<String>(endDate.value);
    }
    if (codesJson.present) {
      map['codes_json'] = Variable<String>(codesJson.value);
    }
    if (configJson.present) {
      map['config_json'] = Variable<String>(configJson.value);
    }
    if (paramsJson.present) {
      map['params_json'] = Variable<String>(paramsJson.value);
    }
    if (paramName.present) {
      map['param_name'] = Variable<String>(paramName.value);
    }
    if (paramVersion.present) {
      map['param_version'] = Variable<int>(paramVersion.value);
    }
    if (initialCapital.present) {
      map['initial_capital'] = Variable<double>(initialCapital.value);
    }
    if (endEquity.present) {
      map['end_equity'] = Variable<double>(endEquity.value);
    }
    if (totalReturn.present) {
      map['total_return'] = Variable<double>(totalReturn.value);
    }
    if (annualizedReturn.present) {
      map['annualized_return'] = Variable<double>(annualizedReturn.value);
    }
    if (maxDrawdown.present) {
      map['max_drawdown'] = Variable<double>(maxDrawdown.value);
    }
    if (winRate.present) {
      map['win_rate'] = Variable<double>(winRate.value);
    }
    if (turnoverRate.present) {
      map['turnover_rate'] = Variable<double>(turnoverRate.value);
    }
    if (tradeCount.present) {
      map['trade_count'] = Variable<int>(tradeCount.value);
    }
    if (totalFee.present) {
      map['total_fee'] = Variable<double>(totalFee.value);
    }
    if (realizedPnl.present) {
      map['realized_pnl'] = Variable<double>(realizedPnl.value);
    }
    if (unrealizedPnl.present) {
      map['unrealized_pnl'] = Variable<double>(unrealizedPnl.value);
    }
    if (benchmarkReturn.present) {
      map['benchmark_return'] = Variable<double>(benchmarkReturn.value);
    }
    if (benchmarkAvailable.present) {
      map['benchmark_available'] = Variable<bool>(benchmarkAvailable.value);
    }
    if (dataFingerprint.present) {
      map['data_fingerprint'] = Variable<String>(dataFingerprint.value);
    }
    if (calcVersion.present) {
      map['calc_version'] = Variable<String>(calcVersion.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BtRunsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('codesJson: $codesJson, ')
          ..write('configJson: $configJson, ')
          ..write('paramsJson: $paramsJson, ')
          ..write('paramName: $paramName, ')
          ..write('paramVersion: $paramVersion, ')
          ..write('initialCapital: $initialCapital, ')
          ..write('endEquity: $endEquity, ')
          ..write('totalReturn: $totalReturn, ')
          ..write('annualizedReturn: $annualizedReturn, ')
          ..write('maxDrawdown: $maxDrawdown, ')
          ..write('winRate: $winRate, ')
          ..write('turnoverRate: $turnoverRate, ')
          ..write('tradeCount: $tradeCount, ')
          ..write('totalFee: $totalFee, ')
          ..write('realizedPnl: $realizedPnl, ')
          ..write('unrealizedPnl: $unrealizedPnl, ')
          ..write('benchmarkReturn: $benchmarkReturn, ')
          ..write('benchmarkAvailable: $benchmarkAvailable, ')
          ..write('dataFingerprint: $dataFingerprint, ')
          ..write('calcVersion: $calcVersion, ')
          ..write('status: $status, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }
}

class $BtTradesTable extends BtTrades with TableInfo<$BtTradesTable, BtTrade> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BtTradesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _runIdMeta = const VerificationMeta('runId');
  @override
  late final GeneratedColumn<int> runId = GeneratedColumn<int>(
    'run_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sideMeta = const VerificationMeta('side');
  @override
  late final GeneratedColumn<String> side = GeneratedColumn<String>(
    'side',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priceMeta = const VerificationMeta('price');
  @override
  late final GeneratedColumn<double> price = GeneratedColumn<double>(
    'price',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qtyMeta = const VerificationMeta('qty');
  @override
  late final GeneratedColumn<double> qty = GeneratedColumn<double>(
    'qty',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _feeMeta = const VerificationMeta('fee');
  @override
  late final GeneratedColumn<double> fee = GeneratedColumn<double>(
    'fee',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _realizedPnlMeta = const VerificationMeta(
    'realizedPnl',
  );
  @override
  late final GeneratedColumn<double> realizedPnl = GeneratedColumn<double>(
    'realized_pnl',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cashAfterMeta = const VerificationMeta(
    'cashAfter',
  );
  @override
  late final GeneratedColumn<double> cashAfter = GeneratedColumn<double>(
    'cash_after',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionAfterMeta = const VerificationMeta(
    'positionAfter',
  );
  @override
  late final GeneratedColumn<double> positionAfter = GeneratedColumn<double>(
    'position_after',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    runId,
    seq,
    date,
    code,
    side,
    reason,
    price,
    qty,
    amount,
    fee,
    realizedPnl,
    cashAfter,
    positionAfter,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bt_trades';
  @override
  VerificationContext validateIntegrity(
    Insertable<BtTrade> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('run_id')) {
      context.handle(
        _runIdMeta,
        runId.isAcceptableOrUnknown(data['run_id']!, _runIdMeta),
      );
    } else if (isInserting) {
      context.missing(_runIdMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('side')) {
      context.handle(
        _sideMeta,
        side.isAcceptableOrUnknown(data['side']!, _sideMeta),
      );
    } else if (isInserting) {
      context.missing(_sideMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('price')) {
      context.handle(
        _priceMeta,
        price.isAcceptableOrUnknown(data['price']!, _priceMeta),
      );
    } else if (isInserting) {
      context.missing(_priceMeta);
    }
    if (data.containsKey('qty')) {
      context.handle(
        _qtyMeta,
        qty.isAcceptableOrUnknown(data['qty']!, _qtyMeta),
      );
    } else if (isInserting) {
      context.missing(_qtyMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('fee')) {
      context.handle(
        _feeMeta,
        fee.isAcceptableOrUnknown(data['fee']!, _feeMeta),
      );
    } else if (isInserting) {
      context.missing(_feeMeta);
    }
    if (data.containsKey('realized_pnl')) {
      context.handle(
        _realizedPnlMeta,
        realizedPnl.isAcceptableOrUnknown(
          data['realized_pnl']!,
          _realizedPnlMeta,
        ),
      );
    }
    if (data.containsKey('cash_after')) {
      context.handle(
        _cashAfterMeta,
        cashAfter.isAcceptableOrUnknown(data['cash_after']!, _cashAfterMeta),
      );
    } else if (isInserting) {
      context.missing(_cashAfterMeta);
    }
    if (data.containsKey('position_after')) {
      context.handle(
        _positionAfterMeta,
        positionAfter.isAcceptableOrUnknown(
          data['position_after']!,
          _positionAfterMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_positionAfterMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BtTrade map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BtTrade(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      runId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}run_id'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      side: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}side'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      price: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}price'],
      )!,
      qty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}qty'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amount'],
      )!,
      fee: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}fee'],
      )!,
      realizedPnl: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}realized_pnl'],
      ),
      cashAfter: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}cash_after'],
      )!,
      positionAfter: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}position_after'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $BtTradesTable createAlias(String alias) {
    return $BtTradesTable(attachedDatabase, alias);
  }
}

class BtTrade extends DataClass implements Insertable<BtTrade> {
  final int id;
  final int runId;
  final int seq;
  final String date;
  final String code;

  /// buy / sell
  final String side;

  /// buildBase / gridBuy / gridSell
  final String reason;
  final double price;
  final double qty;
  final double amount;
  final double fee;
  final double? realizedPnl;
  final double cashAfter;
  final double positionAfter;
  final String? note;
  const BtTrade({
    required this.id,
    required this.runId,
    required this.seq,
    required this.date,
    required this.code,
    required this.side,
    required this.reason,
    required this.price,
    required this.qty,
    required this.amount,
    required this.fee,
    this.realizedPnl,
    required this.cashAfter,
    required this.positionAfter,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['run_id'] = Variable<int>(runId);
    map['seq'] = Variable<int>(seq);
    map['date'] = Variable<String>(date);
    map['code'] = Variable<String>(code);
    map['side'] = Variable<String>(side);
    map['reason'] = Variable<String>(reason);
    map['price'] = Variable<double>(price);
    map['qty'] = Variable<double>(qty);
    map['amount'] = Variable<double>(amount);
    map['fee'] = Variable<double>(fee);
    if (!nullToAbsent || realizedPnl != null) {
      map['realized_pnl'] = Variable<double>(realizedPnl);
    }
    map['cash_after'] = Variable<double>(cashAfter);
    map['position_after'] = Variable<double>(positionAfter);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  BtTradesCompanion toCompanion(bool nullToAbsent) {
    return BtTradesCompanion(
      id: Value(id),
      runId: Value(runId),
      seq: Value(seq),
      date: Value(date),
      code: Value(code),
      side: Value(side),
      reason: Value(reason),
      price: Value(price),
      qty: Value(qty),
      amount: Value(amount),
      fee: Value(fee),
      realizedPnl: realizedPnl == null && nullToAbsent
          ? const Value.absent()
          : Value(realizedPnl),
      cashAfter: Value(cashAfter),
      positionAfter: Value(positionAfter),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory BtTrade.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BtTrade(
      id: serializer.fromJson<int>(json['id']),
      runId: serializer.fromJson<int>(json['runId']),
      seq: serializer.fromJson<int>(json['seq']),
      date: serializer.fromJson<String>(json['date']),
      code: serializer.fromJson<String>(json['code']),
      side: serializer.fromJson<String>(json['side']),
      reason: serializer.fromJson<String>(json['reason']),
      price: serializer.fromJson<double>(json['price']),
      qty: serializer.fromJson<double>(json['qty']),
      amount: serializer.fromJson<double>(json['amount']),
      fee: serializer.fromJson<double>(json['fee']),
      realizedPnl: serializer.fromJson<double?>(json['realizedPnl']),
      cashAfter: serializer.fromJson<double>(json['cashAfter']),
      positionAfter: serializer.fromJson<double>(json['positionAfter']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'runId': serializer.toJson<int>(runId),
      'seq': serializer.toJson<int>(seq),
      'date': serializer.toJson<String>(date),
      'code': serializer.toJson<String>(code),
      'side': serializer.toJson<String>(side),
      'reason': serializer.toJson<String>(reason),
      'price': serializer.toJson<double>(price),
      'qty': serializer.toJson<double>(qty),
      'amount': serializer.toJson<double>(amount),
      'fee': serializer.toJson<double>(fee),
      'realizedPnl': serializer.toJson<double?>(realizedPnl),
      'cashAfter': serializer.toJson<double>(cashAfter),
      'positionAfter': serializer.toJson<double>(positionAfter),
      'note': serializer.toJson<String?>(note),
    };
  }

  BtTrade copyWith({
    int? id,
    int? runId,
    int? seq,
    String? date,
    String? code,
    String? side,
    String? reason,
    double? price,
    double? qty,
    double? amount,
    double? fee,
    Value<double?> realizedPnl = const Value.absent(),
    double? cashAfter,
    double? positionAfter,
    Value<String?> note = const Value.absent(),
  }) => BtTrade(
    id: id ?? this.id,
    runId: runId ?? this.runId,
    seq: seq ?? this.seq,
    date: date ?? this.date,
    code: code ?? this.code,
    side: side ?? this.side,
    reason: reason ?? this.reason,
    price: price ?? this.price,
    qty: qty ?? this.qty,
    amount: amount ?? this.amount,
    fee: fee ?? this.fee,
    realizedPnl: realizedPnl.present ? realizedPnl.value : this.realizedPnl,
    cashAfter: cashAfter ?? this.cashAfter,
    positionAfter: positionAfter ?? this.positionAfter,
    note: note.present ? note.value : this.note,
  );
  BtTrade copyWithCompanion(BtTradesCompanion data) {
    return BtTrade(
      id: data.id.present ? data.id.value : this.id,
      runId: data.runId.present ? data.runId.value : this.runId,
      seq: data.seq.present ? data.seq.value : this.seq,
      date: data.date.present ? data.date.value : this.date,
      code: data.code.present ? data.code.value : this.code,
      side: data.side.present ? data.side.value : this.side,
      reason: data.reason.present ? data.reason.value : this.reason,
      price: data.price.present ? data.price.value : this.price,
      qty: data.qty.present ? data.qty.value : this.qty,
      amount: data.amount.present ? data.amount.value : this.amount,
      fee: data.fee.present ? data.fee.value : this.fee,
      realizedPnl: data.realizedPnl.present
          ? data.realizedPnl.value
          : this.realizedPnl,
      cashAfter: data.cashAfter.present ? data.cashAfter.value : this.cashAfter,
      positionAfter: data.positionAfter.present
          ? data.positionAfter.value
          : this.positionAfter,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BtTrade(')
          ..write('id: $id, ')
          ..write('runId: $runId, ')
          ..write('seq: $seq, ')
          ..write('date: $date, ')
          ..write('code: $code, ')
          ..write('side: $side, ')
          ..write('reason: $reason, ')
          ..write('price: $price, ')
          ..write('qty: $qty, ')
          ..write('amount: $amount, ')
          ..write('fee: $fee, ')
          ..write('realizedPnl: $realizedPnl, ')
          ..write('cashAfter: $cashAfter, ')
          ..write('positionAfter: $positionAfter, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    runId,
    seq,
    date,
    code,
    side,
    reason,
    price,
    qty,
    amount,
    fee,
    realizedPnl,
    cashAfter,
    positionAfter,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BtTrade &&
          other.id == this.id &&
          other.runId == this.runId &&
          other.seq == this.seq &&
          other.date == this.date &&
          other.code == this.code &&
          other.side == this.side &&
          other.reason == this.reason &&
          other.price == this.price &&
          other.qty == this.qty &&
          other.amount == this.amount &&
          other.fee == this.fee &&
          other.realizedPnl == this.realizedPnl &&
          other.cashAfter == this.cashAfter &&
          other.positionAfter == this.positionAfter &&
          other.note == this.note);
}

class BtTradesCompanion extends UpdateCompanion<BtTrade> {
  final Value<int> id;
  final Value<int> runId;
  final Value<int> seq;
  final Value<String> date;
  final Value<String> code;
  final Value<String> side;
  final Value<String> reason;
  final Value<double> price;
  final Value<double> qty;
  final Value<double> amount;
  final Value<double> fee;
  final Value<double?> realizedPnl;
  final Value<double> cashAfter;
  final Value<double> positionAfter;
  final Value<String?> note;
  const BtTradesCompanion({
    this.id = const Value.absent(),
    this.runId = const Value.absent(),
    this.seq = const Value.absent(),
    this.date = const Value.absent(),
    this.code = const Value.absent(),
    this.side = const Value.absent(),
    this.reason = const Value.absent(),
    this.price = const Value.absent(),
    this.qty = const Value.absent(),
    this.amount = const Value.absent(),
    this.fee = const Value.absent(),
    this.realizedPnl = const Value.absent(),
    this.cashAfter = const Value.absent(),
    this.positionAfter = const Value.absent(),
    this.note = const Value.absent(),
  });
  BtTradesCompanion.insert({
    this.id = const Value.absent(),
    required int runId,
    required int seq,
    required String date,
    required String code,
    required String side,
    required String reason,
    required double price,
    required double qty,
    required double amount,
    required double fee,
    this.realizedPnl = const Value.absent(),
    required double cashAfter,
    required double positionAfter,
    this.note = const Value.absent(),
  }) : runId = Value(runId),
       seq = Value(seq),
       date = Value(date),
       code = Value(code),
       side = Value(side),
       reason = Value(reason),
       price = Value(price),
       qty = Value(qty),
       amount = Value(amount),
       fee = Value(fee),
       cashAfter = Value(cashAfter),
       positionAfter = Value(positionAfter);
  static Insertable<BtTrade> custom({
    Expression<int>? id,
    Expression<int>? runId,
    Expression<int>? seq,
    Expression<String>? date,
    Expression<String>? code,
    Expression<String>? side,
    Expression<String>? reason,
    Expression<double>? price,
    Expression<double>? qty,
    Expression<double>? amount,
    Expression<double>? fee,
    Expression<double>? realizedPnl,
    Expression<double>? cashAfter,
    Expression<double>? positionAfter,
    Expression<String>? note,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (runId != null) 'run_id': runId,
      if (seq != null) 'seq': seq,
      if (date != null) 'date': date,
      if (code != null) 'code': code,
      if (side != null) 'side': side,
      if (reason != null) 'reason': reason,
      if (price != null) 'price': price,
      if (qty != null) 'qty': qty,
      if (amount != null) 'amount': amount,
      if (fee != null) 'fee': fee,
      if (realizedPnl != null) 'realized_pnl': realizedPnl,
      if (cashAfter != null) 'cash_after': cashAfter,
      if (positionAfter != null) 'position_after': positionAfter,
      if (note != null) 'note': note,
    });
  }

  BtTradesCompanion copyWith({
    Value<int>? id,
    Value<int>? runId,
    Value<int>? seq,
    Value<String>? date,
    Value<String>? code,
    Value<String>? side,
    Value<String>? reason,
    Value<double>? price,
    Value<double>? qty,
    Value<double>? amount,
    Value<double>? fee,
    Value<double?>? realizedPnl,
    Value<double>? cashAfter,
    Value<double>? positionAfter,
    Value<String?>? note,
  }) {
    return BtTradesCompanion(
      id: id ?? this.id,
      runId: runId ?? this.runId,
      seq: seq ?? this.seq,
      date: date ?? this.date,
      code: code ?? this.code,
      side: side ?? this.side,
      reason: reason ?? this.reason,
      price: price ?? this.price,
      qty: qty ?? this.qty,
      amount: amount ?? this.amount,
      fee: fee ?? this.fee,
      realizedPnl: realizedPnl ?? this.realizedPnl,
      cashAfter: cashAfter ?? this.cashAfter,
      positionAfter: positionAfter ?? this.positionAfter,
      note: note ?? this.note,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (runId.present) {
      map['run_id'] = Variable<int>(runId.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (side.present) {
      map['side'] = Variable<String>(side.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (price.present) {
      map['price'] = Variable<double>(price.value);
    }
    if (qty.present) {
      map['qty'] = Variable<double>(qty.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (fee.present) {
      map['fee'] = Variable<double>(fee.value);
    }
    if (realizedPnl.present) {
      map['realized_pnl'] = Variable<double>(realizedPnl.value);
    }
    if (cashAfter.present) {
      map['cash_after'] = Variable<double>(cashAfter.value);
    }
    if (positionAfter.present) {
      map['position_after'] = Variable<double>(positionAfter.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BtTradesCompanion(')
          ..write('id: $id, ')
          ..write('runId: $runId, ')
          ..write('seq: $seq, ')
          ..write('date: $date, ')
          ..write('code: $code, ')
          ..write('side: $side, ')
          ..write('reason: $reason, ')
          ..write('price: $price, ')
          ..write('qty: $qty, ')
          ..write('amount: $amount, ')
          ..write('fee: $fee, ')
          ..write('realizedPnl: $realizedPnl, ')
          ..write('cashAfter: $cashAfter, ')
          ..write('positionAfter: $positionAfter, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }
}

class $BtEquityTable extends BtEquity
    with TableInfo<$BtEquityTable, BtEquityData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BtEquityTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _runIdMeta = const VerificationMeta('runId');
  @override
  late final GeneratedColumn<int> runId = GeneratedColumn<int>(
    'run_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _equityMeta = const VerificationMeta('equity');
  @override
  late final GeneratedColumn<double> equity = GeneratedColumn<double>(
    'equity',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cashMeta = const VerificationMeta('cash');
  @override
  late final GeneratedColumn<double> cash = GeneratedColumn<double>(
    'cash',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _marketValueMeta = const VerificationMeta(
    'marketValue',
  );
  @override
  late final GeneratedColumn<double> marketValue = GeneratedColumn<double>(
    'market_value',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _benchmarkMeta = const VerificationMeta(
    'benchmark',
  );
  @override
  late final GeneratedColumn<double> benchmark = GeneratedColumn<double>(
    'benchmark',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _drawdownMeta = const VerificationMeta(
    'drawdown',
  );
  @override
  late final GeneratedColumn<double> drawdown = GeneratedColumn<double>(
    'drawdown',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    runId,
    date,
    equity,
    cash,
    marketValue,
    benchmark,
    drawdown,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bt_equity';
  @override
  VerificationContext validateIntegrity(
    Insertable<BtEquityData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('run_id')) {
      context.handle(
        _runIdMeta,
        runId.isAcceptableOrUnknown(data['run_id']!, _runIdMeta),
      );
    } else if (isInserting) {
      context.missing(_runIdMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('equity')) {
      context.handle(
        _equityMeta,
        equity.isAcceptableOrUnknown(data['equity']!, _equityMeta),
      );
    } else if (isInserting) {
      context.missing(_equityMeta);
    }
    if (data.containsKey('cash')) {
      context.handle(
        _cashMeta,
        cash.isAcceptableOrUnknown(data['cash']!, _cashMeta),
      );
    } else if (isInserting) {
      context.missing(_cashMeta);
    }
    if (data.containsKey('market_value')) {
      context.handle(
        _marketValueMeta,
        marketValue.isAcceptableOrUnknown(
          data['market_value']!,
          _marketValueMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_marketValueMeta);
    }
    if (data.containsKey('benchmark')) {
      context.handle(
        _benchmarkMeta,
        benchmark.isAcceptableOrUnknown(data['benchmark']!, _benchmarkMeta),
      );
    } else if (isInserting) {
      context.missing(_benchmarkMeta);
    }
    if (data.containsKey('drawdown')) {
      context.handle(
        _drawdownMeta,
        drawdown.isAcceptableOrUnknown(data['drawdown']!, _drawdownMeta),
      );
    } else if (isInserting) {
      context.missing(_drawdownMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BtEquityData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BtEquityData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      runId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}run_id'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      equity: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}equity'],
      )!,
      cash: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}cash'],
      )!,
      marketValue: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}market_value'],
      )!,
      benchmark: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}benchmark'],
      )!,
      drawdown: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}drawdown'],
      )!,
    );
  }

  @override
  $BtEquityTable createAlias(String alias) {
    return $BtEquityTable(attachedDatabase, alias);
  }
}

class BtEquityData extends DataClass implements Insertable<BtEquityData> {
  final int id;
  final int runId;
  final String date;
  final double equity;
  final double cash;
  final double marketValue;
  final double benchmark;
  final double drawdown;
  const BtEquityData({
    required this.id,
    required this.runId,
    required this.date,
    required this.equity,
    required this.cash,
    required this.marketValue,
    required this.benchmark,
    required this.drawdown,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['run_id'] = Variable<int>(runId);
    map['date'] = Variable<String>(date);
    map['equity'] = Variable<double>(equity);
    map['cash'] = Variable<double>(cash);
    map['market_value'] = Variable<double>(marketValue);
    map['benchmark'] = Variable<double>(benchmark);
    map['drawdown'] = Variable<double>(drawdown);
    return map;
  }

  BtEquityCompanion toCompanion(bool nullToAbsent) {
    return BtEquityCompanion(
      id: Value(id),
      runId: Value(runId),
      date: Value(date),
      equity: Value(equity),
      cash: Value(cash),
      marketValue: Value(marketValue),
      benchmark: Value(benchmark),
      drawdown: Value(drawdown),
    );
  }

  factory BtEquityData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BtEquityData(
      id: serializer.fromJson<int>(json['id']),
      runId: serializer.fromJson<int>(json['runId']),
      date: serializer.fromJson<String>(json['date']),
      equity: serializer.fromJson<double>(json['equity']),
      cash: serializer.fromJson<double>(json['cash']),
      marketValue: serializer.fromJson<double>(json['marketValue']),
      benchmark: serializer.fromJson<double>(json['benchmark']),
      drawdown: serializer.fromJson<double>(json['drawdown']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'runId': serializer.toJson<int>(runId),
      'date': serializer.toJson<String>(date),
      'equity': serializer.toJson<double>(equity),
      'cash': serializer.toJson<double>(cash),
      'marketValue': serializer.toJson<double>(marketValue),
      'benchmark': serializer.toJson<double>(benchmark),
      'drawdown': serializer.toJson<double>(drawdown),
    };
  }

  BtEquityData copyWith({
    int? id,
    int? runId,
    String? date,
    double? equity,
    double? cash,
    double? marketValue,
    double? benchmark,
    double? drawdown,
  }) => BtEquityData(
    id: id ?? this.id,
    runId: runId ?? this.runId,
    date: date ?? this.date,
    equity: equity ?? this.equity,
    cash: cash ?? this.cash,
    marketValue: marketValue ?? this.marketValue,
    benchmark: benchmark ?? this.benchmark,
    drawdown: drawdown ?? this.drawdown,
  );
  BtEquityData copyWithCompanion(BtEquityCompanion data) {
    return BtEquityData(
      id: data.id.present ? data.id.value : this.id,
      runId: data.runId.present ? data.runId.value : this.runId,
      date: data.date.present ? data.date.value : this.date,
      equity: data.equity.present ? data.equity.value : this.equity,
      cash: data.cash.present ? data.cash.value : this.cash,
      marketValue: data.marketValue.present
          ? data.marketValue.value
          : this.marketValue,
      benchmark: data.benchmark.present ? data.benchmark.value : this.benchmark,
      drawdown: data.drawdown.present ? data.drawdown.value : this.drawdown,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BtEquityData(')
          ..write('id: $id, ')
          ..write('runId: $runId, ')
          ..write('date: $date, ')
          ..write('equity: $equity, ')
          ..write('cash: $cash, ')
          ..write('marketValue: $marketValue, ')
          ..write('benchmark: $benchmark, ')
          ..write('drawdown: $drawdown')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    runId,
    date,
    equity,
    cash,
    marketValue,
    benchmark,
    drawdown,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BtEquityData &&
          other.id == this.id &&
          other.runId == this.runId &&
          other.date == this.date &&
          other.equity == this.equity &&
          other.cash == this.cash &&
          other.marketValue == this.marketValue &&
          other.benchmark == this.benchmark &&
          other.drawdown == this.drawdown);
}

class BtEquityCompanion extends UpdateCompanion<BtEquityData> {
  final Value<int> id;
  final Value<int> runId;
  final Value<String> date;
  final Value<double> equity;
  final Value<double> cash;
  final Value<double> marketValue;
  final Value<double> benchmark;
  final Value<double> drawdown;
  const BtEquityCompanion({
    this.id = const Value.absent(),
    this.runId = const Value.absent(),
    this.date = const Value.absent(),
    this.equity = const Value.absent(),
    this.cash = const Value.absent(),
    this.marketValue = const Value.absent(),
    this.benchmark = const Value.absent(),
    this.drawdown = const Value.absent(),
  });
  BtEquityCompanion.insert({
    this.id = const Value.absent(),
    required int runId,
    required String date,
    required double equity,
    required double cash,
    required double marketValue,
    required double benchmark,
    required double drawdown,
  }) : runId = Value(runId),
       date = Value(date),
       equity = Value(equity),
       cash = Value(cash),
       marketValue = Value(marketValue),
       benchmark = Value(benchmark),
       drawdown = Value(drawdown);
  static Insertable<BtEquityData> custom({
    Expression<int>? id,
    Expression<int>? runId,
    Expression<String>? date,
    Expression<double>? equity,
    Expression<double>? cash,
    Expression<double>? marketValue,
    Expression<double>? benchmark,
    Expression<double>? drawdown,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (runId != null) 'run_id': runId,
      if (date != null) 'date': date,
      if (equity != null) 'equity': equity,
      if (cash != null) 'cash': cash,
      if (marketValue != null) 'market_value': marketValue,
      if (benchmark != null) 'benchmark': benchmark,
      if (drawdown != null) 'drawdown': drawdown,
    });
  }

  BtEquityCompanion copyWith({
    Value<int>? id,
    Value<int>? runId,
    Value<String>? date,
    Value<double>? equity,
    Value<double>? cash,
    Value<double>? marketValue,
    Value<double>? benchmark,
    Value<double>? drawdown,
  }) {
    return BtEquityCompanion(
      id: id ?? this.id,
      runId: runId ?? this.runId,
      date: date ?? this.date,
      equity: equity ?? this.equity,
      cash: cash ?? this.cash,
      marketValue: marketValue ?? this.marketValue,
      benchmark: benchmark ?? this.benchmark,
      drawdown: drawdown ?? this.drawdown,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (runId.present) {
      map['run_id'] = Variable<int>(runId.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (equity.present) {
      map['equity'] = Variable<double>(equity.value);
    }
    if (cash.present) {
      map['cash'] = Variable<double>(cash.value);
    }
    if (marketValue.present) {
      map['market_value'] = Variable<double>(marketValue.value);
    }
    if (benchmark.present) {
      map['benchmark'] = Variable<double>(benchmark.value);
    }
    if (drawdown.present) {
      map['drawdown'] = Variable<double>(drawdown.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BtEquityCompanion(')
          ..write('id: $id, ')
          ..write('runId: $runId, ')
          ..write('date: $date, ')
          ..write('equity: $equity, ')
          ..write('cash: $cash, ')
          ..write('marketValue: $marketValue, ')
          ..write('benchmark: $benchmark, ')
          ..write('drawdown: $drawdown')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $DimInstrumentsTable dimInstruments = $DimInstrumentsTable(this);
  late final $DimAccountsTable dimAccounts = $DimAccountsTable(this);
  late final $DimGroupCoefsTable dimGroupCoefs = $DimGroupCoefsTable(this);
  late final $DimCalendarTable dimCalendar = $DimCalendarTable(this);
  late final $DimIndicesTable dimIndices = $DimIndicesTable(this);
  late final $FactQuoteRawTable factQuoteRaw = $FactQuoteRawTable(this);
  late final $FactAdjFactorsTable factAdjFactors = $FactAdjFactorsTable(this);
  late final $FactCorporateActionsTable factCorporateActions =
      $FactCorporateActionsTable(this);
  late final $FactTradesTable factTrades = $FactTradesTable(this);
  late final $FactValuationsTable factValuations = $FactValuationsTable(this);
  late final $FactEventsTable factEvents = $FactEventsTable(this);
  late final $FactQuoteAdjTable factQuoteAdj = $FactQuoteAdjTable(this);
  late final $FactPositionDailyTable factPositionDaily =
      $FactPositionDailyTable(this);
  late final $FactAccountDailyTable factAccountDaily = $FactAccountDailyTable(
    this,
  );
  late final $FactIndicatorDailyTable factIndicatorDaily =
      $FactIndicatorDailyTable(this);
  late final $FactThresholdDailyTable factThresholdDaily =
      $FactThresholdDailyTable(this);
  late final $FactDecisionDailyTable factDecisionDaily =
      $FactDecisionDailyTable(this);
  late final $ParamSetsTable paramSets = $ParamSetsTable(this);
  late final $SuggestionVersionsTable suggestionVersions =
      $SuggestionVersionsTable(this);
  late final $SuggestionItemsTable suggestionItems = $SuggestionItemsTable(
    this,
  );
  late final $CalcStatesTable calcStates = $CalcStatesTable(this);
  late final $RecalcQueueTable recalcQueue = $RecalcQueueTable(this);
  late final $SyncLogsTable syncLogs = $SyncLogsTable(this);
  late final $ImportBatchesTable importBatches = $ImportBatchesTable(this);
  late final $AppMetaTable appMeta = $AppMetaTable(this);
  late final $TrackedInstrumentsTable trackedInstruments =
      $TrackedInstrumentsTable(this);
  late final $BtRunsTable btRuns = $BtRunsTable(this);
  late final $BtTradesTable btTrades = $BtTradesTable(this);
  late final $BtEquityTable btEquity = $BtEquityTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    dimInstruments,
    dimAccounts,
    dimGroupCoefs,
    dimCalendar,
    dimIndices,
    factQuoteRaw,
    factAdjFactors,
    factCorporateActions,
    factTrades,
    factValuations,
    factEvents,
    factQuoteAdj,
    factPositionDaily,
    factAccountDaily,
    factIndicatorDaily,
    factThresholdDaily,
    factDecisionDaily,
    paramSets,
    suggestionVersions,
    suggestionItems,
    calcStates,
    recalcQueue,
    syncLogs,
    importBatches,
    appMeta,
    trackedInstruments,
    btRuns,
    btTrades,
    btEquity,
  ];
}

typedef $$DimInstrumentsTableCreateCompanionBuilder =
    DimInstrumentsCompanion Function({
      required String code,
      Value<String?> name,
      Value<String?> investType,
      Value<String?> investWay,
      Value<String?> indexCode,
      Value<String?> indexName,
      Value<double?> refRatio,
      Value<bool> isInvested,
      Value<String?> groupName,
      Value<bool> isActive,
      Value<String?> indexLinkSource,
      Value<bool> indexLinkLocked,
      Value<int> rowid,
    });
typedef $$DimInstrumentsTableUpdateCompanionBuilder =
    DimInstrumentsCompanion Function({
      Value<String> code,
      Value<String?> name,
      Value<String?> investType,
      Value<String?> investWay,
      Value<String?> indexCode,
      Value<String?> indexName,
      Value<double?> refRatio,
      Value<bool> isInvested,
      Value<String?> groupName,
      Value<bool> isActive,
      Value<String?> indexLinkSource,
      Value<bool> indexLinkLocked,
      Value<int> rowid,
    });

class $$DimInstrumentsTableFilterComposer
    extends Composer<_$AppDatabase, $DimInstrumentsTable> {
  $$DimInstrumentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get investWay => $composableBuilder(
    column: $table.investWay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get indexCode => $composableBuilder(
    column: $table.indexCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get indexName => $composableBuilder(
    column: $table.indexName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get refRatio => $composableBuilder(
    column: $table.refRatio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isInvested => $composableBuilder(
    column: $table.isInvested,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupName => $composableBuilder(
    column: $table.groupName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get indexLinkSource => $composableBuilder(
    column: $table.indexLinkSource,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get indexLinkLocked => $composableBuilder(
    column: $table.indexLinkLocked,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DimInstrumentsTableOrderingComposer
    extends Composer<_$AppDatabase, $DimInstrumentsTable> {
  $$DimInstrumentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get investWay => $composableBuilder(
    column: $table.investWay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get indexCode => $composableBuilder(
    column: $table.indexCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get indexName => $composableBuilder(
    column: $table.indexName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get refRatio => $composableBuilder(
    column: $table.refRatio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isInvested => $composableBuilder(
    column: $table.isInvested,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupName => $composableBuilder(
    column: $table.groupName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get indexLinkSource => $composableBuilder(
    column: $table.indexLinkSource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get indexLinkLocked => $composableBuilder(
    column: $table.indexLinkLocked,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DimInstrumentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DimInstrumentsTable> {
  $$DimInstrumentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get investWay =>
      $composableBuilder(column: $table.investWay, builder: (column) => column);

  GeneratedColumn<String> get indexCode =>
      $composableBuilder(column: $table.indexCode, builder: (column) => column);

  GeneratedColumn<String> get indexName =>
      $composableBuilder(column: $table.indexName, builder: (column) => column);

  GeneratedColumn<double> get refRatio =>
      $composableBuilder(column: $table.refRatio, builder: (column) => column);

  GeneratedColumn<bool> get isInvested => $composableBuilder(
    column: $table.isInvested,
    builder: (column) => column,
  );

  GeneratedColumn<String> get groupName =>
      $composableBuilder(column: $table.groupName, builder: (column) => column);

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<String> get indexLinkSource => $composableBuilder(
    column: $table.indexLinkSource,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get indexLinkLocked => $composableBuilder(
    column: $table.indexLinkLocked,
    builder: (column) => column,
  );
}

class $$DimInstrumentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DimInstrumentsTable,
          DimInstrument,
          $$DimInstrumentsTableFilterComposer,
          $$DimInstrumentsTableOrderingComposer,
          $$DimInstrumentsTableAnnotationComposer,
          $$DimInstrumentsTableCreateCompanionBuilder,
          $$DimInstrumentsTableUpdateCompanionBuilder,
          (
            DimInstrument,
            BaseReferences<_$AppDatabase, $DimInstrumentsTable, DimInstrument>,
          ),
          DimInstrument,
          PrefetchHooks Function()
        > {
  $$DimInstrumentsTableTableManager(
    _$AppDatabase db,
    $DimInstrumentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DimInstrumentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DimInstrumentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DimInstrumentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String?> name = const Value.absent(),
                Value<String?> investType = const Value.absent(),
                Value<String?> investWay = const Value.absent(),
                Value<String?> indexCode = const Value.absent(),
                Value<String?> indexName = const Value.absent(),
                Value<double?> refRatio = const Value.absent(),
                Value<bool> isInvested = const Value.absent(),
                Value<String?> groupName = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<String?> indexLinkSource = const Value.absent(),
                Value<bool> indexLinkLocked = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DimInstrumentsCompanion(
                code: code,
                name: name,
                investType: investType,
                investWay: investWay,
                indexCode: indexCode,
                indexName: indexName,
                refRatio: refRatio,
                isInvested: isInvested,
                groupName: groupName,
                isActive: isActive,
                indexLinkSource: indexLinkSource,
                indexLinkLocked: indexLinkLocked,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                Value<String?> name = const Value.absent(),
                Value<String?> investType = const Value.absent(),
                Value<String?> investWay = const Value.absent(),
                Value<String?> indexCode = const Value.absent(),
                Value<String?> indexName = const Value.absent(),
                Value<double?> refRatio = const Value.absent(),
                Value<bool> isInvested = const Value.absent(),
                Value<String?> groupName = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<String?> indexLinkSource = const Value.absent(),
                Value<bool> indexLinkLocked = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DimInstrumentsCompanion.insert(
                code: code,
                name: name,
                investType: investType,
                investWay: investWay,
                indexCode: indexCode,
                indexName: indexName,
                refRatio: refRatio,
                isInvested: isInvested,
                groupName: groupName,
                isActive: isActive,
                indexLinkSource: indexLinkSource,
                indexLinkLocked: indexLinkLocked,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DimInstrumentsTable, DimInstrument>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DimInstrumentsTable,
                    DimInstrument
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DimInstrumentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DimInstrumentsTable,
      DimInstrument,
      $$DimInstrumentsTableFilterComposer,
      $$DimInstrumentsTableOrderingComposer,
      $$DimInstrumentsTableAnnotationComposer,
      $$DimInstrumentsTableCreateCompanionBuilder,
      $$DimInstrumentsTableUpdateCompanionBuilder,
      (
        DimInstrument,
        BaseReferences<_$AppDatabase, $DimInstrumentsTable, DimInstrument>,
      ),
      DimInstrument,
      PrefetchHooks Function()
    >;
typedef $$DimAccountsTableCreateCompanionBuilder =
    DimAccountsCompanion Function({
      Value<int> id,
      required String holder,
      required String channel,
      required String code,
    });
typedef $$DimAccountsTableUpdateCompanionBuilder =
    DimAccountsCompanion Function({
      Value<int> id,
      Value<String> holder,
      Value<String> channel,
      Value<String> code,
    });

class $$DimAccountsTableFilterComposer
    extends Composer<_$AppDatabase, $DimAccountsTable> {
  $$DimAccountsTableFilterComposer({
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

  ColumnFilters<String> get holder => $composableBuilder(
    column: $table.holder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DimAccountsTableOrderingComposer
    extends Composer<_$AppDatabase, $DimAccountsTable> {
  $$DimAccountsTableOrderingComposer({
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

  ColumnOrderings<String> get holder => $composableBuilder(
    column: $table.holder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DimAccountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DimAccountsTable> {
  $$DimAccountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get holder =>
      $composableBuilder(column: $table.holder, builder: (column) => column);

  GeneratedColumn<String> get channel =>
      $composableBuilder(column: $table.channel, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);
}

class $$DimAccountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DimAccountsTable,
          DimAccount,
          $$DimAccountsTableFilterComposer,
          $$DimAccountsTableOrderingComposer,
          $$DimAccountsTableAnnotationComposer,
          $$DimAccountsTableCreateCompanionBuilder,
          $$DimAccountsTableUpdateCompanionBuilder,
          (
            DimAccount,
            BaseReferences<_$AppDatabase, $DimAccountsTable, DimAccount>,
          ),
          DimAccount,
          PrefetchHooks Function()
        > {
  $$DimAccountsTableTableManager(_$AppDatabase db, $DimAccountsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DimAccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DimAccountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DimAccountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> holder = const Value.absent(),
                Value<String> channel = const Value.absent(),
                Value<String> code = const Value.absent(),
              }) => DimAccountsCompanion(
                id: id,
                holder: holder,
                channel: channel,
                code: code,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String holder,
                required String channel,
                required String code,
              }) => DimAccountsCompanion.insert(
                id: id,
                holder: holder,
                channel: channel,
                code: code,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DimAccountsTable, DimAccount>(table),
                  BaseReferences<_$AppDatabase, $DimAccountsTable, DimAccount>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DimAccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DimAccountsTable,
      DimAccount,
      $$DimAccountsTableFilterComposer,
      $$DimAccountsTableOrderingComposer,
      $$DimAccountsTableAnnotationComposer,
      $$DimAccountsTableCreateCompanionBuilder,
      $$DimAccountsTableUpdateCompanionBuilder,
      (
        DimAccount,
        BaseReferences<_$AppDatabase, $DimAccountsTable, DimAccount>,
      ),
      DimAccount,
      PrefetchHooks Function()
    >;
typedef $$DimGroupCoefsTableCreateCompanionBuilder =
    DimGroupCoefsCompanion Function({
      required String groupName,
      required double coef,
      Value<int> rowid,
    });
typedef $$DimGroupCoefsTableUpdateCompanionBuilder =
    DimGroupCoefsCompanion Function({
      Value<String> groupName,
      Value<double> coef,
      Value<int> rowid,
    });

class $$DimGroupCoefsTableFilterComposer
    extends Composer<_$AppDatabase, $DimGroupCoefsTable> {
  $$DimGroupCoefsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get groupName => $composableBuilder(
    column: $table.groupName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get coef => $composableBuilder(
    column: $table.coef,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DimGroupCoefsTableOrderingComposer
    extends Composer<_$AppDatabase, $DimGroupCoefsTable> {
  $$DimGroupCoefsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get groupName => $composableBuilder(
    column: $table.groupName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get coef => $composableBuilder(
    column: $table.coef,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DimGroupCoefsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DimGroupCoefsTable> {
  $$DimGroupCoefsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get groupName =>
      $composableBuilder(column: $table.groupName, builder: (column) => column);

  GeneratedColumn<double> get coef =>
      $composableBuilder(column: $table.coef, builder: (column) => column);
}

class $$DimGroupCoefsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DimGroupCoefsTable,
          DimGroupCoef,
          $$DimGroupCoefsTableFilterComposer,
          $$DimGroupCoefsTableOrderingComposer,
          $$DimGroupCoefsTableAnnotationComposer,
          $$DimGroupCoefsTableCreateCompanionBuilder,
          $$DimGroupCoefsTableUpdateCompanionBuilder,
          (
            DimGroupCoef,
            BaseReferences<_$AppDatabase, $DimGroupCoefsTable, DimGroupCoef>,
          ),
          DimGroupCoef,
          PrefetchHooks Function()
        > {
  $$DimGroupCoefsTableTableManager(_$AppDatabase db, $DimGroupCoefsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DimGroupCoefsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DimGroupCoefsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DimGroupCoefsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> groupName = const Value.absent(),
                Value<double> coef = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DimGroupCoefsCompanion(
                groupName: groupName,
                coef: coef,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String groupName,
                required double coef,
                Value<int> rowid = const Value.absent(),
              }) => DimGroupCoefsCompanion.insert(
                groupName: groupName,
                coef: coef,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DimGroupCoefsTable, DimGroupCoef>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DimGroupCoefsTable,
                    DimGroupCoef
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DimGroupCoefsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DimGroupCoefsTable,
      DimGroupCoef,
      $$DimGroupCoefsTableFilterComposer,
      $$DimGroupCoefsTableOrderingComposer,
      $$DimGroupCoefsTableAnnotationComposer,
      $$DimGroupCoefsTableCreateCompanionBuilder,
      $$DimGroupCoefsTableUpdateCompanionBuilder,
      (
        DimGroupCoef,
        BaseReferences<_$AppDatabase, $DimGroupCoefsTable, DimGroupCoef>,
      ),
      DimGroupCoef,
      PrefetchHooks Function()
    >;
typedef $$DimCalendarTableCreateCompanionBuilder =
    DimCalendarCompanion Function({
      required String date,
      Value<bool> isTradingDay,
      Value<bool> isMonthEnd,
      Value<bool> isWeekEnd,
      Value<int> rowid,
    });
typedef $$DimCalendarTableUpdateCompanionBuilder =
    DimCalendarCompanion Function({
      Value<String> date,
      Value<bool> isTradingDay,
      Value<bool> isMonthEnd,
      Value<bool> isWeekEnd,
      Value<int> rowid,
    });

class $$DimCalendarTableFilterComposer
    extends Composer<_$AppDatabase, $DimCalendarTable> {
  $$DimCalendarTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isTradingDay => $composableBuilder(
    column: $table.isTradingDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isMonthEnd => $composableBuilder(
    column: $table.isMonthEnd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isWeekEnd => $composableBuilder(
    column: $table.isWeekEnd,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DimCalendarTableOrderingComposer
    extends Composer<_$AppDatabase, $DimCalendarTable> {
  $$DimCalendarTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isTradingDay => $composableBuilder(
    column: $table.isTradingDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isMonthEnd => $composableBuilder(
    column: $table.isMonthEnd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isWeekEnd => $composableBuilder(
    column: $table.isWeekEnd,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DimCalendarTableAnnotationComposer
    extends Composer<_$AppDatabase, $DimCalendarTable> {
  $$DimCalendarTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<bool> get isTradingDay => $composableBuilder(
    column: $table.isTradingDay,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isMonthEnd => $composableBuilder(
    column: $table.isMonthEnd,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isWeekEnd =>
      $composableBuilder(column: $table.isWeekEnd, builder: (column) => column);
}

class $$DimCalendarTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DimCalendarTable,
          DimCalendarData,
          $$DimCalendarTableFilterComposer,
          $$DimCalendarTableOrderingComposer,
          $$DimCalendarTableAnnotationComposer,
          $$DimCalendarTableCreateCompanionBuilder,
          $$DimCalendarTableUpdateCompanionBuilder,
          (
            DimCalendarData,
            BaseReferences<_$AppDatabase, $DimCalendarTable, DimCalendarData>,
          ),
          DimCalendarData,
          PrefetchHooks Function()
        > {
  $$DimCalendarTableTableManager(_$AppDatabase db, $DimCalendarTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DimCalendarTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DimCalendarTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DimCalendarTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> date = const Value.absent(),
                Value<bool> isTradingDay = const Value.absent(),
                Value<bool> isMonthEnd = const Value.absent(),
                Value<bool> isWeekEnd = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DimCalendarCompanion(
                date: date,
                isTradingDay: isTradingDay,
                isMonthEnd: isMonthEnd,
                isWeekEnd: isWeekEnd,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String date,
                Value<bool> isTradingDay = const Value.absent(),
                Value<bool> isMonthEnd = const Value.absent(),
                Value<bool> isWeekEnd = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DimCalendarCompanion.insert(
                date: date,
                isTradingDay: isTradingDay,
                isMonthEnd: isMonthEnd,
                isWeekEnd: isWeekEnd,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DimCalendarTable, DimCalendarData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DimCalendarTable,
                    DimCalendarData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DimCalendarTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DimCalendarTable,
      DimCalendarData,
      $$DimCalendarTableFilterComposer,
      $$DimCalendarTableOrderingComposer,
      $$DimCalendarTableAnnotationComposer,
      $$DimCalendarTableCreateCompanionBuilder,
      $$DimCalendarTableUpdateCompanionBuilder,
      (
        DimCalendarData,
        BaseReferences<_$AppDatabase, $DimCalendarTable, DimCalendarData>,
      ),
      DimCalendarData,
      PrefetchHooks Function()
    >;
typedef $$DimIndicesTableCreateCompanionBuilder = DimIndicesCompanion Function({
  required String code,
  Value<String?> name,
  Value<String?> valuationName,
  Value<String?> investType,
  Value<int> rowid,
});
typedef $$DimIndicesTableUpdateCompanionBuilder = DimIndicesCompanion Function({
  Value<String> code,
  Value<String?> name,
  Value<String?> valuationName,
  Value<String?> investType,
  Value<int> rowid,
});

class $$DimIndicesTableFilterComposer
    extends Composer<_$AppDatabase, $DimIndicesTable> {
  $$DimIndicesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valuationName => $composableBuilder(
    column: $table.valuationName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DimIndicesTableOrderingComposer
    extends Composer<_$AppDatabase, $DimIndicesTable> {
  $$DimIndicesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valuationName => $composableBuilder(
    column: $table.valuationName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DimIndicesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DimIndicesTable> {
  $$DimIndicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get valuationName => $composableBuilder(
    column: $table.valuationName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => column,
  );
}

class $$DimIndicesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DimIndicesTable,
          DimIndice,
          $$DimIndicesTableFilterComposer,
          $$DimIndicesTableOrderingComposer,
          $$DimIndicesTableAnnotationComposer,
          $$DimIndicesTableCreateCompanionBuilder,
          $$DimIndicesTableUpdateCompanionBuilder,
          (
            DimIndice,
            BaseReferences<_$AppDatabase, $DimIndicesTable, DimIndice>,
          ),
          DimIndice,
          PrefetchHooks Function()
        > {
  $$DimIndicesTableTableManager(_$AppDatabase db, $DimIndicesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DimIndicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DimIndicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DimIndicesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String?> name = const Value.absent(),
                Value<String?> valuationName = const Value.absent(),
                Value<String?> investType = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DimIndicesCompanion(
                code: code,
                name: name,
                valuationName: valuationName,
                investType: investType,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                Value<String?> name = const Value.absent(),
                Value<String?> valuationName = const Value.absent(),
                Value<String?> investType = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DimIndicesCompanion.insert(
                code: code,
                name: name,
                valuationName: valuationName,
                investType: investType,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DimIndicesTable, DimIndice>(table),
                  BaseReferences<_$AppDatabase, $DimIndicesTable, DimIndice>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DimIndicesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DimIndicesTable,
      DimIndice,
      $$DimIndicesTableFilterComposer,
      $$DimIndicesTableOrderingComposer,
      $$DimIndicesTableAnnotationComposer,
      $$DimIndicesTableCreateCompanionBuilder,
      $$DimIndicesTableUpdateCompanionBuilder,
      (DimIndice, BaseReferences<_$AppDatabase, $DimIndicesTable, DimIndice>),
      DimIndice,
      PrefetchHooks Function()
    >;
typedef $$FactQuoteRawTableCreateCompanionBuilder =
    FactQuoteRawCompanion Function({
      required String code,
      required String date,
      Value<double?> open,
      Value<double?> high,
      Value<double?> low,
      required double close,
      Value<double?> preClose,
      Value<double?> changePct,
      Value<double?> volume,
      Value<double?> amount,
      Value<double?> turnover,
      Value<double?> amplitude,
      Value<double?> volumeRatio,
      Value<String> source,
      required String fetchedAt,
      Value<int> rowid,
    });
typedef $$FactQuoteRawTableUpdateCompanionBuilder =
    FactQuoteRawCompanion Function({
      Value<String> code,
      Value<String> date,
      Value<double?> open,
      Value<double?> high,
      Value<double?> low,
      Value<double> close,
      Value<double?> preClose,
      Value<double?> changePct,
      Value<double?> volume,
      Value<double?> amount,
      Value<double?> turnover,
      Value<double?> amplitude,
      Value<double?> volumeRatio,
      Value<String> source,
      Value<String> fetchedAt,
      Value<int> rowid,
    });

class $$FactQuoteRawTableFilterComposer
    extends Composer<_$AppDatabase, $FactQuoteRawTable> {
  $$FactQuoteRawTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get open => $composableBuilder(
    column: $table.open,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get high => $composableBuilder(
    column: $table.high,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get low => $composableBuilder(
    column: $table.low,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get close => $composableBuilder(
    column: $table.close,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get preClose => $composableBuilder(
    column: $table.preClose,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get changePct => $composableBuilder(
    column: $table.changePct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get volume => $composableBuilder(
    column: $table.volume,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get turnover => $composableBuilder(
    column: $table.turnover,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amplitude => $composableBuilder(
    column: $table.amplitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get volumeRatio => $composableBuilder(
    column: $table.volumeRatio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactQuoteRawTableOrderingComposer
    extends Composer<_$AppDatabase, $FactQuoteRawTable> {
  $$FactQuoteRawTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get open => $composableBuilder(
    column: $table.open,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get high => $composableBuilder(
    column: $table.high,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get low => $composableBuilder(
    column: $table.low,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get close => $composableBuilder(
    column: $table.close,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get preClose => $composableBuilder(
    column: $table.preClose,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get changePct => $composableBuilder(
    column: $table.changePct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get volume => $composableBuilder(
    column: $table.volume,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get turnover => $composableBuilder(
    column: $table.turnover,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amplitude => $composableBuilder(
    column: $table.amplitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get volumeRatio => $composableBuilder(
    column: $table.volumeRatio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactQuoteRawTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactQuoteRawTable> {
  $$FactQuoteRawTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get open =>
      $composableBuilder(column: $table.open, builder: (column) => column);

  GeneratedColumn<double> get high =>
      $composableBuilder(column: $table.high, builder: (column) => column);

  GeneratedColumn<double> get low =>
      $composableBuilder(column: $table.low, builder: (column) => column);

  GeneratedColumn<double> get close =>
      $composableBuilder(column: $table.close, builder: (column) => column);

  GeneratedColumn<double> get preClose =>
      $composableBuilder(column: $table.preClose, builder: (column) => column);

  GeneratedColumn<double> get changePct =>
      $composableBuilder(column: $table.changePct, builder: (column) => column);

  GeneratedColumn<double> get volume =>
      $composableBuilder(column: $table.volume, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<double> get turnover =>
      $composableBuilder(column: $table.turnover, builder: (column) => column);

  GeneratedColumn<double> get amplitude =>
      $composableBuilder(column: $table.amplitude, builder: (column) => column);

  GeneratedColumn<double> get volumeRatio => $composableBuilder(
    column: $table.volumeRatio,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$FactQuoteRawTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactQuoteRawTable,
          FactQuoteRawData,
          $$FactQuoteRawTableFilterComposer,
          $$FactQuoteRawTableOrderingComposer,
          $$FactQuoteRawTableAnnotationComposer,
          $$FactQuoteRawTableCreateCompanionBuilder,
          $$FactQuoteRawTableUpdateCompanionBuilder,
          (
            FactQuoteRawData,
            BaseReferences<_$AppDatabase, $FactQuoteRawTable, FactQuoteRawData>,
          ),
          FactQuoteRawData,
          PrefetchHooks Function()
        > {
  $$FactQuoteRawTableTableManager(_$AppDatabase db, $FactQuoteRawTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactQuoteRawTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactQuoteRawTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactQuoteRawTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double?> open = const Value.absent(),
                Value<double?> high = const Value.absent(),
                Value<double?> low = const Value.absent(),
                Value<double> close = const Value.absent(),
                Value<double?> preClose = const Value.absent(),
                Value<double?> changePct = const Value.absent(),
                Value<double?> volume = const Value.absent(),
                Value<double?> amount = const Value.absent(),
                Value<double?> turnover = const Value.absent(),
                Value<double?> amplitude = const Value.absent(),
                Value<double?> volumeRatio = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactQuoteRawCompanion(
                code: code,
                date: date,
                open: open,
                high: high,
                low: low,
                close: close,
                preClose: preClose,
                changePct: changePct,
                volume: volume,
                amount: amount,
                turnover: turnover,
                amplitude: amplitude,
                volumeRatio: volumeRatio,
                source: source,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                required String date,
                Value<double?> open = const Value.absent(),
                Value<double?> high = const Value.absent(),
                Value<double?> low = const Value.absent(),
                required double close,
                Value<double?> preClose = const Value.absent(),
                Value<double?> changePct = const Value.absent(),
                Value<double?> volume = const Value.absent(),
                Value<double?> amount = const Value.absent(),
                Value<double?> turnover = const Value.absent(),
                Value<double?> amplitude = const Value.absent(),
                Value<double?> volumeRatio = const Value.absent(),
                Value<String> source = const Value.absent(),
                required String fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => FactQuoteRawCompanion.insert(
                code: code,
                date: date,
                open: open,
                high: high,
                low: low,
                close: close,
                preClose: preClose,
                changePct: changePct,
                volume: volume,
                amount: amount,
                turnover: turnover,
                amplitude: amplitude,
                volumeRatio: volumeRatio,
                source: source,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactQuoteRawTable, FactQuoteRawData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FactQuoteRawTable,
                    FactQuoteRawData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactQuoteRawTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactQuoteRawTable,
      FactQuoteRawData,
      $$FactQuoteRawTableFilterComposer,
      $$FactQuoteRawTableOrderingComposer,
      $$FactQuoteRawTableAnnotationComposer,
      $$FactQuoteRawTableCreateCompanionBuilder,
      $$FactQuoteRawTableUpdateCompanionBuilder,
      (
        FactQuoteRawData,
        BaseReferences<_$AppDatabase, $FactQuoteRawTable, FactQuoteRawData>,
      ),
      FactQuoteRawData,
      PrefetchHooks Function()
    >;
typedef $$FactAdjFactorsTableCreateCompanionBuilder =
    FactAdjFactorsCompanion Function({
      required String code,
      required String exDate,
      Value<double> cashDiv,
      Value<double> bonusRatio,
      Value<double?> rightsPrice,
      Value<double?> rightsRatio,
      required double factor,
      Value<String> source,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$FactAdjFactorsTableUpdateCompanionBuilder =
    FactAdjFactorsCompanion Function({
      Value<String> code,
      Value<String> exDate,
      Value<double> cashDiv,
      Value<double> bonusRatio,
      Value<double?> rightsPrice,
      Value<double?> rightsRatio,
      Value<double> factor,
      Value<String> source,
      Value<String?> note,
      Value<int> rowid,
    });

class $$FactAdjFactorsTableFilterComposer
    extends Composer<_$AppDatabase, $FactAdjFactorsTable> {
  $$FactAdjFactorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exDate => $composableBuilder(
    column: $table.exDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cashDiv => $composableBuilder(
    column: $table.cashDiv,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get bonusRatio => $composableBuilder(
    column: $table.bonusRatio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rightsPrice => $composableBuilder(
    column: $table.rightsPrice,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rightsRatio => $composableBuilder(
    column: $table.rightsRatio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get factor => $composableBuilder(
    column: $table.factor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactAdjFactorsTableOrderingComposer
    extends Composer<_$AppDatabase, $FactAdjFactorsTable> {
  $$FactAdjFactorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exDate => $composableBuilder(
    column: $table.exDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cashDiv => $composableBuilder(
    column: $table.cashDiv,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get bonusRatio => $composableBuilder(
    column: $table.bonusRatio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rightsPrice => $composableBuilder(
    column: $table.rightsPrice,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rightsRatio => $composableBuilder(
    column: $table.rightsRatio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get factor => $composableBuilder(
    column: $table.factor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactAdjFactorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactAdjFactorsTable> {
  $$FactAdjFactorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get exDate =>
      $composableBuilder(column: $table.exDate, builder: (column) => column);

  GeneratedColumn<double> get cashDiv =>
      $composableBuilder(column: $table.cashDiv, builder: (column) => column);

  GeneratedColumn<double> get bonusRatio => $composableBuilder(
    column: $table.bonusRatio,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rightsPrice => $composableBuilder(
    column: $table.rightsPrice,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rightsRatio => $composableBuilder(
    column: $table.rightsRatio,
    builder: (column) => column,
  );

  GeneratedColumn<double> get factor =>
      $composableBuilder(column: $table.factor, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$FactAdjFactorsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactAdjFactorsTable,
          FactAdjFactor,
          $$FactAdjFactorsTableFilterComposer,
          $$FactAdjFactorsTableOrderingComposer,
          $$FactAdjFactorsTableAnnotationComposer,
          $$FactAdjFactorsTableCreateCompanionBuilder,
          $$FactAdjFactorsTableUpdateCompanionBuilder,
          (
            FactAdjFactor,
            BaseReferences<_$AppDatabase, $FactAdjFactorsTable, FactAdjFactor>,
          ),
          FactAdjFactor,
          PrefetchHooks Function()
        > {
  $$FactAdjFactorsTableTableManager(
    _$AppDatabase db,
    $FactAdjFactorsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactAdjFactorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactAdjFactorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactAdjFactorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String> exDate = const Value.absent(),
                Value<double> cashDiv = const Value.absent(),
                Value<double> bonusRatio = const Value.absent(),
                Value<double?> rightsPrice = const Value.absent(),
                Value<double?> rightsRatio = const Value.absent(),
                Value<double> factor = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactAdjFactorsCompanion(
                code: code,
                exDate: exDate,
                cashDiv: cashDiv,
                bonusRatio: bonusRatio,
                rightsPrice: rightsPrice,
                rightsRatio: rightsRatio,
                factor: factor,
                source: source,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                required String exDate,
                Value<double> cashDiv = const Value.absent(),
                Value<double> bonusRatio = const Value.absent(),
                Value<double?> rightsPrice = const Value.absent(),
                Value<double?> rightsRatio = const Value.absent(),
                required double factor,
                Value<String> source = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactAdjFactorsCompanion.insert(
                code: code,
                exDate: exDate,
                cashDiv: cashDiv,
                bonusRatio: bonusRatio,
                rightsPrice: rightsPrice,
                rightsRatio: rightsRatio,
                factor: factor,
                source: source,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactAdjFactorsTable, FactAdjFactor>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FactAdjFactorsTable,
                    FactAdjFactor
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactAdjFactorsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactAdjFactorsTable,
      FactAdjFactor,
      $$FactAdjFactorsTableFilterComposer,
      $$FactAdjFactorsTableOrderingComposer,
      $$FactAdjFactorsTableAnnotationComposer,
      $$FactAdjFactorsTableCreateCompanionBuilder,
      $$FactAdjFactorsTableUpdateCompanionBuilder,
      (
        FactAdjFactor,
        BaseReferences<_$AppDatabase, $FactAdjFactorsTable, FactAdjFactor>,
      ),
      FactAdjFactor,
      PrefetchHooks Function()
    >;
typedef $$FactCorporateActionsTableCreateCompanionBuilder =
    FactCorporateActionsCompanion Function({
      Value<int> id,
      required String code,
      required String exDate,
      required String type,
      required String source,
      Value<int?> refTradeId,
      Value<String?> remark,
    });
typedef $$FactCorporateActionsTableUpdateCompanionBuilder =
    FactCorporateActionsCompanion Function({
      Value<int> id,
      Value<String> code,
      Value<String> exDate,
      Value<String> type,
      Value<String> source,
      Value<int?> refTradeId,
      Value<String?> remark,
    });

class $$FactCorporateActionsTableFilterComposer
    extends Composer<_$AppDatabase, $FactCorporateActionsTable> {
  $$FactCorporateActionsTableFilterComposer({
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

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exDate => $composableBuilder(
    column: $table.exDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get refTradeId => $composableBuilder(
    column: $table.refTradeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remark => $composableBuilder(
    column: $table.remark,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactCorporateActionsTableOrderingComposer
    extends Composer<_$AppDatabase, $FactCorporateActionsTable> {
  $$FactCorporateActionsTableOrderingComposer({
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

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exDate => $composableBuilder(
    column: $table.exDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get refTradeId => $composableBuilder(
    column: $table.refTradeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remark => $composableBuilder(
    column: $table.remark,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactCorporateActionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactCorporateActionsTable> {
  $$FactCorporateActionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get exDate =>
      $composableBuilder(column: $table.exDate, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<int> get refTradeId => $composableBuilder(
    column: $table.refTradeId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remark =>
      $composableBuilder(column: $table.remark, builder: (column) => column);
}

class $$FactCorporateActionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactCorporateActionsTable,
          FactCorporateAction,
          $$FactCorporateActionsTableFilterComposer,
          $$FactCorporateActionsTableOrderingComposer,
          $$FactCorporateActionsTableAnnotationComposer,
          $$FactCorporateActionsTableCreateCompanionBuilder,
          $$FactCorporateActionsTableUpdateCompanionBuilder,
          (
            FactCorporateAction,
            BaseReferences<
              _$AppDatabase,
              $FactCorporateActionsTable,
              FactCorporateAction
            >,
          ),
          FactCorporateAction,
          PrefetchHooks Function()
        > {
  $$FactCorporateActionsTableTableManager(
    _$AppDatabase db,
    $FactCorporateActionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactCorporateActionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactCorporateActionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$FactCorporateActionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String> exDate = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int?> refTradeId = const Value.absent(),
                Value<String?> remark = const Value.absent(),
              }) => FactCorporateActionsCompanion(
                id: id,
                code: code,
                exDate: exDate,
                type: type,
                source: source,
                refTradeId: refTradeId,
                remark: remark,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String code,
                required String exDate,
                required String type,
                required String source,
                Value<int?> refTradeId = const Value.absent(),
                Value<String?> remark = const Value.absent(),
              }) => FactCorporateActionsCompanion.insert(
                id: id,
                code: code,
                exDate: exDate,
                type: type,
                source: source,
                refTradeId: refTradeId,
                remark: remark,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactCorporateActionsTable, FactCorporateAction>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $FactCorporateActionsTable,
                    FactCorporateAction
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactCorporateActionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactCorporateActionsTable,
      FactCorporateAction,
      $$FactCorporateActionsTableFilterComposer,
      $$FactCorporateActionsTableOrderingComposer,
      $$FactCorporateActionsTableAnnotationComposer,
      $$FactCorporateActionsTableCreateCompanionBuilder,
      $$FactCorporateActionsTableUpdateCompanionBuilder,
      (
        FactCorporateAction,
        BaseReferences<
          _$AppDatabase,
          $FactCorporateActionsTable,
          FactCorporateAction
        >,
      ),
      FactCorporateAction,
      PrefetchHooks Function()
    >;
typedef $$FactTradesTableCreateCompanionBuilder = FactTradesCompanion Function({
  Value<int> id,
  required String date,
  required String code,
  Value<String?> name,
  Value<String?> holder,
  Value<String?> channel,
  required double qty,
  Value<double?> price,
  required double amount,
  Value<double?> fee,
  Value<double?> stampTax,
  Value<double?> transferFee,
  required String tradeClass,
  Value<String?> remark,
  Value<String?> importBatch,
  required String dedupKey,
  Value<int?> sourceRow,
});
typedef $$FactTradesTableUpdateCompanionBuilder = FactTradesCompanion Function({
  Value<int> id,
  Value<String> date,
  Value<String> code,
  Value<String?> name,
  Value<String?> holder,
  Value<String?> channel,
  Value<double> qty,
  Value<double?> price,
  Value<double> amount,
  Value<double?> fee,
  Value<double?> stampTax,
  Value<double?> transferFee,
  Value<String> tradeClass,
  Value<String?> remark,
  Value<String?> importBatch,
  Value<String> dedupKey,
  Value<int?> sourceRow,
});

class $$FactTradesTableFilterComposer
    extends Composer<_$AppDatabase, $FactTradesTable> {
  $$FactTradesTableFilterComposer({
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

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get holder => $composableBuilder(
    column: $table.holder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get price => $composableBuilder(
    column: $table.price,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fee => $composableBuilder(
    column: $table.fee,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get stampTax => $composableBuilder(
    column: $table.stampTax,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get transferFee => $composableBuilder(
    column: $table.transferFee,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tradeClass => $composableBuilder(
    column: $table.tradeClass,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remark => $composableBuilder(
    column: $table.remark,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get importBatch => $composableBuilder(
    column: $table.importBatch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sourceRow => $composableBuilder(
    column: $table.sourceRow,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactTradesTableOrderingComposer
    extends Composer<_$AppDatabase, $FactTradesTable> {
  $$FactTradesTableOrderingComposer({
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

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get holder => $composableBuilder(
    column: $table.holder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get price => $composableBuilder(
    column: $table.price,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fee => $composableBuilder(
    column: $table.fee,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get stampTax => $composableBuilder(
    column: $table.stampTax,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get transferFee => $composableBuilder(
    column: $table.transferFee,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tradeClass => $composableBuilder(
    column: $table.tradeClass,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remark => $composableBuilder(
    column: $table.remark,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get importBatch => $composableBuilder(
    column: $table.importBatch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sourceRow => $composableBuilder(
    column: $table.sourceRow,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactTradesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactTradesTable> {
  $$FactTradesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get holder =>
      $composableBuilder(column: $table.holder, builder: (column) => column);

  GeneratedColumn<String> get channel =>
      $composableBuilder(column: $table.channel, builder: (column) => column);

  GeneratedColumn<double> get qty =>
      $composableBuilder(column: $table.qty, builder: (column) => column);

  GeneratedColumn<double> get price =>
      $composableBuilder(column: $table.price, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<double> get fee =>
      $composableBuilder(column: $table.fee, builder: (column) => column);

  GeneratedColumn<double> get stampTax =>
      $composableBuilder(column: $table.stampTax, builder: (column) => column);

  GeneratedColumn<double> get transferFee => $composableBuilder(
    column: $table.transferFee,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tradeClass => $composableBuilder(
    column: $table.tradeClass,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remark =>
      $composableBuilder(column: $table.remark, builder: (column) => column);

  GeneratedColumn<String> get importBatch => $composableBuilder(
    column: $table.importBatch,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dedupKey =>
      $composableBuilder(column: $table.dedupKey, builder: (column) => column);

  GeneratedColumn<int> get sourceRow =>
      $composableBuilder(column: $table.sourceRow, builder: (column) => column);
}

class $$FactTradesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactTradesTable,
          FactTrade,
          $$FactTradesTableFilterComposer,
          $$FactTradesTableOrderingComposer,
          $$FactTradesTableAnnotationComposer,
          $$FactTradesTableCreateCompanionBuilder,
          $$FactTradesTableUpdateCompanionBuilder,
          (
            FactTrade,
            BaseReferences<_$AppDatabase, $FactTradesTable, FactTrade>,
          ),
          FactTrade,
          PrefetchHooks Function()
        > {
  $$FactTradesTableTableManager(_$AppDatabase db, $FactTradesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactTradesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactTradesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactTradesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String?> name = const Value.absent(),
                Value<String?> holder = const Value.absent(),
                Value<String?> channel = const Value.absent(),
                Value<double> qty = const Value.absent(),
                Value<double?> price = const Value.absent(),
                Value<double> amount = const Value.absent(),
                Value<double?> fee = const Value.absent(),
                Value<double?> stampTax = const Value.absent(),
                Value<double?> transferFee = const Value.absent(),
                Value<String> tradeClass = const Value.absent(),
                Value<String?> remark = const Value.absent(),
                Value<String?> importBatch = const Value.absent(),
                Value<String> dedupKey = const Value.absent(),
                Value<int?> sourceRow = const Value.absent(),
              }) => FactTradesCompanion(
                id: id,
                date: date,
                code: code,
                name: name,
                holder: holder,
                channel: channel,
                qty: qty,
                price: price,
                amount: amount,
                fee: fee,
                stampTax: stampTax,
                transferFee: transferFee,
                tradeClass: tradeClass,
                remark: remark,
                importBatch: importBatch,
                dedupKey: dedupKey,
                sourceRow: sourceRow,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String date,
                required String code,
                Value<String?> name = const Value.absent(),
                Value<String?> holder = const Value.absent(),
                Value<String?> channel = const Value.absent(),
                required double qty,
                Value<double?> price = const Value.absent(),
                required double amount,
                Value<double?> fee = const Value.absent(),
                Value<double?> stampTax = const Value.absent(),
                Value<double?> transferFee = const Value.absent(),
                required String tradeClass,
                Value<String?> remark = const Value.absent(),
                Value<String?> importBatch = const Value.absent(),
                required String dedupKey,
                Value<int?> sourceRow = const Value.absent(),
              }) => FactTradesCompanion.insert(
                id: id,
                date: date,
                code: code,
                name: name,
                holder: holder,
                channel: channel,
                qty: qty,
                price: price,
                amount: amount,
                fee: fee,
                stampTax: stampTax,
                transferFee: transferFee,
                tradeClass: tradeClass,
                remark: remark,
                importBatch: importBatch,
                dedupKey: dedupKey,
                sourceRow: sourceRow,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactTradesTable, FactTrade>(table),
                  BaseReferences<_$AppDatabase, $FactTradesTable, FactTrade>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactTradesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactTradesTable,
      FactTrade,
      $$FactTradesTableFilterComposer,
      $$FactTradesTableOrderingComposer,
      $$FactTradesTableAnnotationComposer,
      $$FactTradesTableCreateCompanionBuilder,
      $$FactTradesTableUpdateCompanionBuilder,
      (FactTrade, BaseReferences<_$AppDatabase, $FactTradesTable, FactTrade>),
      FactTrade,
      PrefetchHooks Function()
    >;
typedef $$FactValuationsTableCreateCompanionBuilder =
    FactValuationsCompanion Function({
      required String indexName,
      required String date,
      Value<double?> undervalueRatio,
      Value<double?> pePbPct,
      Value<double?> roe,
      Value<double?> prosperity,
      Value<double?> pePct,
      Value<double?> pbPct,
      Value<double?> divPct,
      Value<String> source,
      Value<String?> batchId,
      Value<int> rowid,
    });
typedef $$FactValuationsTableUpdateCompanionBuilder =
    FactValuationsCompanion Function({
      Value<String> indexName,
      Value<String> date,
      Value<double?> undervalueRatio,
      Value<double?> pePbPct,
      Value<double?> roe,
      Value<double?> prosperity,
      Value<double?> pePct,
      Value<double?> pbPct,
      Value<double?> divPct,
      Value<String> source,
      Value<String?> batchId,
      Value<int> rowid,
    });

class $$FactValuationsTableFilterComposer
    extends Composer<_$AppDatabase, $FactValuationsTable> {
  $$FactValuationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get indexName => $composableBuilder(
    column: $table.indexName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get undervalueRatio => $composableBuilder(
    column: $table.undervalueRatio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get pePbPct => $composableBuilder(
    column: $table.pePbPct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get roe => $composableBuilder(
    column: $table.roe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get prosperity => $composableBuilder(
    column: $table.prosperity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get pePct => $composableBuilder(
    column: $table.pePct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get pbPct => $composableBuilder(
    column: $table.pbPct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get divPct => $composableBuilder(
    column: $table.divPct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactValuationsTableOrderingComposer
    extends Composer<_$AppDatabase, $FactValuationsTable> {
  $$FactValuationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get indexName => $composableBuilder(
    column: $table.indexName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get undervalueRatio => $composableBuilder(
    column: $table.undervalueRatio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get pePbPct => $composableBuilder(
    column: $table.pePbPct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get roe => $composableBuilder(
    column: $table.roe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get prosperity => $composableBuilder(
    column: $table.prosperity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get pePct => $composableBuilder(
    column: $table.pePct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get pbPct => $composableBuilder(
    column: $table.pbPct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get divPct => $composableBuilder(
    column: $table.divPct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactValuationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactValuationsTable> {
  $$FactValuationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get indexName =>
      $composableBuilder(column: $table.indexName, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get undervalueRatio => $composableBuilder(
    column: $table.undervalueRatio,
    builder: (column) => column,
  );

  GeneratedColumn<double> get pePbPct =>
      $composableBuilder(column: $table.pePbPct, builder: (column) => column);

  GeneratedColumn<double> get roe =>
      $composableBuilder(column: $table.roe, builder: (column) => column);

  GeneratedColumn<double> get prosperity => $composableBuilder(
    column: $table.prosperity,
    builder: (column) => column,
  );

  GeneratedColumn<double> get pePct =>
      $composableBuilder(column: $table.pePct, builder: (column) => column);

  GeneratedColumn<double> get pbPct =>
      $composableBuilder(column: $table.pbPct, builder: (column) => column);

  GeneratedColumn<double> get divPct =>
      $composableBuilder(column: $table.divPct, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get batchId =>
      $composableBuilder(column: $table.batchId, builder: (column) => column);
}

class $$FactValuationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactValuationsTable,
          FactValuation,
          $$FactValuationsTableFilterComposer,
          $$FactValuationsTableOrderingComposer,
          $$FactValuationsTableAnnotationComposer,
          $$FactValuationsTableCreateCompanionBuilder,
          $$FactValuationsTableUpdateCompanionBuilder,
          (
            FactValuation,
            BaseReferences<_$AppDatabase, $FactValuationsTable, FactValuation>,
          ),
          FactValuation,
          PrefetchHooks Function()
        > {
  $$FactValuationsTableTableManager(
    _$AppDatabase db,
    $FactValuationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactValuationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactValuationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactValuationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> indexName = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double?> undervalueRatio = const Value.absent(),
                Value<double?> pePbPct = const Value.absent(),
                Value<double?> roe = const Value.absent(),
                Value<double?> prosperity = const Value.absent(),
                Value<double?> pePct = const Value.absent(),
                Value<double?> pbPct = const Value.absent(),
                Value<double?> divPct = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> batchId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactValuationsCompanion(
                indexName: indexName,
                date: date,
                undervalueRatio: undervalueRatio,
                pePbPct: pePbPct,
                roe: roe,
                prosperity: prosperity,
                pePct: pePct,
                pbPct: pbPct,
                divPct: divPct,
                source: source,
                batchId: batchId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String indexName,
                required String date,
                Value<double?> undervalueRatio = const Value.absent(),
                Value<double?> pePbPct = const Value.absent(),
                Value<double?> roe = const Value.absent(),
                Value<double?> prosperity = const Value.absent(),
                Value<double?> pePct = const Value.absent(),
                Value<double?> pbPct = const Value.absent(),
                Value<double?> divPct = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> batchId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactValuationsCompanion.insert(
                indexName: indexName,
                date: date,
                undervalueRatio: undervalueRatio,
                pePbPct: pePbPct,
                roe: roe,
                prosperity: prosperity,
                pePct: pePct,
                pbPct: pbPct,
                divPct: divPct,
                source: source,
                batchId: batchId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactValuationsTable, FactValuation>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FactValuationsTable,
                    FactValuation
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactValuationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactValuationsTable,
      FactValuation,
      $$FactValuationsTableFilterComposer,
      $$FactValuationsTableOrderingComposer,
      $$FactValuationsTableAnnotationComposer,
      $$FactValuationsTableCreateCompanionBuilder,
      $$FactValuationsTableUpdateCompanionBuilder,
      (
        FactValuation,
        BaseReferences<_$AppDatabase, $FactValuationsTable, FactValuation>,
      ),
      FactValuation,
      PrefetchHooks Function()
    >;
typedef $$FactEventsTableCreateCompanionBuilder = FactEventsCompanion Function({
  Value<int> id,
  required String date,
  Value<String?> event,
  Value<String?> detail,
  Value<String?> investType,
  Value<String?> investName,
  Value<double?> impactAmount,
  required String dedupKey,
});
typedef $$FactEventsTableUpdateCompanionBuilder = FactEventsCompanion Function({
  Value<int> id,
  Value<String> date,
  Value<String?> event,
  Value<String?> detail,
  Value<String?> investType,
  Value<String?> investName,
  Value<double?> impactAmount,
  Value<String> dedupKey,
});

class $$FactEventsTableFilterComposer
    extends Composer<_$AppDatabase, $FactEventsTable> {
  $$FactEventsTableFilterComposer({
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

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get event => $composableBuilder(
    column: $table.event,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get investName => $composableBuilder(
    column: $table.investName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get impactAmount => $composableBuilder(
    column: $table.impactAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $FactEventsTable> {
  $$FactEventsTableOrderingComposer({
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

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get event => $composableBuilder(
    column: $table.event,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get investName => $composableBuilder(
    column: $table.investName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get impactAmount => $composableBuilder(
    column: $table.impactAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactEventsTable> {
  $$FactEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get event =>
      $composableBuilder(column: $table.event, builder: (column) => column);

  GeneratedColumn<String> get detail =>
      $composableBuilder(column: $table.detail, builder: (column) => column);

  GeneratedColumn<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get investName => $composableBuilder(
    column: $table.investName,
    builder: (column) => column,
  );

  GeneratedColumn<double> get impactAmount => $composableBuilder(
    column: $table.impactAmount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dedupKey =>
      $composableBuilder(column: $table.dedupKey, builder: (column) => column);
}

class $$FactEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactEventsTable,
          FactEvent,
          $$FactEventsTableFilterComposer,
          $$FactEventsTableOrderingComposer,
          $$FactEventsTableAnnotationComposer,
          $$FactEventsTableCreateCompanionBuilder,
          $$FactEventsTableUpdateCompanionBuilder,
          (
            FactEvent,
            BaseReferences<_$AppDatabase, $FactEventsTable, FactEvent>,
          ),
          FactEvent,
          PrefetchHooks Function()
        > {
  $$FactEventsTableTableManager(_$AppDatabase db, $FactEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String?> event = const Value.absent(),
                Value<String?> detail = const Value.absent(),
                Value<String?> investType = const Value.absent(),
                Value<String?> investName = const Value.absent(),
                Value<double?> impactAmount = const Value.absent(),
                Value<String> dedupKey = const Value.absent(),
              }) => FactEventsCompanion(
                id: id,
                date: date,
                event: event,
                detail: detail,
                investType: investType,
                investName: investName,
                impactAmount: impactAmount,
                dedupKey: dedupKey,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String date,
                Value<String?> event = const Value.absent(),
                Value<String?> detail = const Value.absent(),
                Value<String?> investType = const Value.absent(),
                Value<String?> investName = const Value.absent(),
                Value<double?> impactAmount = const Value.absent(),
                required String dedupKey,
              }) => FactEventsCompanion.insert(
                id: id,
                date: date,
                event: event,
                detail: detail,
                investType: investType,
                investName: investName,
                impactAmount: impactAmount,
                dedupKey: dedupKey,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactEventsTable, FactEvent>(table),
                  BaseReferences<_$AppDatabase, $FactEventsTable, FactEvent>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactEventsTable,
      FactEvent,
      $$FactEventsTableFilterComposer,
      $$FactEventsTableOrderingComposer,
      $$FactEventsTableAnnotationComposer,
      $$FactEventsTableCreateCompanionBuilder,
      $$FactEventsTableUpdateCompanionBuilder,
      (FactEvent, BaseReferences<_$AppDatabase, $FactEventsTable, FactEvent>),
      FactEvent,
      PrefetchHooks Function()
    >;
typedef $$FactQuoteAdjTableCreateCompanionBuilder =
    FactQuoteAdjCompanion Function({
      required String code,
      required String date,
      required double qfqOpen,
      required double qfqHigh,
      required double qfqLow,
      required double qfqClose,
      required double hfqClose,
      required double rawClose,
      required double adjFactor,
      Value<double?> volume,
      Value<int> rowid,
    });
typedef $$FactQuoteAdjTableUpdateCompanionBuilder =
    FactQuoteAdjCompanion Function({
      Value<String> code,
      Value<String> date,
      Value<double> qfqOpen,
      Value<double> qfqHigh,
      Value<double> qfqLow,
      Value<double> qfqClose,
      Value<double> hfqClose,
      Value<double> rawClose,
      Value<double> adjFactor,
      Value<double?> volume,
      Value<int> rowid,
    });

class $$FactQuoteAdjTableFilterComposer
    extends Composer<_$AppDatabase, $FactQuoteAdjTable> {
  $$FactQuoteAdjTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qfqOpen => $composableBuilder(
    column: $table.qfqOpen,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qfqHigh => $composableBuilder(
    column: $table.qfqHigh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qfqLow => $composableBuilder(
    column: $table.qfqLow,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qfqClose => $composableBuilder(
    column: $table.qfqClose,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get hfqClose => $composableBuilder(
    column: $table.hfqClose,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rawClose => $composableBuilder(
    column: $table.rawClose,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get adjFactor => $composableBuilder(
    column: $table.adjFactor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get volume => $composableBuilder(
    column: $table.volume,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactQuoteAdjTableOrderingComposer
    extends Composer<_$AppDatabase, $FactQuoteAdjTable> {
  $$FactQuoteAdjTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qfqOpen => $composableBuilder(
    column: $table.qfqOpen,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qfqHigh => $composableBuilder(
    column: $table.qfqHigh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qfqLow => $composableBuilder(
    column: $table.qfqLow,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qfqClose => $composableBuilder(
    column: $table.qfqClose,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get hfqClose => $composableBuilder(
    column: $table.hfqClose,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rawClose => $composableBuilder(
    column: $table.rawClose,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get adjFactor => $composableBuilder(
    column: $table.adjFactor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get volume => $composableBuilder(
    column: $table.volume,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactQuoteAdjTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactQuoteAdjTable> {
  $$FactQuoteAdjTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get qfqOpen =>
      $composableBuilder(column: $table.qfqOpen, builder: (column) => column);

  GeneratedColumn<double> get qfqHigh =>
      $composableBuilder(column: $table.qfqHigh, builder: (column) => column);

  GeneratedColumn<double> get qfqLow =>
      $composableBuilder(column: $table.qfqLow, builder: (column) => column);

  GeneratedColumn<double> get qfqClose =>
      $composableBuilder(column: $table.qfqClose, builder: (column) => column);

  GeneratedColumn<double> get hfqClose =>
      $composableBuilder(column: $table.hfqClose, builder: (column) => column);

  GeneratedColumn<double> get rawClose =>
      $composableBuilder(column: $table.rawClose, builder: (column) => column);

  GeneratedColumn<double> get adjFactor =>
      $composableBuilder(column: $table.adjFactor, builder: (column) => column);

  GeneratedColumn<double> get volume =>
      $composableBuilder(column: $table.volume, builder: (column) => column);
}

class $$FactQuoteAdjTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactQuoteAdjTable,
          FactQuoteAdjData,
          $$FactQuoteAdjTableFilterComposer,
          $$FactQuoteAdjTableOrderingComposer,
          $$FactQuoteAdjTableAnnotationComposer,
          $$FactQuoteAdjTableCreateCompanionBuilder,
          $$FactQuoteAdjTableUpdateCompanionBuilder,
          (
            FactQuoteAdjData,
            BaseReferences<_$AppDatabase, $FactQuoteAdjTable, FactQuoteAdjData>,
          ),
          FactQuoteAdjData,
          PrefetchHooks Function()
        > {
  $$FactQuoteAdjTableTableManager(_$AppDatabase db, $FactQuoteAdjTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactQuoteAdjTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactQuoteAdjTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactQuoteAdjTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double> qfqOpen = const Value.absent(),
                Value<double> qfqHigh = const Value.absent(),
                Value<double> qfqLow = const Value.absent(),
                Value<double> qfqClose = const Value.absent(),
                Value<double> hfqClose = const Value.absent(),
                Value<double> rawClose = const Value.absent(),
                Value<double> adjFactor = const Value.absent(),
                Value<double?> volume = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactQuoteAdjCompanion(
                code: code,
                date: date,
                qfqOpen: qfqOpen,
                qfqHigh: qfqHigh,
                qfqLow: qfqLow,
                qfqClose: qfqClose,
                hfqClose: hfqClose,
                rawClose: rawClose,
                adjFactor: adjFactor,
                volume: volume,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                required String date,
                required double qfqOpen,
                required double qfqHigh,
                required double qfqLow,
                required double qfqClose,
                required double hfqClose,
                required double rawClose,
                required double adjFactor,
                Value<double?> volume = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactQuoteAdjCompanion.insert(
                code: code,
                date: date,
                qfqOpen: qfqOpen,
                qfqHigh: qfqHigh,
                qfqLow: qfqLow,
                qfqClose: qfqClose,
                hfqClose: hfqClose,
                rawClose: rawClose,
                adjFactor: adjFactor,
                volume: volume,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactQuoteAdjTable, FactQuoteAdjData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FactQuoteAdjTable,
                    FactQuoteAdjData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactQuoteAdjTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactQuoteAdjTable,
      FactQuoteAdjData,
      $$FactQuoteAdjTableFilterComposer,
      $$FactQuoteAdjTableOrderingComposer,
      $$FactQuoteAdjTableAnnotationComposer,
      $$FactQuoteAdjTableCreateCompanionBuilder,
      $$FactQuoteAdjTableUpdateCompanionBuilder,
      (
        FactQuoteAdjData,
        BaseReferences<_$AppDatabase, $FactQuoteAdjTable, FactQuoteAdjData>,
      ),
      FactQuoteAdjData,
      PrefetchHooks Function()
    >;
typedef $$FactPositionDailyTableCreateCompanionBuilder =
    FactPositionDailyCompanion Function({
      required int accountId,
      required String date,
      Value<double?> totalBuyQty,
      Value<double?> totalSellQty,
      Value<double?> holdingQty,
      Value<String?> lastFlatDate,
      Value<double?> openAvgCost,
      Value<double?> todayBuyAmount,
      Value<double?> todayBuyQty,
      Value<double?> todaySellQty,
      Value<double?> sellCost,
      Value<double?> sellProfit,
      Value<double?> investCost,
      Value<double?> balance,
      Value<double?> todayAvgPrice,
      Value<String?> remark,
      Value<int> rowid,
    });
typedef $$FactPositionDailyTableUpdateCompanionBuilder =
    FactPositionDailyCompanion Function({
      Value<int> accountId,
      Value<String> date,
      Value<double?> totalBuyQty,
      Value<double?> totalSellQty,
      Value<double?> holdingQty,
      Value<String?> lastFlatDate,
      Value<double?> openAvgCost,
      Value<double?> todayBuyAmount,
      Value<double?> todayBuyQty,
      Value<double?> todaySellQty,
      Value<double?> sellCost,
      Value<double?> sellProfit,
      Value<double?> investCost,
      Value<double?> balance,
      Value<double?> todayAvgPrice,
      Value<String?> remark,
      Value<int> rowid,
    });

class $$FactPositionDailyTableFilterComposer
    extends Composer<_$AppDatabase, $FactPositionDailyTable> {
  $$FactPositionDailyTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get accountId => $composableBuilder(
    column: $table.accountId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalBuyQty => $composableBuilder(
    column: $table.totalBuyQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalSellQty => $composableBuilder(
    column: $table.totalSellQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get holdingQty => $composableBuilder(
    column: $table.holdingQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastFlatDate => $composableBuilder(
    column: $table.lastFlatDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get openAvgCost => $composableBuilder(
    column: $table.openAvgCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get todayBuyAmount => $composableBuilder(
    column: $table.todayBuyAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get todayBuyQty => $composableBuilder(
    column: $table.todayBuyQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get todaySellQty => $composableBuilder(
    column: $table.todaySellQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sellCost => $composableBuilder(
    column: $table.sellCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sellProfit => $composableBuilder(
    column: $table.sellProfit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get investCost => $composableBuilder(
    column: $table.investCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get balance => $composableBuilder(
    column: $table.balance,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get todayAvgPrice => $composableBuilder(
    column: $table.todayAvgPrice,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remark => $composableBuilder(
    column: $table.remark,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactPositionDailyTableOrderingComposer
    extends Composer<_$AppDatabase, $FactPositionDailyTable> {
  $$FactPositionDailyTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get accountId => $composableBuilder(
    column: $table.accountId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalBuyQty => $composableBuilder(
    column: $table.totalBuyQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalSellQty => $composableBuilder(
    column: $table.totalSellQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get holdingQty => $composableBuilder(
    column: $table.holdingQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastFlatDate => $composableBuilder(
    column: $table.lastFlatDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get openAvgCost => $composableBuilder(
    column: $table.openAvgCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get todayBuyAmount => $composableBuilder(
    column: $table.todayBuyAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get todayBuyQty => $composableBuilder(
    column: $table.todayBuyQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get todaySellQty => $composableBuilder(
    column: $table.todaySellQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sellCost => $composableBuilder(
    column: $table.sellCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sellProfit => $composableBuilder(
    column: $table.sellProfit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get investCost => $composableBuilder(
    column: $table.investCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get balance => $composableBuilder(
    column: $table.balance,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get todayAvgPrice => $composableBuilder(
    column: $table.todayAvgPrice,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remark => $composableBuilder(
    column: $table.remark,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactPositionDailyTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactPositionDailyTable> {
  $$FactPositionDailyTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get accountId =>
      $composableBuilder(column: $table.accountId, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get totalBuyQty => $composableBuilder(
    column: $table.totalBuyQty,
    builder: (column) => column,
  );

  GeneratedColumn<double> get totalSellQty => $composableBuilder(
    column: $table.totalSellQty,
    builder: (column) => column,
  );

  GeneratedColumn<double> get holdingQty => $composableBuilder(
    column: $table.holdingQty,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastFlatDate => $composableBuilder(
    column: $table.lastFlatDate,
    builder: (column) => column,
  );

  GeneratedColumn<double> get openAvgCost => $composableBuilder(
    column: $table.openAvgCost,
    builder: (column) => column,
  );

  GeneratedColumn<double> get todayBuyAmount => $composableBuilder(
    column: $table.todayBuyAmount,
    builder: (column) => column,
  );

  GeneratedColumn<double> get todayBuyQty => $composableBuilder(
    column: $table.todayBuyQty,
    builder: (column) => column,
  );

  GeneratedColumn<double> get todaySellQty => $composableBuilder(
    column: $table.todaySellQty,
    builder: (column) => column,
  );

  GeneratedColumn<double> get sellCost =>
      $composableBuilder(column: $table.sellCost, builder: (column) => column);

  GeneratedColumn<double> get sellProfit => $composableBuilder(
    column: $table.sellProfit,
    builder: (column) => column,
  );

  GeneratedColumn<double> get investCost => $composableBuilder(
    column: $table.investCost,
    builder: (column) => column,
  );

  GeneratedColumn<double> get balance =>
      $composableBuilder(column: $table.balance, builder: (column) => column);

  GeneratedColumn<double> get todayAvgPrice => $composableBuilder(
    column: $table.todayAvgPrice,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remark =>
      $composableBuilder(column: $table.remark, builder: (column) => column);
}

class $$FactPositionDailyTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactPositionDailyTable,
          FactPositionDailyData,
          $$FactPositionDailyTableFilterComposer,
          $$FactPositionDailyTableOrderingComposer,
          $$FactPositionDailyTableAnnotationComposer,
          $$FactPositionDailyTableCreateCompanionBuilder,
          $$FactPositionDailyTableUpdateCompanionBuilder,
          (
            FactPositionDailyData,
            BaseReferences<
              _$AppDatabase,
              $FactPositionDailyTable,
              FactPositionDailyData
            >,
          ),
          FactPositionDailyData,
          PrefetchHooks Function()
        > {
  $$FactPositionDailyTableTableManager(
    _$AppDatabase db,
    $FactPositionDailyTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactPositionDailyTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactPositionDailyTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactPositionDailyTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> accountId = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double?> totalBuyQty = const Value.absent(),
                Value<double?> totalSellQty = const Value.absent(),
                Value<double?> holdingQty = const Value.absent(),
                Value<String?> lastFlatDate = const Value.absent(),
                Value<double?> openAvgCost = const Value.absent(),
                Value<double?> todayBuyAmount = const Value.absent(),
                Value<double?> todayBuyQty = const Value.absent(),
                Value<double?> todaySellQty = const Value.absent(),
                Value<double?> sellCost = const Value.absent(),
                Value<double?> sellProfit = const Value.absent(),
                Value<double?> investCost = const Value.absent(),
                Value<double?> balance = const Value.absent(),
                Value<double?> todayAvgPrice = const Value.absent(),
                Value<String?> remark = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactPositionDailyCompanion(
                accountId: accountId,
                date: date,
                totalBuyQty: totalBuyQty,
                totalSellQty: totalSellQty,
                holdingQty: holdingQty,
                lastFlatDate: lastFlatDate,
                openAvgCost: openAvgCost,
                todayBuyAmount: todayBuyAmount,
                todayBuyQty: todayBuyQty,
                todaySellQty: todaySellQty,
                sellCost: sellCost,
                sellProfit: sellProfit,
                investCost: investCost,
                balance: balance,
                todayAvgPrice: todayAvgPrice,
                remark: remark,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int accountId,
                required String date,
                Value<double?> totalBuyQty = const Value.absent(),
                Value<double?> totalSellQty = const Value.absent(),
                Value<double?> holdingQty = const Value.absent(),
                Value<String?> lastFlatDate = const Value.absent(),
                Value<double?> openAvgCost = const Value.absent(),
                Value<double?> todayBuyAmount = const Value.absent(),
                Value<double?> todayBuyQty = const Value.absent(),
                Value<double?> todaySellQty = const Value.absent(),
                Value<double?> sellCost = const Value.absent(),
                Value<double?> sellProfit = const Value.absent(),
                Value<double?> investCost = const Value.absent(),
                Value<double?> balance = const Value.absent(),
                Value<double?> todayAvgPrice = const Value.absent(),
                Value<String?> remark = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactPositionDailyCompanion.insert(
                accountId: accountId,
                date: date,
                totalBuyQty: totalBuyQty,
                totalSellQty: totalSellQty,
                holdingQty: holdingQty,
                lastFlatDate: lastFlatDate,
                openAvgCost: openAvgCost,
                todayBuyAmount: todayBuyAmount,
                todayBuyQty: todayBuyQty,
                todaySellQty: todaySellQty,
                sellCost: sellCost,
                sellProfit: sellProfit,
                investCost: investCost,
                balance: balance,
                todayAvgPrice: todayAvgPrice,
                remark: remark,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactPositionDailyTable, FactPositionDailyData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $FactPositionDailyTable,
                    FactPositionDailyData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactPositionDailyTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactPositionDailyTable,
      FactPositionDailyData,
      $$FactPositionDailyTableFilterComposer,
      $$FactPositionDailyTableOrderingComposer,
      $$FactPositionDailyTableAnnotationComposer,
      $$FactPositionDailyTableCreateCompanionBuilder,
      $$FactPositionDailyTableUpdateCompanionBuilder,
      (
        FactPositionDailyData,
        BaseReferences<
          _$AppDatabase,
          $FactPositionDailyTable,
          FactPositionDailyData
        >,
      ),
      FactPositionDailyData,
      PrefetchHooks Function()
    >;
typedef $$FactAccountDailyTableCreateCompanionBuilder =
    FactAccountDailyCompanion Function({
      required int accountId,
      required String date,
      Value<double?> investCost,
      Value<double?> balance,
      Value<double?> holdingQty,
      Value<double?> profit,
      Value<String?> lastStatDate,
      Value<double?> balanceDelta,
      Value<double?> investCostDelta,
      Value<double?> profitDelta,
      Value<int> rowid,
    });
typedef $$FactAccountDailyTableUpdateCompanionBuilder =
    FactAccountDailyCompanion Function({
      Value<int> accountId,
      Value<String> date,
      Value<double?> investCost,
      Value<double?> balance,
      Value<double?> holdingQty,
      Value<double?> profit,
      Value<String?> lastStatDate,
      Value<double?> balanceDelta,
      Value<double?> investCostDelta,
      Value<double?> profitDelta,
      Value<int> rowid,
    });

class $$FactAccountDailyTableFilterComposer
    extends Composer<_$AppDatabase, $FactAccountDailyTable> {
  $$FactAccountDailyTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get accountId => $composableBuilder(
    column: $table.accountId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get investCost => $composableBuilder(
    column: $table.investCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get balance => $composableBuilder(
    column: $table.balance,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get holdingQty => $composableBuilder(
    column: $table.holdingQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get profit => $composableBuilder(
    column: $table.profit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastStatDate => $composableBuilder(
    column: $table.lastStatDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get balanceDelta => $composableBuilder(
    column: $table.balanceDelta,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get investCostDelta => $composableBuilder(
    column: $table.investCostDelta,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get profitDelta => $composableBuilder(
    column: $table.profitDelta,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactAccountDailyTableOrderingComposer
    extends Composer<_$AppDatabase, $FactAccountDailyTable> {
  $$FactAccountDailyTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get accountId => $composableBuilder(
    column: $table.accountId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get investCost => $composableBuilder(
    column: $table.investCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get balance => $composableBuilder(
    column: $table.balance,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get holdingQty => $composableBuilder(
    column: $table.holdingQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get profit => $composableBuilder(
    column: $table.profit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastStatDate => $composableBuilder(
    column: $table.lastStatDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get balanceDelta => $composableBuilder(
    column: $table.balanceDelta,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get investCostDelta => $composableBuilder(
    column: $table.investCostDelta,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get profitDelta => $composableBuilder(
    column: $table.profitDelta,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactAccountDailyTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactAccountDailyTable> {
  $$FactAccountDailyTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get accountId =>
      $composableBuilder(column: $table.accountId, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get investCost => $composableBuilder(
    column: $table.investCost,
    builder: (column) => column,
  );

  GeneratedColumn<double> get balance =>
      $composableBuilder(column: $table.balance, builder: (column) => column);

  GeneratedColumn<double> get holdingQty => $composableBuilder(
    column: $table.holdingQty,
    builder: (column) => column,
  );

  GeneratedColumn<double> get profit =>
      $composableBuilder(column: $table.profit, builder: (column) => column);

  GeneratedColumn<String> get lastStatDate => $composableBuilder(
    column: $table.lastStatDate,
    builder: (column) => column,
  );

  GeneratedColumn<double> get balanceDelta => $composableBuilder(
    column: $table.balanceDelta,
    builder: (column) => column,
  );

  GeneratedColumn<double> get investCostDelta => $composableBuilder(
    column: $table.investCostDelta,
    builder: (column) => column,
  );

  GeneratedColumn<double> get profitDelta => $composableBuilder(
    column: $table.profitDelta,
    builder: (column) => column,
  );
}

class $$FactAccountDailyTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactAccountDailyTable,
          FactAccountDailyData,
          $$FactAccountDailyTableFilterComposer,
          $$FactAccountDailyTableOrderingComposer,
          $$FactAccountDailyTableAnnotationComposer,
          $$FactAccountDailyTableCreateCompanionBuilder,
          $$FactAccountDailyTableUpdateCompanionBuilder,
          (
            FactAccountDailyData,
            BaseReferences<
              _$AppDatabase,
              $FactAccountDailyTable,
              FactAccountDailyData
            >,
          ),
          FactAccountDailyData,
          PrefetchHooks Function()
        > {
  $$FactAccountDailyTableTableManager(
    _$AppDatabase db,
    $FactAccountDailyTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactAccountDailyTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactAccountDailyTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactAccountDailyTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> accountId = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double?> investCost = const Value.absent(),
                Value<double?> balance = const Value.absent(),
                Value<double?> holdingQty = const Value.absent(),
                Value<double?> profit = const Value.absent(),
                Value<String?> lastStatDate = const Value.absent(),
                Value<double?> balanceDelta = const Value.absent(),
                Value<double?> investCostDelta = const Value.absent(),
                Value<double?> profitDelta = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactAccountDailyCompanion(
                accountId: accountId,
                date: date,
                investCost: investCost,
                balance: balance,
                holdingQty: holdingQty,
                profit: profit,
                lastStatDate: lastStatDate,
                balanceDelta: balanceDelta,
                investCostDelta: investCostDelta,
                profitDelta: profitDelta,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int accountId,
                required String date,
                Value<double?> investCost = const Value.absent(),
                Value<double?> balance = const Value.absent(),
                Value<double?> holdingQty = const Value.absent(),
                Value<double?> profit = const Value.absent(),
                Value<String?> lastStatDate = const Value.absent(),
                Value<double?> balanceDelta = const Value.absent(),
                Value<double?> investCostDelta = const Value.absent(),
                Value<double?> profitDelta = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactAccountDailyCompanion.insert(
                accountId: accountId,
                date: date,
                investCost: investCost,
                balance: balance,
                holdingQty: holdingQty,
                profit: profit,
                lastStatDate: lastStatDate,
                balanceDelta: balanceDelta,
                investCostDelta: investCostDelta,
                profitDelta: profitDelta,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactAccountDailyTable, FactAccountDailyData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $FactAccountDailyTable,
                    FactAccountDailyData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactAccountDailyTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactAccountDailyTable,
      FactAccountDailyData,
      $$FactAccountDailyTableFilterComposer,
      $$FactAccountDailyTableOrderingComposer,
      $$FactAccountDailyTableAnnotationComposer,
      $$FactAccountDailyTableCreateCompanionBuilder,
      $$FactAccountDailyTableUpdateCompanionBuilder,
      (
        FactAccountDailyData,
        BaseReferences<
          _$AppDatabase,
          $FactAccountDailyTable,
          FactAccountDailyData
        >,
      ),
      FactAccountDailyData,
      PrefetchHooks Function()
    >;
typedef $$FactIndicatorDailyTableCreateCompanionBuilder =
    FactIndicatorDailyCompanion Function({
      required String code,
      required String date,
      required double closeQfq,
      Value<double?> maShort,
      Value<double?> maLong,
      Value<double?> volatility,
      Value<double?> macd,
      Value<double?> macdPct,
      Value<String?> payloadJson,
      Value<String?> calcVersion,
      Value<int> rowid,
    });
typedef $$FactIndicatorDailyTableUpdateCompanionBuilder =
    FactIndicatorDailyCompanion Function({
      Value<String> code,
      Value<String> date,
      Value<double> closeQfq,
      Value<double?> maShort,
      Value<double?> maLong,
      Value<double?> volatility,
      Value<double?> macd,
      Value<double?> macdPct,
      Value<String?> payloadJson,
      Value<String?> calcVersion,
      Value<int> rowid,
    });

class $$FactIndicatorDailyTableFilterComposer
    extends Composer<_$AppDatabase, $FactIndicatorDailyTable> {
  $$FactIndicatorDailyTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get closeQfq => $composableBuilder(
    column: $table.closeQfq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maShort => $composableBuilder(
    column: $table.maShort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maLong => $composableBuilder(
    column: $table.maLong,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get volatility => $composableBuilder(
    column: $table.volatility,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get macd => $composableBuilder(
    column: $table.macd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get macdPct => $composableBuilder(
    column: $table.macdPct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get calcVersion => $composableBuilder(
    column: $table.calcVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactIndicatorDailyTableOrderingComposer
    extends Composer<_$AppDatabase, $FactIndicatorDailyTable> {
  $$FactIndicatorDailyTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get closeQfq => $composableBuilder(
    column: $table.closeQfq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maShort => $composableBuilder(
    column: $table.maShort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maLong => $composableBuilder(
    column: $table.maLong,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get volatility => $composableBuilder(
    column: $table.volatility,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get macd => $composableBuilder(
    column: $table.macd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get macdPct => $composableBuilder(
    column: $table.macdPct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get calcVersion => $composableBuilder(
    column: $table.calcVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactIndicatorDailyTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactIndicatorDailyTable> {
  $$FactIndicatorDailyTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get closeQfq =>
      $composableBuilder(column: $table.closeQfq, builder: (column) => column);

  GeneratedColumn<double> get maShort =>
      $composableBuilder(column: $table.maShort, builder: (column) => column);

  GeneratedColumn<double> get maLong =>
      $composableBuilder(column: $table.maLong, builder: (column) => column);

  GeneratedColumn<double> get volatility => $composableBuilder(
    column: $table.volatility,
    builder: (column) => column,
  );

  GeneratedColumn<double> get macd =>
      $composableBuilder(column: $table.macd, builder: (column) => column);

  GeneratedColumn<double> get macdPct =>
      $composableBuilder(column: $table.macdPct, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get calcVersion => $composableBuilder(
    column: $table.calcVersion,
    builder: (column) => column,
  );
}

class $$FactIndicatorDailyTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactIndicatorDailyTable,
          FactIndicatorDailyData,
          $$FactIndicatorDailyTableFilterComposer,
          $$FactIndicatorDailyTableOrderingComposer,
          $$FactIndicatorDailyTableAnnotationComposer,
          $$FactIndicatorDailyTableCreateCompanionBuilder,
          $$FactIndicatorDailyTableUpdateCompanionBuilder,
          (
            FactIndicatorDailyData,
            BaseReferences<
              _$AppDatabase,
              $FactIndicatorDailyTable,
              FactIndicatorDailyData
            >,
          ),
          FactIndicatorDailyData,
          PrefetchHooks Function()
        > {
  $$FactIndicatorDailyTableTableManager(
    _$AppDatabase db,
    $FactIndicatorDailyTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactIndicatorDailyTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactIndicatorDailyTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactIndicatorDailyTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double> closeQfq = const Value.absent(),
                Value<double?> maShort = const Value.absent(),
                Value<double?> maLong = const Value.absent(),
                Value<double?> volatility = const Value.absent(),
                Value<double?> macd = const Value.absent(),
                Value<double?> macdPct = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
                Value<String?> calcVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactIndicatorDailyCompanion(
                code: code,
                date: date,
                closeQfq: closeQfq,
                maShort: maShort,
                maLong: maLong,
                volatility: volatility,
                macd: macd,
                macdPct: macdPct,
                payloadJson: payloadJson,
                calcVersion: calcVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                required String date,
                required double closeQfq,
                Value<double?> maShort = const Value.absent(),
                Value<double?> maLong = const Value.absent(),
                Value<double?> volatility = const Value.absent(),
                Value<double?> macd = const Value.absent(),
                Value<double?> macdPct = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
                Value<String?> calcVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactIndicatorDailyCompanion.insert(
                code: code,
                date: date,
                closeQfq: closeQfq,
                maShort: maShort,
                maLong: maLong,
                volatility: volatility,
                macd: macd,
                macdPct: macdPct,
                payloadJson: payloadJson,
                calcVersion: calcVersion,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactIndicatorDailyTable, FactIndicatorDailyData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $FactIndicatorDailyTable,
                    FactIndicatorDailyData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactIndicatorDailyTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactIndicatorDailyTable,
      FactIndicatorDailyData,
      $$FactIndicatorDailyTableFilterComposer,
      $$FactIndicatorDailyTableOrderingComposer,
      $$FactIndicatorDailyTableAnnotationComposer,
      $$FactIndicatorDailyTableCreateCompanionBuilder,
      $$FactIndicatorDailyTableUpdateCompanionBuilder,
      (
        FactIndicatorDailyData,
        BaseReferences<
          _$AppDatabase,
          $FactIndicatorDailyTable,
          FactIndicatorDailyData
        >,
      ),
      FactIndicatorDailyData,
      PrefetchHooks Function()
    >;
typedef $$FactThresholdDailyTableCreateCompanionBuilder =
    FactThresholdDailyCompanion Function({
      required String code,
      required String date,
      Value<double?> undervalueRatio,
      Value<double?> priceAdjUndervalue,
      Value<double?> stopLossThreshold,
      Value<double?> takeProfitThreshold,
      Value<double?> baseProfitDiffThreshold,
      Value<double?> takeProfitProfitDiffThreshold,
      Value<double?> reduceThreshold,
      Value<double?> buildBasePriceThreshold,
      Value<String?> payloadJson,
      Value<int> rowid,
    });
typedef $$FactThresholdDailyTableUpdateCompanionBuilder =
    FactThresholdDailyCompanion Function({
      Value<String> code,
      Value<String> date,
      Value<double?> undervalueRatio,
      Value<double?> priceAdjUndervalue,
      Value<double?> stopLossThreshold,
      Value<double?> takeProfitThreshold,
      Value<double?> baseProfitDiffThreshold,
      Value<double?> takeProfitProfitDiffThreshold,
      Value<double?> reduceThreshold,
      Value<double?> buildBasePriceThreshold,
      Value<String?> payloadJson,
      Value<int> rowid,
    });

class $$FactThresholdDailyTableFilterComposer
    extends Composer<_$AppDatabase, $FactThresholdDailyTable> {
  $$FactThresholdDailyTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get undervalueRatio => $composableBuilder(
    column: $table.undervalueRatio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get priceAdjUndervalue => $composableBuilder(
    column: $table.priceAdjUndervalue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get stopLossThreshold => $composableBuilder(
    column: $table.stopLossThreshold,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get takeProfitThreshold => $composableBuilder(
    column: $table.takeProfitThreshold,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get baseProfitDiffThreshold => $composableBuilder(
    column: $table.baseProfitDiffThreshold,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get takeProfitProfitDiffThreshold => $composableBuilder(
    column: $table.takeProfitProfitDiffThreshold,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get reduceThreshold => $composableBuilder(
    column: $table.reduceThreshold,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get buildBasePriceThreshold => $composableBuilder(
    column: $table.buildBasePriceThreshold,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactThresholdDailyTableOrderingComposer
    extends Composer<_$AppDatabase, $FactThresholdDailyTable> {
  $$FactThresholdDailyTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get undervalueRatio => $composableBuilder(
    column: $table.undervalueRatio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get priceAdjUndervalue => $composableBuilder(
    column: $table.priceAdjUndervalue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get stopLossThreshold => $composableBuilder(
    column: $table.stopLossThreshold,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get takeProfitThreshold => $composableBuilder(
    column: $table.takeProfitThreshold,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get baseProfitDiffThreshold => $composableBuilder(
    column: $table.baseProfitDiffThreshold,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get takeProfitProfitDiffThreshold =>
      $composableBuilder(
        column: $table.takeProfitProfitDiffThreshold,
        builder: (column) => ColumnOrderings(column),
      );

  ColumnOrderings<double> get reduceThreshold => $composableBuilder(
    column: $table.reduceThreshold,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get buildBasePriceThreshold => $composableBuilder(
    column: $table.buildBasePriceThreshold,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactThresholdDailyTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactThresholdDailyTable> {
  $$FactThresholdDailyTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get undervalueRatio => $composableBuilder(
    column: $table.undervalueRatio,
    builder: (column) => column,
  );

  GeneratedColumn<double> get priceAdjUndervalue => $composableBuilder(
    column: $table.priceAdjUndervalue,
    builder: (column) => column,
  );

  GeneratedColumn<double> get stopLossThreshold => $composableBuilder(
    column: $table.stopLossThreshold,
    builder: (column) => column,
  );

  GeneratedColumn<double> get takeProfitThreshold => $composableBuilder(
    column: $table.takeProfitThreshold,
    builder: (column) => column,
  );

  GeneratedColumn<double> get baseProfitDiffThreshold => $composableBuilder(
    column: $table.baseProfitDiffThreshold,
    builder: (column) => column,
  );

  GeneratedColumn<double> get takeProfitProfitDiffThreshold =>
      $composableBuilder(
        column: $table.takeProfitProfitDiffThreshold,
        builder: (column) => column,
      );

  GeneratedColumn<double> get reduceThreshold => $composableBuilder(
    column: $table.reduceThreshold,
    builder: (column) => column,
  );

  GeneratedColumn<double> get buildBasePriceThreshold => $composableBuilder(
    column: $table.buildBasePriceThreshold,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$FactThresholdDailyTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactThresholdDailyTable,
          FactThresholdDailyData,
          $$FactThresholdDailyTableFilterComposer,
          $$FactThresholdDailyTableOrderingComposer,
          $$FactThresholdDailyTableAnnotationComposer,
          $$FactThresholdDailyTableCreateCompanionBuilder,
          $$FactThresholdDailyTableUpdateCompanionBuilder,
          (
            FactThresholdDailyData,
            BaseReferences<
              _$AppDatabase,
              $FactThresholdDailyTable,
              FactThresholdDailyData
            >,
          ),
          FactThresholdDailyData,
          PrefetchHooks Function()
        > {
  $$FactThresholdDailyTableTableManager(
    _$AppDatabase db,
    $FactThresholdDailyTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactThresholdDailyTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactThresholdDailyTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactThresholdDailyTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double?> undervalueRatio = const Value.absent(),
                Value<double?> priceAdjUndervalue = const Value.absent(),
                Value<double?> stopLossThreshold = const Value.absent(),
                Value<double?> takeProfitThreshold = const Value.absent(),
                Value<double?> baseProfitDiffThreshold = const Value.absent(),
                Value<double?> takeProfitProfitDiffThreshold =
                    const Value.absent(),
                Value<double?> reduceThreshold = const Value.absent(),
                Value<double?> buildBasePriceThreshold = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactThresholdDailyCompanion(
                code: code,
                date: date,
                undervalueRatio: undervalueRatio,
                priceAdjUndervalue: priceAdjUndervalue,
                stopLossThreshold: stopLossThreshold,
                takeProfitThreshold: takeProfitThreshold,
                baseProfitDiffThreshold: baseProfitDiffThreshold,
                takeProfitProfitDiffThreshold: takeProfitProfitDiffThreshold,
                reduceThreshold: reduceThreshold,
                buildBasePriceThreshold: buildBasePriceThreshold,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                required String date,
                Value<double?> undervalueRatio = const Value.absent(),
                Value<double?> priceAdjUndervalue = const Value.absent(),
                Value<double?> stopLossThreshold = const Value.absent(),
                Value<double?> takeProfitThreshold = const Value.absent(),
                Value<double?> baseProfitDiffThreshold = const Value.absent(),
                Value<double?> takeProfitProfitDiffThreshold =
                    const Value.absent(),
                Value<double?> reduceThreshold = const Value.absent(),
                Value<double?> buildBasePriceThreshold = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactThresholdDailyCompanion.insert(
                code: code,
                date: date,
                undervalueRatio: undervalueRatio,
                priceAdjUndervalue: priceAdjUndervalue,
                stopLossThreshold: stopLossThreshold,
                takeProfitThreshold: takeProfitThreshold,
                baseProfitDiffThreshold: baseProfitDiffThreshold,
                takeProfitProfitDiffThreshold: takeProfitProfitDiffThreshold,
                reduceThreshold: reduceThreshold,
                buildBasePriceThreshold: buildBasePriceThreshold,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactThresholdDailyTable, FactThresholdDailyData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $FactThresholdDailyTable,
                    FactThresholdDailyData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactThresholdDailyTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactThresholdDailyTable,
      FactThresholdDailyData,
      $$FactThresholdDailyTableFilterComposer,
      $$FactThresholdDailyTableOrderingComposer,
      $$FactThresholdDailyTableAnnotationComposer,
      $$FactThresholdDailyTableCreateCompanionBuilder,
      $$FactThresholdDailyTableUpdateCompanionBuilder,
      (
        FactThresholdDailyData,
        BaseReferences<
          _$AppDatabase,
          $FactThresholdDailyTable,
          FactThresholdDailyData
        >,
      ),
      FactThresholdDailyData,
      PrefetchHooks Function()
    >;
typedef $$FactDecisionDailyTableCreateCompanionBuilder =
    FactDecisionDailyCompanion Function({
      required String code,
      required String date,
      Value<double?> investAmount,
      Value<double?> availableInvestAmount,
      Value<double?> availablePosition,
      Value<double?> upStep,
      Value<double?> downStep,
      Value<double?> buyOrderQty,
      Value<double?> sellOrderQty,
      Value<bool> buildBaseFlag,
      Value<double?> buildBaseQty,
      Value<double?> buildBaseAmount,
      Value<bool> adjustFlag,
      Value<int?> paramSetId,
      Value<String?> payloadJson,
      Value<int> rowid,
    });
typedef $$FactDecisionDailyTableUpdateCompanionBuilder =
    FactDecisionDailyCompanion Function({
      Value<String> code,
      Value<String> date,
      Value<double?> investAmount,
      Value<double?> availableInvestAmount,
      Value<double?> availablePosition,
      Value<double?> upStep,
      Value<double?> downStep,
      Value<double?> buyOrderQty,
      Value<double?> sellOrderQty,
      Value<bool> buildBaseFlag,
      Value<double?> buildBaseQty,
      Value<double?> buildBaseAmount,
      Value<bool> adjustFlag,
      Value<int?> paramSetId,
      Value<String?> payloadJson,
      Value<int> rowid,
    });

class $$FactDecisionDailyTableFilterComposer
    extends Composer<_$AppDatabase, $FactDecisionDailyTable> {
  $$FactDecisionDailyTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get investAmount => $composableBuilder(
    column: $table.investAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get availableInvestAmount => $composableBuilder(
    column: $table.availableInvestAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get availablePosition => $composableBuilder(
    column: $table.availablePosition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get upStep => $composableBuilder(
    column: $table.upStep,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get downStep => $composableBuilder(
    column: $table.downStep,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get buyOrderQty => $composableBuilder(
    column: $table.buyOrderQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sellOrderQty => $composableBuilder(
    column: $table.sellOrderQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get buildBaseFlag => $composableBuilder(
    column: $table.buildBaseFlag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get buildBaseQty => $composableBuilder(
    column: $table.buildBaseQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get buildBaseAmount => $composableBuilder(
    column: $table.buildBaseAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get adjustFlag => $composableBuilder(
    column: $table.adjustFlag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paramSetId => $composableBuilder(
    column: $table.paramSetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FactDecisionDailyTableOrderingComposer
    extends Composer<_$AppDatabase, $FactDecisionDailyTable> {
  $$FactDecisionDailyTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get investAmount => $composableBuilder(
    column: $table.investAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get availableInvestAmount => $composableBuilder(
    column: $table.availableInvestAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get availablePosition => $composableBuilder(
    column: $table.availablePosition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get upStep => $composableBuilder(
    column: $table.upStep,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get downStep => $composableBuilder(
    column: $table.downStep,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get buyOrderQty => $composableBuilder(
    column: $table.buyOrderQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sellOrderQty => $composableBuilder(
    column: $table.sellOrderQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get buildBaseFlag => $composableBuilder(
    column: $table.buildBaseFlag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get buildBaseQty => $composableBuilder(
    column: $table.buildBaseQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get buildBaseAmount => $composableBuilder(
    column: $table.buildBaseAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get adjustFlag => $composableBuilder(
    column: $table.adjustFlag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paramSetId => $composableBuilder(
    column: $table.paramSetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FactDecisionDailyTableAnnotationComposer
    extends Composer<_$AppDatabase, $FactDecisionDailyTable> {
  $$FactDecisionDailyTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get investAmount => $composableBuilder(
    column: $table.investAmount,
    builder: (column) => column,
  );

  GeneratedColumn<double> get availableInvestAmount => $composableBuilder(
    column: $table.availableInvestAmount,
    builder: (column) => column,
  );

  GeneratedColumn<double> get availablePosition => $composableBuilder(
    column: $table.availablePosition,
    builder: (column) => column,
  );

  GeneratedColumn<double> get upStep =>
      $composableBuilder(column: $table.upStep, builder: (column) => column);

  GeneratedColumn<double> get downStep =>
      $composableBuilder(column: $table.downStep, builder: (column) => column);

  GeneratedColumn<double> get buyOrderQty => $composableBuilder(
    column: $table.buyOrderQty,
    builder: (column) => column,
  );

  GeneratedColumn<double> get sellOrderQty => $composableBuilder(
    column: $table.sellOrderQty,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get buildBaseFlag => $composableBuilder(
    column: $table.buildBaseFlag,
    builder: (column) => column,
  );

  GeneratedColumn<double> get buildBaseQty => $composableBuilder(
    column: $table.buildBaseQty,
    builder: (column) => column,
  );

  GeneratedColumn<double> get buildBaseAmount => $composableBuilder(
    column: $table.buildBaseAmount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get adjustFlag => $composableBuilder(
    column: $table.adjustFlag,
    builder: (column) => column,
  );

  GeneratedColumn<int> get paramSetId => $composableBuilder(
    column: $table.paramSetId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$FactDecisionDailyTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FactDecisionDailyTable,
          FactDecisionDailyData,
          $$FactDecisionDailyTableFilterComposer,
          $$FactDecisionDailyTableOrderingComposer,
          $$FactDecisionDailyTableAnnotationComposer,
          $$FactDecisionDailyTableCreateCompanionBuilder,
          $$FactDecisionDailyTableUpdateCompanionBuilder,
          (
            FactDecisionDailyData,
            BaseReferences<
              _$AppDatabase,
              $FactDecisionDailyTable,
              FactDecisionDailyData
            >,
          ),
          FactDecisionDailyData,
          PrefetchHooks Function()
        > {
  $$FactDecisionDailyTableTableManager(
    _$AppDatabase db,
    $FactDecisionDailyTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FactDecisionDailyTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FactDecisionDailyTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FactDecisionDailyTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double?> investAmount = const Value.absent(),
                Value<double?> availableInvestAmount = const Value.absent(),
                Value<double?> availablePosition = const Value.absent(),
                Value<double?> upStep = const Value.absent(),
                Value<double?> downStep = const Value.absent(),
                Value<double?> buyOrderQty = const Value.absent(),
                Value<double?> sellOrderQty = const Value.absent(),
                Value<bool> buildBaseFlag = const Value.absent(),
                Value<double?> buildBaseQty = const Value.absent(),
                Value<double?> buildBaseAmount = const Value.absent(),
                Value<bool> adjustFlag = const Value.absent(),
                Value<int?> paramSetId = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactDecisionDailyCompanion(
                code: code,
                date: date,
                investAmount: investAmount,
                availableInvestAmount: availableInvestAmount,
                availablePosition: availablePosition,
                upStep: upStep,
                downStep: downStep,
                buyOrderQty: buyOrderQty,
                sellOrderQty: sellOrderQty,
                buildBaseFlag: buildBaseFlag,
                buildBaseQty: buildBaseQty,
                buildBaseAmount: buildBaseAmount,
                adjustFlag: adjustFlag,
                paramSetId: paramSetId,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                required String date,
                Value<double?> investAmount = const Value.absent(),
                Value<double?> availableInvestAmount = const Value.absent(),
                Value<double?> availablePosition = const Value.absent(),
                Value<double?> upStep = const Value.absent(),
                Value<double?> downStep = const Value.absent(),
                Value<double?> buyOrderQty = const Value.absent(),
                Value<double?> sellOrderQty = const Value.absent(),
                Value<bool> buildBaseFlag = const Value.absent(),
                Value<double?> buildBaseQty = const Value.absent(),
                Value<double?> buildBaseAmount = const Value.absent(),
                Value<bool> adjustFlag = const Value.absent(),
                Value<int?> paramSetId = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FactDecisionDailyCompanion.insert(
                code: code,
                date: date,
                investAmount: investAmount,
                availableInvestAmount: availableInvestAmount,
                availablePosition: availablePosition,
                upStep: upStep,
                downStep: downStep,
                buyOrderQty: buyOrderQty,
                sellOrderQty: sellOrderQty,
                buildBaseFlag: buildBaseFlag,
                buildBaseQty: buildBaseQty,
                buildBaseAmount: buildBaseAmount,
                adjustFlag: adjustFlag,
                paramSetId: paramSetId,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FactDecisionDailyTable, FactDecisionDailyData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $FactDecisionDailyTable,
                    FactDecisionDailyData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FactDecisionDailyTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FactDecisionDailyTable,
      FactDecisionDailyData,
      $$FactDecisionDailyTableFilterComposer,
      $$FactDecisionDailyTableOrderingComposer,
      $$FactDecisionDailyTableAnnotationComposer,
      $$FactDecisionDailyTableCreateCompanionBuilder,
      $$FactDecisionDailyTableUpdateCompanionBuilder,
      (
        FactDecisionDailyData,
        BaseReferences<
          _$AppDatabase,
          $FactDecisionDailyTable,
          FactDecisionDailyData
        >,
      ),
      FactDecisionDailyData,
      PrefetchHooks Function()
    >;
typedef $$ParamSetsTableCreateCompanionBuilder = ParamSetsCompanion Function({
  Value<int> id,
  required String name,
  required String paramsJson,
  Value<int> version,
  Value<bool> isDefault,
  Value<String?> note,
  required String createdAt,
});
typedef $$ParamSetsTableUpdateCompanionBuilder = ParamSetsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> paramsJson,
  Value<int> version,
  Value<bool> isDefault,
  Value<String?> note,
  Value<String> createdAt,
});

class $$ParamSetsTableFilterComposer
    extends Composer<_$AppDatabase, $ParamSetsTable> {
  $$ParamSetsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paramsJson => $composableBuilder(
    column: $table.paramsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ParamSetsTableOrderingComposer
    extends Composer<_$AppDatabase, $ParamSetsTable> {
  $$ParamSetsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paramsJson => $composableBuilder(
    column: $table.paramsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ParamSetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ParamSetsTable> {
  $$ParamSetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get paramsJson => $composableBuilder(
    column: $table.paramsJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ParamSetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ParamSetsTable,
          ParamSet,
          $$ParamSetsTableFilterComposer,
          $$ParamSetsTableOrderingComposer,
          $$ParamSetsTableAnnotationComposer,
          $$ParamSetsTableCreateCompanionBuilder,
          $$ParamSetsTableUpdateCompanionBuilder,
          (ParamSet, BaseReferences<_$AppDatabase, $ParamSetsTable, ParamSet>),
          ParamSet,
          PrefetchHooks Function()
        > {
  $$ParamSetsTableTableManager(_$AppDatabase db, $ParamSetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ParamSetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ParamSetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ParamSetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> paramsJson = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
              }) => ParamSetsCompanion(
                id: id,
                name: name,
                paramsJson: paramsJson,
                version: version,
                isDefault: isDefault,
                note: note,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required String paramsJson,
                Value<int> version = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<String?> note = const Value.absent(),
                required String createdAt,
              }) => ParamSetsCompanion.insert(
                id: id,
                name: name,
                paramsJson: paramsJson,
                version: version,
                isDefault: isDefault,
                note: note,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ParamSetsTable, ParamSet>(table),
                  BaseReferences<_$AppDatabase, $ParamSetsTable, ParamSet>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ParamSetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ParamSetsTable,
      ParamSet,
      $$ParamSetsTableFilterComposer,
      $$ParamSetsTableOrderingComposer,
      $$ParamSetsTableAnnotationComposer,
      $$ParamSetsTableCreateCompanionBuilder,
      $$ParamSetsTableUpdateCompanionBuilder,
      (ParamSet, BaseReferences<_$AppDatabase, $ParamSetsTable, ParamSet>),
      ParamSet,
      PrefetchHooks Function()
    >;
typedef $$SuggestionVersionsTableCreateCompanionBuilder =
    SuggestionVersionsCompanion Function({
      Value<int> id,
      required String effectiveDate,
      Value<int?> paramSetId,
      required String generatedAt,
      Value<String?> note,
      Value<String> status,
      Value<String> source,
    });
typedef $$SuggestionVersionsTableUpdateCompanionBuilder =
    SuggestionVersionsCompanion Function({
      Value<int> id,
      Value<String> effectiveDate,
      Value<int?> paramSetId,
      Value<String> generatedAt,
      Value<String?> note,
      Value<String> status,
      Value<String> source,
    });

class $$SuggestionVersionsTableFilterComposer
    extends Composer<_$AppDatabase, $SuggestionVersionsTable> {
  $$SuggestionVersionsTableFilterComposer({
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

  ColumnFilters<String> get effectiveDate => $composableBuilder(
    column: $table.effectiveDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paramSetId => $composableBuilder(
    column: $table.paramSetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get generatedAt => $composableBuilder(
    column: $table.generatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SuggestionVersionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SuggestionVersionsTable> {
  $$SuggestionVersionsTableOrderingComposer({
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

  ColumnOrderings<String> get effectiveDate => $composableBuilder(
    column: $table.effectiveDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paramSetId => $composableBuilder(
    column: $table.paramSetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get generatedAt => $composableBuilder(
    column: $table.generatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SuggestionVersionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SuggestionVersionsTable> {
  $$SuggestionVersionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get effectiveDate => $composableBuilder(
    column: $table.effectiveDate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get paramSetId => $composableBuilder(
    column: $table.paramSetId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get generatedAt => $composableBuilder(
    column: $table.generatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);
}

class $$SuggestionVersionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SuggestionVersionsTable,
          SuggestionVersion,
          $$SuggestionVersionsTableFilterComposer,
          $$SuggestionVersionsTableOrderingComposer,
          $$SuggestionVersionsTableAnnotationComposer,
          $$SuggestionVersionsTableCreateCompanionBuilder,
          $$SuggestionVersionsTableUpdateCompanionBuilder,
          (
            SuggestionVersion,
            BaseReferences<
              _$AppDatabase,
              $SuggestionVersionsTable,
              SuggestionVersion
            >,
          ),
          SuggestionVersion,
          PrefetchHooks Function()
        > {
  $$SuggestionVersionsTableTableManager(
    _$AppDatabase db,
    $SuggestionVersionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SuggestionVersionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SuggestionVersionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SuggestionVersionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> effectiveDate = const Value.absent(),
                Value<int?> paramSetId = const Value.absent(),
                Value<String> generatedAt = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> source = const Value.absent(),
              }) => SuggestionVersionsCompanion(
                id: id,
                effectiveDate: effectiveDate,
                paramSetId: paramSetId,
                generatedAt: generatedAt,
                note: note,
                status: status,
                source: source,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String effectiveDate,
                Value<int?> paramSetId = const Value.absent(),
                required String generatedAt,
                Value<String?> note = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> source = const Value.absent(),
              }) => SuggestionVersionsCompanion.insert(
                id: id,
                effectiveDate: effectiveDate,
                paramSetId: paramSetId,
                generatedAt: generatedAt,
                note: note,
                status: status,
                source: source,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SuggestionVersionsTable, SuggestionVersion>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $SuggestionVersionsTable,
                    SuggestionVersion
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SuggestionVersionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SuggestionVersionsTable,
      SuggestionVersion,
      $$SuggestionVersionsTableFilterComposer,
      $$SuggestionVersionsTableOrderingComposer,
      $$SuggestionVersionsTableAnnotationComposer,
      $$SuggestionVersionsTableCreateCompanionBuilder,
      $$SuggestionVersionsTableUpdateCompanionBuilder,
      (
        SuggestionVersion,
        BaseReferences<
          _$AppDatabase,
          $SuggestionVersionsTable,
          SuggestionVersion
        >,
      ),
      SuggestionVersion,
      PrefetchHooks Function()
    >;
typedef $$SuggestionItemsTableCreateCompanionBuilder =
    SuggestionItemsCompanion Function({
      Value<int> id,
      required int versionId,
      required String code,
      Value<String?> name,
      Value<String?> holder,
      Value<String?> channel,
      Value<String?> investType,
      Value<double?> upStep,
      Value<double?> downStep,
      Value<double?> buyOrderQty,
      Value<double?> sellOrderQty,
      Value<double?> holdingReturn,
      Value<double?> incrReturn,
      Value<String> changeFlag,
      Value<String?> oldValuesJson,
    });
typedef $$SuggestionItemsTableUpdateCompanionBuilder =
    SuggestionItemsCompanion Function({
      Value<int> id,
      Value<int> versionId,
      Value<String> code,
      Value<String?> name,
      Value<String?> holder,
      Value<String?> channel,
      Value<String?> investType,
      Value<double?> upStep,
      Value<double?> downStep,
      Value<double?> buyOrderQty,
      Value<double?> sellOrderQty,
      Value<double?> holdingReturn,
      Value<double?> incrReturn,
      Value<String> changeFlag,
      Value<String?> oldValuesJson,
    });

class $$SuggestionItemsTableFilterComposer
    extends Composer<_$AppDatabase, $SuggestionItemsTable> {
  $$SuggestionItemsTableFilterComposer({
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

  ColumnFilters<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get holder => $composableBuilder(
    column: $table.holder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get upStep => $composableBuilder(
    column: $table.upStep,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get downStep => $composableBuilder(
    column: $table.downStep,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get buyOrderQty => $composableBuilder(
    column: $table.buyOrderQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sellOrderQty => $composableBuilder(
    column: $table.sellOrderQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get holdingReturn => $composableBuilder(
    column: $table.holdingReturn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get incrReturn => $composableBuilder(
    column: $table.incrReturn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get changeFlag => $composableBuilder(
    column: $table.changeFlag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get oldValuesJson => $composableBuilder(
    column: $table.oldValuesJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SuggestionItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $SuggestionItemsTable> {
  $$SuggestionItemsTableOrderingComposer({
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

  ColumnOrderings<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get holder => $composableBuilder(
    column: $table.holder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get upStep => $composableBuilder(
    column: $table.upStep,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get downStep => $composableBuilder(
    column: $table.downStep,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get buyOrderQty => $composableBuilder(
    column: $table.buyOrderQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sellOrderQty => $composableBuilder(
    column: $table.sellOrderQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get holdingReturn => $composableBuilder(
    column: $table.holdingReturn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get incrReturn => $composableBuilder(
    column: $table.incrReturn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get changeFlag => $composableBuilder(
    column: $table.changeFlag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get oldValuesJson => $composableBuilder(
    column: $table.oldValuesJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SuggestionItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SuggestionItemsTable> {
  $$SuggestionItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get holder =>
      $composableBuilder(column: $table.holder, builder: (column) => column);

  GeneratedColumn<String> get channel =>
      $composableBuilder(column: $table.channel, builder: (column) => column);

  GeneratedColumn<String> get investType => $composableBuilder(
    column: $table.investType,
    builder: (column) => column,
  );

  GeneratedColumn<double> get upStep =>
      $composableBuilder(column: $table.upStep, builder: (column) => column);

  GeneratedColumn<double> get downStep =>
      $composableBuilder(column: $table.downStep, builder: (column) => column);

  GeneratedColumn<double> get buyOrderQty => $composableBuilder(
    column: $table.buyOrderQty,
    builder: (column) => column,
  );

  GeneratedColumn<double> get sellOrderQty => $composableBuilder(
    column: $table.sellOrderQty,
    builder: (column) => column,
  );

  GeneratedColumn<double> get holdingReturn => $composableBuilder(
    column: $table.holdingReturn,
    builder: (column) => column,
  );

  GeneratedColumn<double> get incrReturn => $composableBuilder(
    column: $table.incrReturn,
    builder: (column) => column,
  );

  GeneratedColumn<String> get changeFlag => $composableBuilder(
    column: $table.changeFlag,
    builder: (column) => column,
  );

  GeneratedColumn<String> get oldValuesJson => $composableBuilder(
    column: $table.oldValuesJson,
    builder: (column) => column,
  );
}

class $$SuggestionItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SuggestionItemsTable,
          SuggestionItem,
          $$SuggestionItemsTableFilterComposer,
          $$SuggestionItemsTableOrderingComposer,
          $$SuggestionItemsTableAnnotationComposer,
          $$SuggestionItemsTableCreateCompanionBuilder,
          $$SuggestionItemsTableUpdateCompanionBuilder,
          (
            SuggestionItem,
            BaseReferences<
              _$AppDatabase,
              $SuggestionItemsTable,
              SuggestionItem
            >,
          ),
          SuggestionItem,
          PrefetchHooks Function()
        > {
  $$SuggestionItemsTableTableManager(
    _$AppDatabase db,
    $SuggestionItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SuggestionItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SuggestionItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SuggestionItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> versionId = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String?> name = const Value.absent(),
                Value<String?> holder = const Value.absent(),
                Value<String?> channel = const Value.absent(),
                Value<String?> investType = const Value.absent(),
                Value<double?> upStep = const Value.absent(),
                Value<double?> downStep = const Value.absent(),
                Value<double?> buyOrderQty = const Value.absent(),
                Value<double?> sellOrderQty = const Value.absent(),
                Value<double?> holdingReturn = const Value.absent(),
                Value<double?> incrReturn = const Value.absent(),
                Value<String> changeFlag = const Value.absent(),
                Value<String?> oldValuesJson = const Value.absent(),
              }) => SuggestionItemsCompanion(
                id: id,
                versionId: versionId,
                code: code,
                name: name,
                holder: holder,
                channel: channel,
                investType: investType,
                upStep: upStep,
                downStep: downStep,
                buyOrderQty: buyOrderQty,
                sellOrderQty: sellOrderQty,
                holdingReturn: holdingReturn,
                incrReturn: incrReturn,
                changeFlag: changeFlag,
                oldValuesJson: oldValuesJson,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int versionId,
                required String code,
                Value<String?> name = const Value.absent(),
                Value<String?> holder = const Value.absent(),
                Value<String?> channel = const Value.absent(),
                Value<String?> investType = const Value.absent(),
                Value<double?> upStep = const Value.absent(),
                Value<double?> downStep = const Value.absent(),
                Value<double?> buyOrderQty = const Value.absent(),
                Value<double?> sellOrderQty = const Value.absent(),
                Value<double?> holdingReturn = const Value.absent(),
                Value<double?> incrReturn = const Value.absent(),
                Value<String> changeFlag = const Value.absent(),
                Value<String?> oldValuesJson = const Value.absent(),
              }) => SuggestionItemsCompanion.insert(
                id: id,
                versionId: versionId,
                code: code,
                name: name,
                holder: holder,
                channel: channel,
                investType: investType,
                upStep: upStep,
                downStep: downStep,
                buyOrderQty: buyOrderQty,
                sellOrderQty: sellOrderQty,
                holdingReturn: holdingReturn,
                incrReturn: incrReturn,
                changeFlag: changeFlag,
                oldValuesJson: oldValuesJson,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SuggestionItemsTable, SuggestionItem>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SuggestionItemsTable,
                    SuggestionItem
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SuggestionItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SuggestionItemsTable,
      SuggestionItem,
      $$SuggestionItemsTableFilterComposer,
      $$SuggestionItemsTableOrderingComposer,
      $$SuggestionItemsTableAnnotationComposer,
      $$SuggestionItemsTableCreateCompanionBuilder,
      $$SuggestionItemsTableUpdateCompanionBuilder,
      (
        SuggestionItem,
        BaseReferences<_$AppDatabase, $SuggestionItemsTable, SuggestionItem>,
      ),
      SuggestionItem,
      PrefetchHooks Function()
    >;
typedef $$CalcStatesTableCreateCompanionBuilder = CalcStatesCompanion Function({
  required String layer,
  Value<String?> lastDate,
  Value<String?> lastRunAt,
  Value<String> status,
  Value<String?> note,
  Value<int> rowid,
});
typedef $$CalcStatesTableUpdateCompanionBuilder = CalcStatesCompanion Function({
  Value<String> layer,
  Value<String?> lastDate,
  Value<String?> lastRunAt,
  Value<String> status,
  Value<String?> note,
  Value<int> rowid,
});

class $$CalcStatesTableFilterComposer
    extends Composer<_$AppDatabase, $CalcStatesTable> {
  $$CalcStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get layer => $composableBuilder(
    column: $table.layer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastDate => $composableBuilder(
    column: $table.lastDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastRunAt => $composableBuilder(
    column: $table.lastRunAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CalcStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $CalcStatesTable> {
  $$CalcStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get layer => $composableBuilder(
    column: $table.layer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastDate => $composableBuilder(
    column: $table.lastDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastRunAt => $composableBuilder(
    column: $table.lastRunAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CalcStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalcStatesTable> {
  $$CalcStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get layer =>
      $composableBuilder(column: $table.layer, builder: (column) => column);

  GeneratedColumn<String> get lastDate =>
      $composableBuilder(column: $table.lastDate, builder: (column) => column);

  GeneratedColumn<String> get lastRunAt =>
      $composableBuilder(column: $table.lastRunAt, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$CalcStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CalcStatesTable,
          CalcState,
          $$CalcStatesTableFilterComposer,
          $$CalcStatesTableOrderingComposer,
          $$CalcStatesTableAnnotationComposer,
          $$CalcStatesTableCreateCompanionBuilder,
          $$CalcStatesTableUpdateCompanionBuilder,
          (
            CalcState,
            BaseReferences<_$AppDatabase, $CalcStatesTable, CalcState>,
          ),
          CalcState,
          PrefetchHooks Function()
        > {
  $$CalcStatesTableTableManager(_$AppDatabase db, $CalcStatesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalcStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CalcStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CalcStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> layer = const Value.absent(),
                Value<String?> lastDate = const Value.absent(),
                Value<String?> lastRunAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalcStatesCompanion(
                layer: layer,
                lastDate: lastDate,
                lastRunAt: lastRunAt,
                status: status,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String layer,
                Value<String?> lastDate = const Value.absent(),
                Value<String?> lastRunAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalcStatesCompanion.insert(
                layer: layer,
                lastDate: lastDate,
                lastRunAt: lastRunAt,
                status: status,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CalcStatesTable, CalcState>(table),
                  BaseReferences<_$AppDatabase, $CalcStatesTable, CalcState>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CalcStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CalcStatesTable,
      CalcState,
      $$CalcStatesTableFilterComposer,
      $$CalcStatesTableOrderingComposer,
      $$CalcStatesTableAnnotationComposer,
      $$CalcStatesTableCreateCompanionBuilder,
      $$CalcStatesTableUpdateCompanionBuilder,
      (CalcState, BaseReferences<_$AppDatabase, $CalcStatesTable, CalcState>),
      CalcState,
      PrefetchHooks Function()
    >;
typedef $$RecalcQueueTableCreateCompanionBuilder =
    RecalcQueueCompanion Function({
      Value<int> id,
      required String layer,
      required String scope,
      Value<String?> fromDate,
      Value<String?> reason,
      Value<String> state,
      required String createdAt,
      Value<String?> updatedAt,
    });
typedef $$RecalcQueueTableUpdateCompanionBuilder =
    RecalcQueueCompanion Function({
      Value<int> id,
      Value<String> layer,
      Value<String> scope,
      Value<String?> fromDate,
      Value<String?> reason,
      Value<String> state,
      Value<String> createdAt,
      Value<String?> updatedAt,
    });

class $$RecalcQueueTableFilterComposer
    extends Composer<_$AppDatabase, $RecalcQueueTable> {
  $$RecalcQueueTableFilterComposer({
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

  ColumnFilters<String> get layer => $composableBuilder(
    column: $table.layer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fromDate => $composableBuilder(
    column: $table.fromDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecalcQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $RecalcQueueTable> {
  $$RecalcQueueTableOrderingComposer({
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

  ColumnOrderings<String> get layer => $composableBuilder(
    column: $table.layer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fromDate => $composableBuilder(
    column: $table.fromDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecalcQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecalcQueueTable> {
  $$RecalcQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get layer =>
      $composableBuilder(column: $table.layer, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<String> get fromDate =>
      $composableBuilder(column: $table.fromDate, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$RecalcQueueTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecalcQueueTable,
          RecalcQueueData,
          $$RecalcQueueTableFilterComposer,
          $$RecalcQueueTableOrderingComposer,
          $$RecalcQueueTableAnnotationComposer,
          $$RecalcQueueTableCreateCompanionBuilder,
          $$RecalcQueueTableUpdateCompanionBuilder,
          (
            RecalcQueueData,
            BaseReferences<_$AppDatabase, $RecalcQueueTable, RecalcQueueData>,
          ),
          RecalcQueueData,
          PrefetchHooks Function()
        > {
  $$RecalcQueueTableTableManager(_$AppDatabase db, $RecalcQueueTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecalcQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecalcQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecalcQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> layer = const Value.absent(),
                Value<String> scope = const Value.absent(),
                Value<String?> fromDate = const Value.absent(),
                Value<String?> reason = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
              }) => RecalcQueueCompanion(
                id: id,
                layer: layer,
                scope: scope,
                fromDate: fromDate,
                reason: reason,
                state: state,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String layer,
                required String scope,
                Value<String?> fromDate = const Value.absent(),
                Value<String?> reason = const Value.absent(),
                Value<String> state = const Value.absent(),
                required String createdAt,
                Value<String?> updatedAt = const Value.absent(),
              }) => RecalcQueueCompanion.insert(
                id: id,
                layer: layer,
                scope: scope,
                fromDate: fromDate,
                reason: reason,
                state: state,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecalcQueueTable, RecalcQueueData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RecalcQueueTable,
                    RecalcQueueData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecalcQueueTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecalcQueueTable,
      RecalcQueueData,
      $$RecalcQueueTableFilterComposer,
      $$RecalcQueueTableOrderingComposer,
      $$RecalcQueueTableAnnotationComposer,
      $$RecalcQueueTableCreateCompanionBuilder,
      $$RecalcQueueTableUpdateCompanionBuilder,
      (
        RecalcQueueData,
        BaseReferences<_$AppDatabase, $RecalcQueueTable, RecalcQueueData>,
      ),
      RecalcQueueData,
      PrefetchHooks Function()
    >;
typedef $$SyncLogsTableCreateCompanionBuilder = SyncLogsCompanion Function({
  Value<int> id,
  required String kind,
  Value<String?> target,
  required String startedAt,
  Value<String?> finishedAt,
  Value<int?> rows,
  Value<bool> ok,
  Value<String?> message,
});
typedef $$SyncLogsTableUpdateCompanionBuilder = SyncLogsCompanion Function({
  Value<int> id,
  Value<String> kind,
  Value<String?> target,
  Value<String> startedAt,
  Value<String?> finishedAt,
  Value<int?> rows,
  Value<bool> ok,
  Value<String?> message,
});

class $$SyncLogsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncLogsTable> {
  $$SyncLogsTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rows => $composableBuilder(
    column: $table.rows,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get ok => $composableBuilder(
    column: $table.ok,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncLogsTable> {
  $$SyncLogsTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rows => $composableBuilder(
    column: $table.rows,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get ok => $composableBuilder(
    column: $table.ok,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncLogsTable> {
  $$SyncLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get target =>
      $composableBuilder(column: $table.target, builder: (column) => column);

  GeneratedColumn<String> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rows =>
      $composableBuilder(column: $table.rows, builder: (column) => column);

  GeneratedColumn<bool> get ok =>
      $composableBuilder(column: $table.ok, builder: (column) => column);

  GeneratedColumn<String> get message =>
      $composableBuilder(column: $table.message, builder: (column) => column);
}

class $$SyncLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncLogsTable,
          SyncLog,
          $$SyncLogsTableFilterComposer,
          $$SyncLogsTableOrderingComposer,
          $$SyncLogsTableAnnotationComposer,
          $$SyncLogsTableCreateCompanionBuilder,
          $$SyncLogsTableUpdateCompanionBuilder,
          (SyncLog, BaseReferences<_$AppDatabase, $SyncLogsTable, SyncLog>),
          SyncLog,
          PrefetchHooks Function()
        > {
  $$SyncLogsTableTableManager(_$AppDatabase db, $SyncLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> target = const Value.absent(),
                Value<String> startedAt = const Value.absent(),
                Value<String?> finishedAt = const Value.absent(),
                Value<int?> rows = const Value.absent(),
                Value<bool> ok = const Value.absent(),
                Value<String?> message = const Value.absent(),
              }) => SyncLogsCompanion(
                id: id,
                kind: kind,
                target: target,
                startedAt: startedAt,
                finishedAt: finishedAt,
                rows: rows,
                ok: ok,
                message: message,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String kind,
                Value<String?> target = const Value.absent(),
                required String startedAt,
                Value<String?> finishedAt = const Value.absent(),
                Value<int?> rows = const Value.absent(),
                Value<bool> ok = const Value.absent(),
                Value<String?> message = const Value.absent(),
              }) => SyncLogsCompanion.insert(
                id: id,
                kind: kind,
                target: target,
                startedAt: startedAt,
                finishedAt: finishedAt,
                rows: rows,
                ok: ok,
                message: message,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncLogsTable, SyncLog>(table),
                  BaseReferences<_$AppDatabase, $SyncLogsTable, SyncLog>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncLogsTable,
      SyncLog,
      $$SyncLogsTableFilterComposer,
      $$SyncLogsTableOrderingComposer,
      $$SyncLogsTableAnnotationComposer,
      $$SyncLogsTableCreateCompanionBuilder,
      $$SyncLogsTableUpdateCompanionBuilder,
      (SyncLog, BaseReferences<_$AppDatabase, $SyncLogsTable, SyncLog>),
      SyncLog,
      PrefetchHooks Function()
    >;
typedef $$ImportBatchesTableCreateCompanionBuilder =
    ImportBatchesCompanion Function({
      required String id,
      required String kind,
      Value<String?> sourceFile,
      required String startedAt,
      Value<String?> finishedAt,
      Value<int?> totalRows,
      Value<int?> insertedRows,
      Value<int?> updatedRows,
      Value<int?> skippedRows,
      Value<bool> ok,
      Value<String?> message,
      Value<int> rowid,
    });
typedef $$ImportBatchesTableUpdateCompanionBuilder =
    ImportBatchesCompanion Function({
      Value<String> id,
      Value<String> kind,
      Value<String?> sourceFile,
      Value<String> startedAt,
      Value<String?> finishedAt,
      Value<int?> totalRows,
      Value<int?> insertedRows,
      Value<int?> updatedRows,
      Value<int?> skippedRows,
      Value<bool> ok,
      Value<String?> message,
      Value<int> rowid,
    });

class $$ImportBatchesTableFilterComposer
    extends Composer<_$AppDatabase, $ImportBatchesTable> {
  $$ImportBatchesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceFile => $composableBuilder(
    column: $table.sourceFile,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalRows => $composableBuilder(
    column: $table.totalRows,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get insertedRows => $composableBuilder(
    column: $table.insertedRows,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedRows => $composableBuilder(
    column: $table.updatedRows,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get skippedRows => $composableBuilder(
    column: $table.skippedRows,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get ok => $composableBuilder(
    column: $table.ok,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ImportBatchesTableOrderingComposer
    extends Composer<_$AppDatabase, $ImportBatchesTable> {
  $$ImportBatchesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceFile => $composableBuilder(
    column: $table.sourceFile,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalRows => $composableBuilder(
    column: $table.totalRows,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get insertedRows => $composableBuilder(
    column: $table.insertedRows,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedRows => $composableBuilder(
    column: $table.updatedRows,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get skippedRows => $composableBuilder(
    column: $table.skippedRows,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get ok => $composableBuilder(
    column: $table.ok,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ImportBatchesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ImportBatchesTable> {
  $$ImportBatchesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get sourceFile => $composableBuilder(
    column: $table.sourceFile,
    builder: (column) => column,
  );

  GeneratedColumn<String> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalRows =>
      $composableBuilder(column: $table.totalRows, builder: (column) => column);

  GeneratedColumn<int> get insertedRows => $composableBuilder(
    column: $table.insertedRows,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedRows => $composableBuilder(
    column: $table.updatedRows,
    builder: (column) => column,
  );

  GeneratedColumn<int> get skippedRows => $composableBuilder(
    column: $table.skippedRows,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get ok =>
      $composableBuilder(column: $table.ok, builder: (column) => column);

  GeneratedColumn<String> get message =>
      $composableBuilder(column: $table.message, builder: (column) => column);
}

class $$ImportBatchesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ImportBatchesTable,
          ImportBatche,
          $$ImportBatchesTableFilterComposer,
          $$ImportBatchesTableOrderingComposer,
          $$ImportBatchesTableAnnotationComposer,
          $$ImportBatchesTableCreateCompanionBuilder,
          $$ImportBatchesTableUpdateCompanionBuilder,
          (
            ImportBatche,
            BaseReferences<_$AppDatabase, $ImportBatchesTable, ImportBatche>,
          ),
          ImportBatche,
          PrefetchHooks Function()
        > {
  $$ImportBatchesTableTableManager(_$AppDatabase db, $ImportBatchesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ImportBatchesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ImportBatchesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ImportBatchesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> sourceFile = const Value.absent(),
                Value<String> startedAt = const Value.absent(),
                Value<String?> finishedAt = const Value.absent(),
                Value<int?> totalRows = const Value.absent(),
                Value<int?> insertedRows = const Value.absent(),
                Value<int?> updatedRows = const Value.absent(),
                Value<int?> skippedRows = const Value.absent(),
                Value<bool> ok = const Value.absent(),
                Value<String?> message = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ImportBatchesCompanion(
                id: id,
                kind: kind,
                sourceFile: sourceFile,
                startedAt: startedAt,
                finishedAt: finishedAt,
                totalRows: totalRows,
                insertedRows: insertedRows,
                updatedRows: updatedRows,
                skippedRows: skippedRows,
                ok: ok,
                message: message,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                Value<String?> sourceFile = const Value.absent(),
                required String startedAt,
                Value<String?> finishedAt = const Value.absent(),
                Value<int?> totalRows = const Value.absent(),
                Value<int?> insertedRows = const Value.absent(),
                Value<int?> updatedRows = const Value.absent(),
                Value<int?> skippedRows = const Value.absent(),
                Value<bool> ok = const Value.absent(),
                Value<String?> message = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ImportBatchesCompanion.insert(
                id: id,
                kind: kind,
                sourceFile: sourceFile,
                startedAt: startedAt,
                finishedAt: finishedAt,
                totalRows: totalRows,
                insertedRows: insertedRows,
                updatedRows: updatedRows,
                skippedRows: skippedRows,
                ok: ok,
                message: message,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ImportBatchesTable, ImportBatche>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ImportBatchesTable,
                    ImportBatche
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ImportBatchesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ImportBatchesTable,
      ImportBatche,
      $$ImportBatchesTableFilterComposer,
      $$ImportBatchesTableOrderingComposer,
      $$ImportBatchesTableAnnotationComposer,
      $$ImportBatchesTableCreateCompanionBuilder,
      $$ImportBatchesTableUpdateCompanionBuilder,
      (
        ImportBatche,
        BaseReferences<_$AppDatabase, $ImportBatchesTable, ImportBatche>,
      ),
      ImportBatche,
      PrefetchHooks Function()
    >;
typedef $$AppMetaTableCreateCompanionBuilder = AppMetaCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$AppMetaTableUpdateCompanionBuilder = AppMetaCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$AppMetaTableFilterComposer
    extends Composer<_$AppDatabase, $AppMetaTable> {
  $$AppMetaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppMetaTableOrderingComposer
    extends Composer<_$AppDatabase, $AppMetaTable> {
  $$AppMetaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppMetaTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppMetaTable> {
  $$AppMetaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppMetaTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppMetaTable,
          AppMetaData,
          $$AppMetaTableFilterComposer,
          $$AppMetaTableOrderingComposer,
          $$AppMetaTableAnnotationComposer,
          $$AppMetaTableCreateCompanionBuilder,
          $$AppMetaTableUpdateCompanionBuilder,
          (
            AppMetaData,
            BaseReferences<_$AppDatabase, $AppMetaTable, AppMetaData>,
          ),
          AppMetaData,
          PrefetchHooks Function()
        > {
  $$AppMetaTableTableManager(_$AppDatabase db, $AppMetaTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppMetaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppMetaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppMetaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppMetaCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => AppMetaCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppMetaTable, AppMetaData>(table),
                  BaseReferences<_$AppDatabase, $AppMetaTable, AppMetaData>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppMetaTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppMetaTable,
      AppMetaData,
      $$AppMetaTableFilterComposer,
      $$AppMetaTableOrderingComposer,
      $$AppMetaTableAnnotationComposer,
      $$AppMetaTableCreateCompanionBuilder,
      $$AppMetaTableUpdateCompanionBuilder,
      (AppMetaData, BaseReferences<_$AppDatabase, $AppMetaTable, AppMetaData>),
      AppMetaData,
      PrefetchHooks Function()
    >;
typedef $$TrackedInstrumentsTableCreateCompanionBuilder =
    TrackedInstrumentsCompanion Function({
      required String code,
      Value<String?> note,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$TrackedInstrumentsTableUpdateCompanionBuilder =
    TrackedInstrumentsCompanion Function({
      Value<String> code,
      Value<String?> note,
      Value<String> createdAt,
      Value<int> rowid,
    });

class $$TrackedInstrumentsTableFilterComposer
    extends Composer<_$AppDatabase, $TrackedInstrumentsTable> {
  $$TrackedInstrumentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TrackedInstrumentsTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackedInstrumentsTable> {
  $$TrackedInstrumentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TrackedInstrumentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackedInstrumentsTable> {
  $$TrackedInstrumentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$TrackedInstrumentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrackedInstrumentsTable,
          TrackedInstrument,
          $$TrackedInstrumentsTableFilterComposer,
          $$TrackedInstrumentsTableOrderingComposer,
          $$TrackedInstrumentsTableAnnotationComposer,
          $$TrackedInstrumentsTableCreateCompanionBuilder,
          $$TrackedInstrumentsTableUpdateCompanionBuilder,
          (
            TrackedInstrument,
            BaseReferences<
              _$AppDatabase,
              $TrackedInstrumentsTable,
              TrackedInstrument
            >,
          ),
          TrackedInstrument,
          PrefetchHooks Function()
        > {
  $$TrackedInstrumentsTableTableManager(
    _$AppDatabase db,
    $TrackedInstrumentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackedInstrumentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackedInstrumentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackedInstrumentsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackedInstrumentsCompanion(
                code: code,
                note: note,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                Value<String?> note = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => TrackedInstrumentsCompanion.insert(
                code: code,
                note: note,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TrackedInstrumentsTable, TrackedInstrument>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $TrackedInstrumentsTable,
                    TrackedInstrument
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TrackedInstrumentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrackedInstrumentsTable,
      TrackedInstrument,
      $$TrackedInstrumentsTableFilterComposer,
      $$TrackedInstrumentsTableOrderingComposer,
      $$TrackedInstrumentsTableAnnotationComposer,
      $$TrackedInstrumentsTableCreateCompanionBuilder,
      $$TrackedInstrumentsTableUpdateCompanionBuilder,
      (
        TrackedInstrument,
        BaseReferences<
          _$AppDatabase,
          $TrackedInstrumentsTable,
          TrackedInstrument
        >,
      ),
      TrackedInstrument,
      PrefetchHooks Function()
    >;
typedef $$BtRunsTableCreateCompanionBuilder = BtRunsCompanion Function({
  Value<int> id,
  Value<String> name,
  required String createdAt,
  required String startDate,
  required String endDate,
  required String codesJson,
  required String configJson,
  required String paramsJson,
  Value<String?> paramName,
  Value<int?> paramVersion,
  required double initialCapital,
  required double endEquity,
  required double totalReturn,
  required double annualizedReturn,
  required double maxDrawdown,
  Value<double?> winRate,
  required double turnoverRate,
  required int tradeCount,
  required double totalFee,
  required double realizedPnl,
  required double unrealizedPnl,
  required double benchmarkReturn,
  Value<bool> benchmarkAvailable,
  Value<String?> dataFingerprint,
  Value<String?> calcVersion,
  Value<String> status,
  Value<String?> note,
});
typedef $$BtRunsTableUpdateCompanionBuilder = BtRunsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> createdAt,
  Value<String> startDate,
  Value<String> endDate,
  Value<String> codesJson,
  Value<String> configJson,
  Value<String> paramsJson,
  Value<String?> paramName,
  Value<int?> paramVersion,
  Value<double> initialCapital,
  Value<double> endEquity,
  Value<double> totalReturn,
  Value<double> annualizedReturn,
  Value<double> maxDrawdown,
  Value<double?> winRate,
  Value<double> turnoverRate,
  Value<int> tradeCount,
  Value<double> totalFee,
  Value<double> realizedPnl,
  Value<double> unrealizedPnl,
  Value<double> benchmarkReturn,
  Value<bool> benchmarkAvailable,
  Value<String?> dataFingerprint,
  Value<String?> calcVersion,
  Value<String> status,
  Value<String?> note,
});

class $$BtRunsTableFilterComposer
    extends Composer<_$AppDatabase, $BtRunsTable> {
  $$BtRunsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get codesJson => $composableBuilder(
    column: $table.codesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paramsJson => $composableBuilder(
    column: $table.paramsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paramName => $composableBuilder(
    column: $table.paramName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paramVersion => $composableBuilder(
    column: $table.paramVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get initialCapital => $composableBuilder(
    column: $table.initialCapital,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get endEquity => $composableBuilder(
    column: $table.endEquity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalReturn => $composableBuilder(
    column: $table.totalReturn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get annualizedReturn => $composableBuilder(
    column: $table.annualizedReturn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maxDrawdown => $composableBuilder(
    column: $table.maxDrawdown,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get winRate => $composableBuilder(
    column: $table.winRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get turnoverRate => $composableBuilder(
    column: $table.turnoverRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tradeCount => $composableBuilder(
    column: $table.tradeCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalFee => $composableBuilder(
    column: $table.totalFee,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get realizedPnl => $composableBuilder(
    column: $table.realizedPnl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get unrealizedPnl => $composableBuilder(
    column: $table.unrealizedPnl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get benchmarkReturn => $composableBuilder(
    column: $table.benchmarkReturn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get benchmarkAvailable => $composableBuilder(
    column: $table.benchmarkAvailable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dataFingerprint => $composableBuilder(
    column: $table.dataFingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get calcVersion => $composableBuilder(
    column: $table.calcVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BtRunsTableOrderingComposer
    extends Composer<_$AppDatabase, $BtRunsTable> {
  $$BtRunsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get codesJson => $composableBuilder(
    column: $table.codesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paramsJson => $composableBuilder(
    column: $table.paramsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paramName => $composableBuilder(
    column: $table.paramName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paramVersion => $composableBuilder(
    column: $table.paramVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get initialCapital => $composableBuilder(
    column: $table.initialCapital,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get endEquity => $composableBuilder(
    column: $table.endEquity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalReturn => $composableBuilder(
    column: $table.totalReturn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get annualizedReturn => $composableBuilder(
    column: $table.annualizedReturn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maxDrawdown => $composableBuilder(
    column: $table.maxDrawdown,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get winRate => $composableBuilder(
    column: $table.winRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get turnoverRate => $composableBuilder(
    column: $table.turnoverRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tradeCount => $composableBuilder(
    column: $table.tradeCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalFee => $composableBuilder(
    column: $table.totalFee,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get realizedPnl => $composableBuilder(
    column: $table.realizedPnl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get unrealizedPnl => $composableBuilder(
    column: $table.unrealizedPnl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get benchmarkReturn => $composableBuilder(
    column: $table.benchmarkReturn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get benchmarkAvailable => $composableBuilder(
    column: $table.benchmarkAvailable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dataFingerprint => $composableBuilder(
    column: $table.dataFingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get calcVersion => $composableBuilder(
    column: $table.calcVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BtRunsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BtRunsTable> {
  $$BtRunsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<String> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);

  GeneratedColumn<String> get codesJson =>
      $composableBuilder(column: $table.codesJson, builder: (column) => column);

  GeneratedColumn<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get paramsJson => $composableBuilder(
    column: $table.paramsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get paramName =>
      $composableBuilder(column: $table.paramName, builder: (column) => column);

  GeneratedColumn<int> get paramVersion => $composableBuilder(
    column: $table.paramVersion,
    builder: (column) => column,
  );

  GeneratedColumn<double> get initialCapital => $composableBuilder(
    column: $table.initialCapital,
    builder: (column) => column,
  );

  GeneratedColumn<double> get endEquity =>
      $composableBuilder(column: $table.endEquity, builder: (column) => column);

  GeneratedColumn<double> get totalReturn => $composableBuilder(
    column: $table.totalReturn,
    builder: (column) => column,
  );

  GeneratedColumn<double> get annualizedReturn => $composableBuilder(
    column: $table.annualizedReturn,
    builder: (column) => column,
  );

  GeneratedColumn<double> get maxDrawdown => $composableBuilder(
    column: $table.maxDrawdown,
    builder: (column) => column,
  );

  GeneratedColumn<double> get winRate =>
      $composableBuilder(column: $table.winRate, builder: (column) => column);

  GeneratedColumn<double> get turnoverRate => $composableBuilder(
    column: $table.turnoverRate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get tradeCount => $composableBuilder(
    column: $table.tradeCount,
    builder: (column) => column,
  );

  GeneratedColumn<double> get totalFee =>
      $composableBuilder(column: $table.totalFee, builder: (column) => column);

  GeneratedColumn<double> get realizedPnl => $composableBuilder(
    column: $table.realizedPnl,
    builder: (column) => column,
  );

  GeneratedColumn<double> get unrealizedPnl => $composableBuilder(
    column: $table.unrealizedPnl,
    builder: (column) => column,
  );

  GeneratedColumn<double> get benchmarkReturn => $composableBuilder(
    column: $table.benchmarkReturn,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get benchmarkAvailable => $composableBuilder(
    column: $table.benchmarkAvailable,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dataFingerprint => $composableBuilder(
    column: $table.dataFingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<String> get calcVersion => $composableBuilder(
    column: $table.calcVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$BtRunsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BtRunsTable,
          BtRun,
          $$BtRunsTableFilterComposer,
          $$BtRunsTableOrderingComposer,
          $$BtRunsTableAnnotationComposer,
          $$BtRunsTableCreateCompanionBuilder,
          $$BtRunsTableUpdateCompanionBuilder,
          (BtRun, BaseReferences<_$AppDatabase, $BtRunsTable, BtRun>),
          BtRun,
          PrefetchHooks Function()
        > {
  $$BtRunsTableTableManager(_$AppDatabase db, $BtRunsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BtRunsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BtRunsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BtRunsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String> startDate = const Value.absent(),
                Value<String> endDate = const Value.absent(),
                Value<String> codesJson = const Value.absent(),
                Value<String> configJson = const Value.absent(),
                Value<String> paramsJson = const Value.absent(),
                Value<String?> paramName = const Value.absent(),
                Value<int?> paramVersion = const Value.absent(),
                Value<double> initialCapital = const Value.absent(),
                Value<double> endEquity = const Value.absent(),
                Value<double> totalReturn = const Value.absent(),
                Value<double> annualizedReturn = const Value.absent(),
                Value<double> maxDrawdown = const Value.absent(),
                Value<double?> winRate = const Value.absent(),
                Value<double> turnoverRate = const Value.absent(),
                Value<int> tradeCount = const Value.absent(),
                Value<double> totalFee = const Value.absent(),
                Value<double> realizedPnl = const Value.absent(),
                Value<double> unrealizedPnl = const Value.absent(),
                Value<double> benchmarkReturn = const Value.absent(),
                Value<bool> benchmarkAvailable = const Value.absent(),
                Value<String?> dataFingerprint = const Value.absent(),
                Value<String?> calcVersion = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> note = const Value.absent(),
              }) => BtRunsCompanion(
                id: id,
                name: name,
                createdAt: createdAt,
                startDate: startDate,
                endDate: endDate,
                codesJson: codesJson,
                configJson: configJson,
                paramsJson: paramsJson,
                paramName: paramName,
                paramVersion: paramVersion,
                initialCapital: initialCapital,
                endEquity: endEquity,
                totalReturn: totalReturn,
                annualizedReturn: annualizedReturn,
                maxDrawdown: maxDrawdown,
                winRate: winRate,
                turnoverRate: turnoverRate,
                tradeCount: tradeCount,
                totalFee: totalFee,
                realizedPnl: realizedPnl,
                unrealizedPnl: unrealizedPnl,
                benchmarkReturn: benchmarkReturn,
                benchmarkAvailable: benchmarkAvailable,
                dataFingerprint: dataFingerprint,
                calcVersion: calcVersion,
                status: status,
                note: note,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                required String createdAt,
                required String startDate,
                required String endDate,
                required String codesJson,
                required String configJson,
                required String paramsJson,
                Value<String?> paramName = const Value.absent(),
                Value<int?> paramVersion = const Value.absent(),
                required double initialCapital,
                required double endEquity,
                required double totalReturn,
                required double annualizedReturn,
                required double maxDrawdown,
                Value<double?> winRate = const Value.absent(),
                required double turnoverRate,
                required int tradeCount,
                required double totalFee,
                required double realizedPnl,
                required double unrealizedPnl,
                required double benchmarkReturn,
                Value<bool> benchmarkAvailable = const Value.absent(),
                Value<String?> dataFingerprint = const Value.absent(),
                Value<String?> calcVersion = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> note = const Value.absent(),
              }) => BtRunsCompanion.insert(
                id: id,
                name: name,
                createdAt: createdAt,
                startDate: startDate,
                endDate: endDate,
                codesJson: codesJson,
                configJson: configJson,
                paramsJson: paramsJson,
                paramName: paramName,
                paramVersion: paramVersion,
                initialCapital: initialCapital,
                endEquity: endEquity,
                totalReturn: totalReturn,
                annualizedReturn: annualizedReturn,
                maxDrawdown: maxDrawdown,
                winRate: winRate,
                turnoverRate: turnoverRate,
                tradeCount: tradeCount,
                totalFee: totalFee,
                realizedPnl: realizedPnl,
                unrealizedPnl: unrealizedPnl,
                benchmarkReturn: benchmarkReturn,
                benchmarkAvailable: benchmarkAvailable,
                dataFingerprint: dataFingerprint,
                calcVersion: calcVersion,
                status: status,
                note: note,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BtRunsTable, BtRun>(table),
                  BaseReferences<_$AppDatabase, $BtRunsTable, BtRun>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BtRunsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BtRunsTable,
      BtRun,
      $$BtRunsTableFilterComposer,
      $$BtRunsTableOrderingComposer,
      $$BtRunsTableAnnotationComposer,
      $$BtRunsTableCreateCompanionBuilder,
      $$BtRunsTableUpdateCompanionBuilder,
      (BtRun, BaseReferences<_$AppDatabase, $BtRunsTable, BtRun>),
      BtRun,
      PrefetchHooks Function()
    >;
typedef $$BtTradesTableCreateCompanionBuilder = BtTradesCompanion Function({
  Value<int> id,
  required int runId,
  required int seq,
  required String date,
  required String code,
  required String side,
  required String reason,
  required double price,
  required double qty,
  required double amount,
  required double fee,
  Value<double?> realizedPnl,
  required double cashAfter,
  required double positionAfter,
  Value<String?> note,
});
typedef $$BtTradesTableUpdateCompanionBuilder = BtTradesCompanion Function({
  Value<int> id,
  Value<int> runId,
  Value<int> seq,
  Value<String> date,
  Value<String> code,
  Value<String> side,
  Value<String> reason,
  Value<double> price,
  Value<double> qty,
  Value<double> amount,
  Value<double> fee,
  Value<double?> realizedPnl,
  Value<double> cashAfter,
  Value<double> positionAfter,
  Value<String?> note,
});

class $$BtTradesTableFilterComposer
    extends Composer<_$AppDatabase, $BtTradesTable> {
  $$BtTradesTableFilterComposer({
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

  ColumnFilters<int> get runId => $composableBuilder(
    column: $table.runId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get side => $composableBuilder(
    column: $table.side,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get price => $composableBuilder(
    column: $table.price,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fee => $composableBuilder(
    column: $table.fee,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get realizedPnl => $composableBuilder(
    column: $table.realizedPnl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cashAfter => $composableBuilder(
    column: $table.cashAfter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get positionAfter => $composableBuilder(
    column: $table.positionAfter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BtTradesTableOrderingComposer
    extends Composer<_$AppDatabase, $BtTradesTable> {
  $$BtTradesTableOrderingComposer({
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

  ColumnOrderings<int> get runId => $composableBuilder(
    column: $table.runId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get side => $composableBuilder(
    column: $table.side,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get price => $composableBuilder(
    column: $table.price,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fee => $composableBuilder(
    column: $table.fee,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get realizedPnl => $composableBuilder(
    column: $table.realizedPnl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cashAfter => $composableBuilder(
    column: $table.cashAfter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get positionAfter => $composableBuilder(
    column: $table.positionAfter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BtTradesTableAnnotationComposer
    extends Composer<_$AppDatabase, $BtTradesTable> {
  $$BtTradesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get runId =>
      $composableBuilder(column: $table.runId, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get side =>
      $composableBuilder(column: $table.side, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<double> get price =>
      $composableBuilder(column: $table.price, builder: (column) => column);

  GeneratedColumn<double> get qty =>
      $composableBuilder(column: $table.qty, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<double> get fee =>
      $composableBuilder(column: $table.fee, builder: (column) => column);

  GeneratedColumn<double> get realizedPnl => $composableBuilder(
    column: $table.realizedPnl,
    builder: (column) => column,
  );

  GeneratedColumn<double> get cashAfter =>
      $composableBuilder(column: $table.cashAfter, builder: (column) => column);

  GeneratedColumn<double> get positionAfter => $composableBuilder(
    column: $table.positionAfter,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$BtTradesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BtTradesTable,
          BtTrade,
          $$BtTradesTableFilterComposer,
          $$BtTradesTableOrderingComposer,
          $$BtTradesTableAnnotationComposer,
          $$BtTradesTableCreateCompanionBuilder,
          $$BtTradesTableUpdateCompanionBuilder,
          (BtTrade, BaseReferences<_$AppDatabase, $BtTradesTable, BtTrade>),
          BtTrade,
          PrefetchHooks Function()
        > {
  $$BtTradesTableTableManager(_$AppDatabase db, $BtTradesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BtTradesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BtTradesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BtTradesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> runId = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String> side = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<double> price = const Value.absent(),
                Value<double> qty = const Value.absent(),
                Value<double> amount = const Value.absent(),
                Value<double> fee = const Value.absent(),
                Value<double?> realizedPnl = const Value.absent(),
                Value<double> cashAfter = const Value.absent(),
                Value<double> positionAfter = const Value.absent(),
                Value<String?> note = const Value.absent(),
              }) => BtTradesCompanion(
                id: id,
                runId: runId,
                seq: seq,
                date: date,
                code: code,
                side: side,
                reason: reason,
                price: price,
                qty: qty,
                amount: amount,
                fee: fee,
                realizedPnl: realizedPnl,
                cashAfter: cashAfter,
                positionAfter: positionAfter,
                note: note,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int runId,
                required int seq,
                required String date,
                required String code,
                required String side,
                required String reason,
                required double price,
                required double qty,
                required double amount,
                required double fee,
                Value<double?> realizedPnl = const Value.absent(),
                required double cashAfter,
                required double positionAfter,
                Value<String?> note = const Value.absent(),
              }) => BtTradesCompanion.insert(
                id: id,
                runId: runId,
                seq: seq,
                date: date,
                code: code,
                side: side,
                reason: reason,
                price: price,
                qty: qty,
                amount: amount,
                fee: fee,
                realizedPnl: realizedPnl,
                cashAfter: cashAfter,
                positionAfter: positionAfter,
                note: note,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BtTradesTable, BtTrade>(table),
                  BaseReferences<_$AppDatabase, $BtTradesTable, BtTrade>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BtTradesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BtTradesTable,
      BtTrade,
      $$BtTradesTableFilterComposer,
      $$BtTradesTableOrderingComposer,
      $$BtTradesTableAnnotationComposer,
      $$BtTradesTableCreateCompanionBuilder,
      $$BtTradesTableUpdateCompanionBuilder,
      (BtTrade, BaseReferences<_$AppDatabase, $BtTradesTable, BtTrade>),
      BtTrade,
      PrefetchHooks Function()
    >;
typedef $$BtEquityTableCreateCompanionBuilder = BtEquityCompanion Function({
  Value<int> id,
  required int runId,
  required String date,
  required double equity,
  required double cash,
  required double marketValue,
  required double benchmark,
  required double drawdown,
});
typedef $$BtEquityTableUpdateCompanionBuilder = BtEquityCompanion Function({
  Value<int> id,
  Value<int> runId,
  Value<String> date,
  Value<double> equity,
  Value<double> cash,
  Value<double> marketValue,
  Value<double> benchmark,
  Value<double> drawdown,
});

class $$BtEquityTableFilterComposer
    extends Composer<_$AppDatabase, $BtEquityTable> {
  $$BtEquityTableFilterComposer({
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

  ColumnFilters<int> get runId => $composableBuilder(
    column: $table.runId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get equity => $composableBuilder(
    column: $table.equity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cash => $composableBuilder(
    column: $table.cash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get marketValue => $composableBuilder(
    column: $table.marketValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get benchmark => $composableBuilder(
    column: $table.benchmark,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get drawdown => $composableBuilder(
    column: $table.drawdown,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BtEquityTableOrderingComposer
    extends Composer<_$AppDatabase, $BtEquityTable> {
  $$BtEquityTableOrderingComposer({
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

  ColumnOrderings<int> get runId => $composableBuilder(
    column: $table.runId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get equity => $composableBuilder(
    column: $table.equity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cash => $composableBuilder(
    column: $table.cash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get marketValue => $composableBuilder(
    column: $table.marketValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get benchmark => $composableBuilder(
    column: $table.benchmark,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get drawdown => $composableBuilder(
    column: $table.drawdown,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BtEquityTableAnnotationComposer
    extends Composer<_$AppDatabase, $BtEquityTable> {
  $$BtEquityTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get runId =>
      $composableBuilder(column: $table.runId, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get equity =>
      $composableBuilder(column: $table.equity, builder: (column) => column);

  GeneratedColumn<double> get cash =>
      $composableBuilder(column: $table.cash, builder: (column) => column);

  GeneratedColumn<double> get marketValue => $composableBuilder(
    column: $table.marketValue,
    builder: (column) => column,
  );

  GeneratedColumn<double> get benchmark =>
      $composableBuilder(column: $table.benchmark, builder: (column) => column);

  GeneratedColumn<double> get drawdown =>
      $composableBuilder(column: $table.drawdown, builder: (column) => column);
}

class $$BtEquityTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BtEquityTable,
          BtEquityData,
          $$BtEquityTableFilterComposer,
          $$BtEquityTableOrderingComposer,
          $$BtEquityTableAnnotationComposer,
          $$BtEquityTableCreateCompanionBuilder,
          $$BtEquityTableUpdateCompanionBuilder,
          (
            BtEquityData,
            BaseReferences<_$AppDatabase, $BtEquityTable, BtEquityData>,
          ),
          BtEquityData,
          PrefetchHooks Function()
        > {
  $$BtEquityTableTableManager(_$AppDatabase db, $BtEquityTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BtEquityTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BtEquityTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BtEquityTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> runId = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<double> equity = const Value.absent(),
                Value<double> cash = const Value.absent(),
                Value<double> marketValue = const Value.absent(),
                Value<double> benchmark = const Value.absent(),
                Value<double> drawdown = const Value.absent(),
              }) => BtEquityCompanion(
                id: id,
                runId: runId,
                date: date,
                equity: equity,
                cash: cash,
                marketValue: marketValue,
                benchmark: benchmark,
                drawdown: drawdown,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int runId,
                required String date,
                required double equity,
                required double cash,
                required double marketValue,
                required double benchmark,
                required double drawdown,
              }) => BtEquityCompanion.insert(
                id: id,
                runId: runId,
                date: date,
                equity: equity,
                cash: cash,
                marketValue: marketValue,
                benchmark: benchmark,
                drawdown: drawdown,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BtEquityTable, BtEquityData>(table),
                  BaseReferences<_$AppDatabase, $BtEquityTable, BtEquityData>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BtEquityTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BtEquityTable,
      BtEquityData,
      $$BtEquityTableFilterComposer,
      $$BtEquityTableOrderingComposer,
      $$BtEquityTableAnnotationComposer,
      $$BtEquityTableCreateCompanionBuilder,
      $$BtEquityTableUpdateCompanionBuilder,
      (
        BtEquityData,
        BaseReferences<_$AppDatabase, $BtEquityTable, BtEquityData>,
      ),
      BtEquityData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$DimInstrumentsTableTableManager get dimInstruments =>
      $$DimInstrumentsTableTableManager(_db, _db.dimInstruments);
  $$DimAccountsTableTableManager get dimAccounts =>
      $$DimAccountsTableTableManager(_db, _db.dimAccounts);
  $$DimGroupCoefsTableTableManager get dimGroupCoefs =>
      $$DimGroupCoefsTableTableManager(_db, _db.dimGroupCoefs);
  $$DimCalendarTableTableManager get dimCalendar =>
      $$DimCalendarTableTableManager(_db, _db.dimCalendar);
  $$DimIndicesTableTableManager get dimIndices =>
      $$DimIndicesTableTableManager(_db, _db.dimIndices);
  $$FactQuoteRawTableTableManager get factQuoteRaw =>
      $$FactQuoteRawTableTableManager(_db, _db.factQuoteRaw);
  $$FactAdjFactorsTableTableManager get factAdjFactors =>
      $$FactAdjFactorsTableTableManager(_db, _db.factAdjFactors);
  $$FactCorporateActionsTableTableManager get factCorporateActions =>
      $$FactCorporateActionsTableTableManager(_db, _db.factCorporateActions);
  $$FactTradesTableTableManager get factTrades =>
      $$FactTradesTableTableManager(_db, _db.factTrades);
  $$FactValuationsTableTableManager get factValuations =>
      $$FactValuationsTableTableManager(_db, _db.factValuations);
  $$FactEventsTableTableManager get factEvents =>
      $$FactEventsTableTableManager(_db, _db.factEvents);
  $$FactQuoteAdjTableTableManager get factQuoteAdj =>
      $$FactQuoteAdjTableTableManager(_db, _db.factQuoteAdj);
  $$FactPositionDailyTableTableManager get factPositionDaily =>
      $$FactPositionDailyTableTableManager(_db, _db.factPositionDaily);
  $$FactAccountDailyTableTableManager get factAccountDaily =>
      $$FactAccountDailyTableTableManager(_db, _db.factAccountDaily);
  $$FactIndicatorDailyTableTableManager get factIndicatorDaily =>
      $$FactIndicatorDailyTableTableManager(_db, _db.factIndicatorDaily);
  $$FactThresholdDailyTableTableManager get factThresholdDaily =>
      $$FactThresholdDailyTableTableManager(_db, _db.factThresholdDaily);
  $$FactDecisionDailyTableTableManager get factDecisionDaily =>
      $$FactDecisionDailyTableTableManager(_db, _db.factDecisionDaily);
  $$ParamSetsTableTableManager get paramSets =>
      $$ParamSetsTableTableManager(_db, _db.paramSets);
  $$SuggestionVersionsTableTableManager get suggestionVersions =>
      $$SuggestionVersionsTableTableManager(_db, _db.suggestionVersions);
  $$SuggestionItemsTableTableManager get suggestionItems =>
      $$SuggestionItemsTableTableManager(_db, _db.suggestionItems);
  $$CalcStatesTableTableManager get calcStates =>
      $$CalcStatesTableTableManager(_db, _db.calcStates);
  $$RecalcQueueTableTableManager get recalcQueue =>
      $$RecalcQueueTableTableManager(_db, _db.recalcQueue);
  $$SyncLogsTableTableManager get syncLogs =>
      $$SyncLogsTableTableManager(_db, _db.syncLogs);
  $$ImportBatchesTableTableManager get importBatches =>
      $$ImportBatchesTableTableManager(_db, _db.importBatches);
  $$AppMetaTableTableManager get appMeta =>
      $$AppMetaTableTableManager(_db, _db.appMeta);
  $$TrackedInstrumentsTableTableManager get trackedInstruments =>
      $$TrackedInstrumentsTableTableManager(_db, _db.trackedInstruments);
  $$BtRunsTableTableManager get btRuns =>
      $$BtRunsTableTableManager(_db, _db.btRuns);
  $$BtTradesTableTableManager get btTrades =>
      $$BtTradesTableTableManager(_db, _db.btTrades);
  $$BtEquityTableTableManager get btEquity =>
      $$BtEquityTableTableManager(_db, _db.btEquity);
}
