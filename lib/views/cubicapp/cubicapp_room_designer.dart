/// CubicApp Room Designer — Visual Room Database Entity & DAO generator.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class RoomField {
  String name;
  String type;
  bool isPrimaryKey;

  RoomField({
    required this.name,
    required this.type,
    this.isPrimaryKey = false,
  });
}

class CubicAppRoomDesignerSheet extends StatefulWidget {
  final ValueChanged<Map<String, String>> onRoomFilesGenerated;

  const CubicAppRoomDesignerSheet({
    super.key,
    required this.onRoomFilesGenerated,
  });

  @override
  State<CubicAppRoomDesignerSheet> createState() =>
      _CubicAppRoomDesignerSheetState();
}

class _CubicAppRoomDesignerSheetState
    extends State<CubicAppRoomDesignerSheet> {
  final _entityCtrl = TextEditingController(text: 'NoteEntity');
  final _tableNameCtrl = TextEditingController(text: 'notes_table');
  final _fields = <RoomField>[
    RoomField(name: 'id', type: 'Int', isPrimaryKey: true),
    RoomField(name: 'title', type: 'String'),
    RoomField(name: 'content', type: 'String'),
    RoomField(name: 'timestamp', type: 'Long'),
  ];

  final _typeOptions = ['String', 'Int', 'Boolean', 'Long', 'Double'];

  @override
  void dispose() {
    _entityCtrl.dispose();
    _tableNameCtrl.dispose();
    super.dispose();
  }

  void _addField() {
    setState(() {
      _fields.add(RoomField(name: 'field_${_fields.length}', type: 'String'));
    });
  }

  void _removeField(int index) {
    if (_fields.length <= 1) return;
    setState(() => _fields.removeAt(index));
  }

  String _generateEntityKt(String entityName, String tableName) {
    final fieldsBuf = StringBuffer();
    for (final f in _fields) {
      if (f.isPrimaryKey) {
        fieldsBuf.writeln(
            '    @PrimaryKey(autoGenerate = true)\n    val ${f.name}: ${f.type} = 0,');
      } else {
        fieldsBuf.writeln('    val ${f.name}: ${f.type},');
      }
    }
    return '''package com.cubicapp.generated.data

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "$tableName")
data class $entityName(
$fieldsBuf)
''';
  }

  String _generateDaoKt(String entityName) {
    final name = entityName.replaceAll('Entity', '');
    return '''package com.cubicapp.generated.data

import androidx.room.*
import kotlinx.coroutines.flow.Flow

@Dao
interface ${name}Dao {
    @Query("SELECT * FROM notes_table ORDER BY id DESC")
    fun getAll(): Flow<List<$entityName>>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insert(item: $entityName)

    @Delete
    suspend fun delete(item: $entityName)
}
''';
  }

  String _generateDatabaseKt(String entityName) {
    return '''package com.cubicapp.generated.data

import androidx.room.Database
import androidx.room.RoomDatabase

@Database(entities = [$entityName::class], version = 1, exportSchema = false)
abstract class AppDatabase : RoomDatabase() {
    abstract fun dao(): ${entityName.replaceAll('Entity', '')}Dao
}
''';
  }

  void _generateAndApply() {
    final entityName = _entityCtrl.text.trim();
    final tableName = _tableNameCtrl.text.trim();
    if (entityName.isEmpty || tableName.isEmpty) return;

    final files = <String, String>{};
    files['app/src/main/java/com/cubicapp/generated/data/$entityName.kt'] =
        _generateEntityKt(entityName, tableName);
    files['app/src/main/java/com/cubicapp/generated/data/${entityName.replaceAll('Entity', '')}Dao.kt'] =
        _generateDaoKt(entityName);
    files['app/src/main/java/com/cubicapp/generated/data/AppDatabase.kt'] =
        _generateDatabaseKt(entityName);

    widget.onRoomFilesGenerated(files);
    Navigator.pop(context);
    AppSnackbar.showTop('Room DB Generated',
        'Added $entityName.kt, DAO, and AppDatabase.kt to project!');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.database, color: Dt.accent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Visual Room Database Designer',
                style: GoogleFonts.syne(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _entityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Entity Class Name',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _tableNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Table Name',
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Entity Columns',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              TextButton.icon(
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Add Column'),
                onPressed: _addField,
              ),
            ],
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _fields.length,
              itemBuilder: (ctx, idx) {
                final field = _fields[idx];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: field.name,
                          onChanged: (val) => field.name = val,
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: 'Column Name',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      DropdownButton<String>(
                        value: field.type,
                        onChanged: (val) {
                          if (val != null) setState(() => field.type = val);
                        },
                        items: _typeOptions
                            .map((t) =>
                                DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                      ),
                      const SizedBox(width: 8),
                      Checkbox(
                        value: field.isPrimaryKey,
                        onChanged: (val) {
                          setState(() => field.isPrimaryKey = val ?? false);
                        },
                      ),
                      const Text('PK', style: TextStyle(fontSize: 12)),
                      IconButton(
                        icon: const Icon(LucideIcons.trash2,
                            size: 16, color: Colors.red),
                        onPressed: () => _removeField(idx),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(LucideIcons.code),
              label: const Text('Generate Room Entities & DAO'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: _generateAndApply,
            ),
          ),
        ],
      ),
    );
  }
}
