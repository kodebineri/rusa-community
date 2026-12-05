// Streaming collection export: the document stream, the JSON/CSV framing, the
// file sink and the bounded clipboard sink.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:rusa/models/mongo_models.dart';
import 'package:rusa/services/collection_exporter.dart';
import 'package:rusa/services/local_mongo_engine.dart';

/// A tiny engine whose collection holds exactly [docs].
LocalMongoEngine _engineWith(List<Map<String, dynamic>> docs) {
  final engine = LocalMongoEngine();
  engine.databases.add(MongoDatabase(
    name: 'exportdb',
    collections: {
      'things': MongoCollection(
        name: 'things',
        documents: docs.map(MongoDocument.fromMap).toList(),
        indexes: const [],
      ),
    },
  ));
  return engine;
}

CollectionExporter _exporter(
  LocalMongoEngine engine, {
  ExportScope scope = ExportScope.whole,
  ExportFormat format = ExportFormat.json,
  QueryFilterOptions? query,
}) =>
    CollectionExporter(
      engine: engine,
      dbName: 'exportdb',
      collName: 'things',
      scope: scope,
      format: format,
      query: query,
    );

void main() {
  group('CollectionExporter JSON', () {
    test('output is byte-identical to JsonEncoder.withIndent over the list', () async {
      final docs = [
        {'_id': 'a', 'title': 'One', 'tags': ['x', 'y'], 'meta': {'k': 1}},
        {'_id': 'b', 'title': 'Two', 'n': null},
      ];
      final engine = _engineWith(docs);

      final streamed = StringBuffer();
      await _exporter(engine).chunks().forEach(streamed.write);

      final expected = const JsonEncoder.withIndent('  ')
          .convert(docs.map((d) => Map<String, dynamic>.from(d)).toList());
      expect(streamed.toString(), expected);
    });

    test('empty collection yields an empty array', () async {
      final engine = _engineWith(const []);
      final out = StringBuffer();
      await _exporter(engine).chunks().forEach(out.write);
      expect(out.toString(), '[]');
    });

    test('streams one chunk per document', () async {
      final engine = _engineWith([
        {'_id': 'a'},
        {'_id': 'b'},
        {'_id': 'c'},
      ]);
      final chunks = await _exporter(engine).chunks().toList();
      // '[' + one per document + ']'
      expect(chunks.length, 5);
      expect(chunks.first, '[');
      expect(chunks.last, '\n]');
    });
  });

  group('CollectionExporter CSV', () {
    test('writes the union of keys as the header, in first-seen order', () async {
      final engine = _engineWith([
        {'_id': 'a', 'title': 'One'},
        {'_id': 'b', 'title': 'Two', 'extra': 'x'},
      ]);
      final out = StringBuffer();
      await _exporter(engine, format: ExportFormat.csv)
          .chunks()
          .forEach(out.write);

      final lines = out.toString().split('\n');
      expect(lines.first, '_id,title,extra');
      expect(lines[1], '"a","One",');
      expect(lines[2], '"b","Two","x"');
    });

    test('quotes and escapes embedded double quotes', () async {
      final engine = _engineWith([
        {'_id': 'a', 'quote': 'he said "hi"'},
      ]);
      final out = StringBuffer();
      await _exporter(engine, format: ExportFormat.csv)
          .chunks()
          .forEach(out.write);
      expect(out.toString(), '_id,quote\n"a","he said ""hi"""');
    });

    test('an empty collection yields no output at all', () async {
      final engine = _engineWith(const []);
      final out = StringBuffer();
      await _exporter(engine, format: ExportFormat.csv)
          .chunks()
          .forEach(out.write);
      expect(out.toString(), '');
    });
  });

  group('scope', () {
    final docs = [
      {'_id': 'a', 'kind': 'fruit'},
      {'_id': 'b', 'kind': 'veg'},
      {'_id': 'c', 'kind': 'fruit'},
    ];

    test('whole collection ignores the tab filter', () async {
      final engine = _engineWith(docs);
      final query = QueryFilterOptions(filter: '{"kind": "veg"}');
      final out = StringBuffer();
      await _exporter(engine, scope: ExportScope.whole, query: query)
          .chunks()
          .forEach(out.write);
      expect(out.toString(), contains('"kind": "fruit"'));
      expect(out.toString(), contains('"kind": "veg"'));
    });

    test('current query applies the filter and projection', () async {
      final engine = _engineWith(docs);
      final query = QueryFilterOptions(
        filter: '{"kind": "veg"}',
        project: '{"kind": 1}',
      );
      final out = StringBuffer();
      await _exporter(engine, scope: ExportScope.active, query: query)
          .chunks()
          .forEach(out.write);

      final decoded = jsonDecode(out.toString()) as List;
      expect(decoded.length, 1);
      expect(decoded.single, {'_id': 'b', 'kind': 'veg'});
    });

    test('whole collection ignores a sort from the query bar', () async {
      final engine = _engineWith(docs);
      final query = QueryFilterOptions(sort: '{"_id": -1}');
      final out = StringBuffer();
      await _exporter(engine, scope: ExportScope.whole, query: query)
          .chunks()
          .forEach(out.write);
      final ids = (jsonDecode(out.toString()) as List)
          .map((d) => (d as Map)['_id'])
          .toList();
      expect(ids, ['a', 'b', 'c'], reason: 'natural order, not reversed');
    });
  });

  group('runExport', () {
    test('writes to a FileSink and reports a summary', () async {
      final engine = _engineWith([
        {'_id': 'a'},
        {'_id': 'b'},
      ]);
      final dir = await Directory.systemTemp.createTemp('rusa-export-test');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/out.json');

      final progress = <ExportProgress>[];
      final summary = await runExport(
        _exporter(engine),
        FileSink(file),
        totalDocuments: 2,
        onProgress: progress.add,
      );

      expect(summary.documents, 2);
      expect(summary.bytes, greaterThan(0));
      expect(await file.readAsString(), contains('"_id": "a"'));

      // First and last reports bookend the run and land on the total.
      expect(progress.first.documents, 0);
      expect(progress.last.documents, 2);
      expect(progress.last.fraction, 1.0);
    });

    test('cancelling aborts the sink and deletes the partial file', () async {
      final engine = _engineWith(List.generate(
        500,
        (i) => {'_id': '$i'},
      ));
      final dir = await Directory.systemTemp.createTemp('rusa-export-cancel');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/out.json');
      final exporter = _exporter(engine);

      final sink = FileSink(file);
      final future = runExport(
        exporter,
        sink,
        progressInterval: Duration.zero,
        onProgress: (progress) {
          if (progress.documents >= 10) exporter.cancel();
        },
      );

      await expectLater(future, throwsA(isA<ExportCancelled>()));
      expect(await file.exists(), isFalse);
    });

    test('MemoryExportSink refuses an export beyond its cap', () async {
      final engine = _engineWith([
        {'_id': 'a', 'blob': 'x' * 4096},
      ]);
      final sink = MemoryExportSink(maxBytes: 128);
      await expectLater(
        runExport(_exporter(engine), sink),
        throwsA(isA<ExportTooLarge>()),
      );
      expect(sink.length, 0, reason: 'abort clears the buffer');
    });

    test('MemoryExportSink returns the exact serialised text', () async {
      final engine = _engineWith([{'_id': 'a'}]);
      final sink = MemoryExportSink();
      await runExport(_exporter(engine), sink);
      expect(jsonDecode(sink.asText()), [
        {'_id': 'a'}
      ]);
    });
  });

  group('engine streaming APIs', () {
    test('streamDocuments yields documents lazily, filtered', () async {
      final engine = _engineWith([
        {'_id': 'a', 'n': 1},
        {'_id': 'b', 'n': 2},
        {'_id': 'c', 'n': 3},
      ]);
      final ids = await engine
          .streamDocuments('exportdb', 'things', filter: r'{"n": {"$gt": 1}}')
          .map((d) => d.id)
          .toList();
      expect(ids, ['b', 'c']);
    });

    test('streamDocuments yields nothing for an unparseable filter', () async {
      final engine = _engineWith([
        {'_id': 'a'},
      ]);
      final docs = await engine
          .streamDocuments('exportdb', 'things', filter: '{"n": ')
          .toList();
      expect(docs, isEmpty);
    });

    test('countMatching agrees with the stream, and is null when invalid', () {
      final engine = _engineWith([
        {'_id': 'a', 'n': 1},
        {'_id': 'b', 'n': 2},
      ]);
      expect(engine.countMatching('exportdb', 'things'), 2);
      expect(
        engine.countMatching('exportdb', 'things', filter: '{"n": 2}'),
        1,
      );
      expect(
        engine.countMatching('exportdb', 'things', filter: '{bad'),
        isNull,
      );
    });

    test('collectFieldNames keeps first-seen order across documents',
        () async {
      final engine = _engineWith([
        {'a': 1, 'b': 2},
        {'b': 2, 'c': 3},
      ]);
      final keys = await engine.collectFieldNames('exportdb', 'things');
      expect(keys, ['a', 'b', 'c']);
    });
  });

  group('indentJson', () {
    test('prefixes every line, including blank trailing lines', () {
      expect(CollectionExporter.indentJson('{\n  "a": 1\n}', '  '),
          '  {\n    "a": 1\n  }');
    });
    test('handles a single-line value', () {
      expect(CollectionExporter.indentJson('1', '    '), '    1');
    });
  });
}
