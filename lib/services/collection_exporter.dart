import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import '../models/mongo_models.dart';
import 'local_mongo_engine.dart';

/// Which documents an export writes.
enum ExportScope {
  /// The documents matched by the tab's current filter / projection / sort.
  active,

  /// Every document in the collection, ignoring the tab's query.
  whole,
}

/// The serialisation the exporter produces.
enum ExportFormat { json, csv }

/// Progress of a running export, reported to the dialog.
class ExportProgress {
  /// Documents fully written so far.
  final int documents;

  /// Bytes fully written so far.
  final int bytes;

  /// Total documents the export is expected to write, when known.
  final int? total;

  const ExportProgress(this.documents, this.bytes, {this.total});

  /// `0..1`, or `null` while the total is unknown or already exceeded.
  double? get fraction {
    final total = this.total;
    if (total == null || total <= 0 || documents > total) return null;
    return (documents / total).clamp(0.0, 1.0);
  }
}

/// Thrown when the user cancels a running export.
class ExportCancelled implements Exception {
  const ExportCancelled();

  @override
  String toString() => 'Export cancelled.';
}

/// Result of a completed export.
class ExportSummary {
  final int documents;
  final int bytes;
  final Duration elapsed;

  const ExportSummary({
    required this.documents,
    required this.bytes,
    required this.elapsed,
  });

  String get humanSize => humanBytes(bytes);
}

/// `123 B` / `1.2 KB` / `3.4 MB`. Shared by the dialog's progress row.
String humanBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Streams a collection (or the current query's results) out one document at
/// a time.
///
/// The whole point is that an export never has to fit in memory. The previous
/// implementation built one giant `String`, copied it into a `Uint8List`, and
/// handed that to the platform save dialog, so a large collection needed
/// several times its serialised size in RAM at once. Here the documents come
/// from an async generator and each document is emitted, written and dropped
/// before the next one is fetched; the sink applies backpressure.
class CollectionExporter {
  final LocalMongoEngine engine;
  final String dbName;
  final String collName;
  final ExportScope scope;
  final ExportFormat format;
  final QueryFilterOptions? query;

  CollectionExporter({
    required this.engine,
    required this.dbName,
    required this.collName,
    required this.scope,
    required this.format,
    this.query,
  });

  /// Documents written so far. Updated by [chunks] as it yields.
  int documentsWritten = 0;

  /// Bytes written so far. Updated by [bytes] as it yields.
  int bytesWritten = 0;

  bool _cancelRequested = false;

  /// Asks a running [chunks] / [bytes] stream to stop at the next document.
  void cancel() => _cancelRequested = true;

  bool get isCancelled => _cancelRequested;

  String get _filter =>
      scope == ExportScope.active ? (query?.filter ?? '') : '';

  String get _project =>
      scope == ExportScope.active ? (query?.project ?? '') : '';

  /// The whole collection is exported in natural order: keeping a user sort
  /// would make the server sort every document for no benefit.
  String get _sort => scope == ExportScope.active ? (query?.sort ?? '') : '';

  /// The documents to export, pulled lazily.
  Stream<MongoDocument> documents() => engine.streamDocuments(
        dbName,
        collName,
        filter: _filter,
        project: _project,
        sort: _sort,
      );

  /// Column names for a CSV export, in first-seen order.
  ///
  /// CSV needs the union of every document's keys before it can write the
  /// header, so this is a separate streaming pass that keeps only the key set.
  Future<List<String>> fieldNames() =>
      engine.collectFieldNames(dbName, collName, filter: _filter);

  /// The serialised export as text chunks, one per document.
  ///
  /// The JSON output is byte-for-byte what
  /// `JsonEncoder.withIndent('  ').convert(list)` used to produce, just built
  /// incrementally.
  Stream<String> chunks() async* {
    if (format == ExportFormat.csv) {
      yield* _csvChunks();
      return;
    }

    yield '[';
    var first = true;
    await for (final doc in documents()) {
      _throwIfCancelled();
      final encoded = indentJson(_formatJson(doc.data), '  ');
      yield first ? '\n$encoded' : ',\n$encoded';
      first = false;
      documentsWritten++;
    }
    yield first ? ']' : '\n]';
  }

  Stream<String> _csvChunks() async* {
    final keys = await fieldNames();
    // No documents: the previous implementation wrote an empty string, not a
    // bare header line.
    if (keys.isEmpty) return;

    yield keys.join(',');
    await for (final doc in documents()) {
      _throwIfCancelled();
      yield '\n${_csvRow(doc, keys)}';
      documentsWritten++;
    }
  }

  /// The export as UTF-8 byte chunks, which is what the sinks consume.
  Stream<List<int>> bytes() async* {
    await for (final chunk in chunks()) {
      final encoded = utf8.encode(chunk);
      bytesWritten += encoded.length;
      yield encoded;
    }
  }

  void _throwIfCancelled() {
    if (_cancelRequested) throw const ExportCancelled();
  }

  static const JsonEncoder _pretty = JsonEncoder.withIndent('  ');

  /// Pretty JSON for one document, with no outer indentation.
  static String _formatJson(Map<String, dynamic> data) => _pretty.convert(data);

  static String _csvRow(MongoDocument doc, List<String> keys) {
    return keys.map((key) {
      final value = doc.data[key];
      if (value == null) return '';
      final text = value is Map || value is List ? jsonEncode(value) : '$value';
      return '"${text.replaceAll('"', '""')}"';
    }).join(',');
  }

  /// Prefixes every line of [text] with [pad], matching how
  /// `JsonEncoder.withIndent` nests a document inside an array.
  static String indentJson(String text, String pad) {
    if (text.isEmpty) return pad;
    final out = StringBuffer();
    var start = 0;
    while (true) {
      final newline = text.indexOf('\n', start);
      out.write(pad);
      if (newline < 0) {
        out.write(text.substring(start));
        break;
      }
      out.write(text.substring(start, newline));
      out.write('\n');
      start = newline + 1;
    }
    return out.toString();
  }
}

/// Where an export is written.
abstract class ExportSink {
  Future<void> write(List<int> bytes);
  Future<void> close();

  /// Discards whatever was written (used when an export is cancelled).
  Future<void> abort() async {}
}

/// Writes export chunks into a file, one write per chunk.
///
/// Backed by an [IOSink] so the bytes leave Dart's heap as they are produced.
/// An explicit `flush()` every [flushEveryChunks] writes keeps the stream's
/// internal queue bounded instead of letting a fast exporter queue a huge
/// export in memory.
class FileSink implements ExportSink {
  final File file;
  final int flushEveryChunks;

  IOSink? _out;
  int _sinceFlush = 0;

  FileSink(this.file, {this.flushEveryChunks = 64});

  @override
  Future<void> write(List<int> bytes) async {
    final out = _out ??= file.openWrite();
    out.add(bytes);
    _sinceFlush++;
    if (_sinceFlush >= flushEveryChunks) {
      _sinceFlush = 0;
      await out.flush();
    }
  }

  @override
  Future<void> close() async {
    final out = _out ??= file.openWrite();
    await out.flush();
    await out.close();
  }

  @override
  Future<void> abort() async {
    try {
      await _out?.close();
    } catch (_) {
      // The partial file is deleted below regardless.
    }
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Best effort: a locked temp file is cleaned up by the OS later.
    }
  }
}

/// Bounded in-memory sink used by "Copy to clipboard".
///
/// Clipboard content is inherently in memory, so this refuses to grow past
/// [maxBytes] instead of letting a large collection exhaust RAM.
class MemoryExportSink implements ExportSink {
  final int maxBytes;
  final BytesBuilder _buffer = BytesBuilder(copy: false);

  MemoryExportSink({this.maxBytes = 8 * 1024 * 1024});

  int get length => _buffer.length;

  @override
  Future<void> write(List<int> bytes) async {
    if (_buffer.length + bytes.length > maxBytes) {
      throw ExportTooLarge(maxBytes);
    }
    _buffer.add(bytes);
  }

  @override
  Future<void> close() async {}

  @override
  Future<void> abort() async => _buffer.clear();

  String asText() => utf8.decode(_buffer.takeBytes());
}

/// Raised when a clipboard export exceeds [MemoryExportSink.maxBytes].
class ExportTooLarge implements Exception {
  final int limit;
  const ExportTooLarge(this.limit);

  String get humanLimit => humanBytes(limit);

  @override
  String toString() => 'The export is larger than $humanLimit.';
}

/// Pumps [exporter] into [sink] with bounded buffering and UI-friendly pacing.
///
/// * Progress is reported at most every [progressInterval], so a fast export
///   does not spend its time rebuilding the dialog.
/// * The loop yields to the event loop every [yieldEvery] documents, keeping
///   the UI responsive while the export is encoded.
/// * [exporter.cancel] stops at the next document boundary; [sink.abort] then
///   discards the partial output.
Future<ExportSummary> runExport(
  CollectionExporter exporter,
  ExportSink sink, {
  void Function(ExportProgress progress)? onProgress,
  int? totalDocuments,
  Duration progressInterval = const Duration(milliseconds: 120),
  int yieldEvery = 64,
}) async {
  final watch = Stopwatch()..start();
  var sinceReport = Duration.zero;
  var sinceYield = 0;

  void report() {
    onProgress?.call(ExportProgress(
      exporter.documentsWritten,
      exporter.bytesWritten,
      total: totalDocuments,
    ));
  }

  report();
  try {
    await for (final bytes in exporter.bytes()) {
      if (exporter.isCancelled) throw const ExportCancelled();
      await sink.write(bytes);

      sinceYield++;
      if (sinceYield >= yieldEvery) {
        sinceYield = 0;
        await Future<void>.delayed(Duration.zero);
      }
      if (watch.elapsed - sinceReport >= progressInterval) {
        sinceReport = watch.elapsed;
        report();
      }
    }
    await sink.close();
    report();
  } catch (_) {
    await sink.abort();
    rethrow;
  }

  return ExportSummary(
    documents: exporter.documentsWritten,
    bytes: exporter.bytesWritten,
    elapsed: watch.elapsed,
  );
}
