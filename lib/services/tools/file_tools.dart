/// CubicLM Agentic Tool System — built-in file operation tools.
///
/// Provides read_file, write_file, edit_file, list_files, and search_code.
/// All paths are relative to the workspace and validated for safety.
library;

import 'dart:convert';
import 'dart:io';

import 'tool_interface.dart';

part 'file_tools/file_tools_batch.dart';
part 'file_tools/file_tools_edit.dart';
part 'file_tools/file_tools_read.dart';
part 'file_tools/file_tools_rename.dart';

