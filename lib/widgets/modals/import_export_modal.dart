import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../icons/compass_svg_icons.dart';
import '../../models/mongo_models.dart';
import '../../services/collection_exporter.dart';
import '../../services/mongo_engine.dart';
import '../../theme/compass_colors.dart';
import '../../theme/compass_theme.dart';
import '../../theme/compass_typography.dart';
import 'compass_modal.dart';

enum ImportExportMode { export, import }

/// Converted from src/components/ImportExportModal.tsx
///
/// The React version triggers a browser file download. Here export can either
/// write the serialized collection to the system clipboard (and preview it) or
/// save it to disk. `file_selector` provides the desktop "Save As" dialog; on
/// Android/iOS `file_selector.getSaveLocation()` is unimplemented, so
/// `file_picker` hands the bytes to the OS document picker instead. Import
/// accepts either pasted JSON or a `.json` file chosen via `file_selector`.
class ImportExportModal extends StatefulWidget {
  final bool isOpen;
  final VoidCallback onClose;
  final ImportExportMode mode;
  final String dbName;
  final String collName;

  /// The page currently rendered in the tab. Used for the export preview
  /// count and as the fallback when no engine query is available.
  final List<MongoDocument> documents;

  /// The tab's filter / projection / sort, so "current query" exports exactly
  /// what the documents view is filtering on.
  final QueryFilterOptions? queryOptions;

  /// The server's total document count, when it is known. Lets the dialog say
  /// how many documents "entire collection" would write before starting.
  final int? totalDocumentCount;

  final VoidCallback onImportComplete;

  const ImportExportModal({
    super.key,
    required this.isOpen,
    required this.onClose,
    required this.mode,
    required this.dbName,
    required this.collName,
    required this.documents,
    required this.onImportComplete,
    this.queryOptions,
    this.totalDocumentCount,
  });

  @override
  State<ImportExportModal> createState() => _ImportExportModalState();
}

class _ImportExportModalState extends State<ImportExportModal> {
  String _format = 'json';
  late final TextEditingController _importController = TextEditingController();
  String? _statusText;
  bool _statusIsError = false;
  String _exportPreview = '';
  String? _fileName;
  int? _fileDocumentCount;
  bool _isPickingFile = false;

  /// Which documents the export writes: the tab's current query, or all of
  /// them.
  ExportScope _scope = ExportScope.active;

  /// The export currently running, if any. Non-null disables the footer.
  CollectionExporter? _running;

  ExportProgress? _progress;

  /// Set when the user asks to cancel a running export.
  bool _cancelRequested = false;

  /// True once an export has been saved successfully in this dialog session,
  /// so the primary action can say "Download Again" instead of "Download".
  bool _hasDownloaded = false;

  CompassTheme get _theme => CompassTheme.of(context);

  bool get _isExportRunning => _running != null;

  ExportFormat get _exportFormat =>
      _format == 'csv' ? ExportFormat.csv : ExportFormat.json;

  /// The query the export applies — only when exporting the active tab.
  QueryFilterOptions? get _activeQuery => widget.queryOptions;

  /// The number of documents the current scope will write, when it can be
  /// known without scanning the collection.
  int? get _scopeDocumentCount {
    if (_scope == ExportScope.whole) return widget.totalDocumentCount;
    if (widget.queryOptions == null) return widget.documents.length;
    return mongoEngine.countMatching(
      widget.dbName,
      widget.collName,
      filter: widget.queryOptions!.filter,
    );
  }

  /// Cached result of [_scopeDocumentCount]: the active-scope count walks the
  /// in-memory collection, and the dialog rebuilds on every progress tick, so
  /// it is computed once per (scope, filter) instead of per frame.
  int? _cachedCount;

  void _refreshScopeCount() {
    _cachedCount = _scopeDocumentCount;
  }

  @override
  void didUpdateWidget(covariant ImportExportModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen && !oldWidget.isOpen) {
      _format = 'json';
      _importController.text = '';
      _statusText = null;
      _statusIsError = false;
      _exportPreview = '';
      _fileName = null;
      _fileDocumentCount = null;
      _isPickingFile = false;
      _scope = ExportScope.active;
      _progress = null;
      _cancelRequested = false;
      _hasDownloaded = false;
      _running?.cancel();
      _running = null;
      _refreshScopeCount();
      return;
    }
    // The parent's total / query can change while the dialog stays open (a
    // collection finishing its load, a retried fetch).
    if (widget.isOpen &&
        (widget.totalDocumentCount != oldWidget.totalDocumentCount ||
            widget.queryOptions != oldWidget.queryOptions ||
            widget.documents.length != oldWidget.documents.length)) {
      _refreshScopeCount();
    }
  }

  @override
  void initState() {
    super.initState();
    _refreshScopeCount();
  }

  @override
  void dispose() {
    // An export that outlives the dialog would keep writing to a sink nobody
    // can cancel; ask it to stop instead.
    _running?.cancel();
    _importController.dispose();
    super.dispose();
  }

  CollectionExporter _buildExporter() => CollectionExporter(
        engine: mongoEngine,
        dbName: widget.dbName,
        collName: widget.collName,
        scope: _scope,
        format: _exportFormat,
        query: _activeQuery,
      );

  /// Drives an export into [sink], wiring progress and cancellation.
  Future<ExportSummary?> _pump(
    CollectionExporter exporter,
    ExportSink sink, {
    int? total,
  }) async {
    setState(() {
      _running = exporter;
      _cancelRequested = false;
      _progress = ExportProgress(0, 0, total: total);
      _statusText = null;
    });
    try {
      final summary = await runExport(
        exporter,
        sink,
        totalDocuments: total,
        onProgress: (progress) {
          if (!mounted) return;
          setState(() => _progress = progress);
        },
      );
      if (!mounted) return summary;
      setState(() {
        _running = null;
        _progress = null;
      });
      return summary;
    } catch (err) {
      if (!mounted) return null;
      final cancelled = err is ExportCancelled;
      setState(() {
        _running = null;
        _progress = null;
        if (cancelled) {
          _statusText = 'Export cancelled.';
          _statusIsError = false;
        } else {
          _statusText = err is ExportTooLarge
              ? '${err.toString()} Use Download instead of Copy to Clipboard.'
              : 'Export failed: $err';
          _statusIsError = true;
        }
      });
      return null;
    }
  }

  /// Copies the current scope to the clipboard.
  ///
  /// The clipboard is inherently in memory, so this is capped by
  /// [MemoryExportSink.maxBytes]; larger exports have to be downloaded, where
  /// the bytes stream to disk instead of piling up in RAM.
  Future<void> _handleExport() async {
    if (_isExportRunning) return;
    final exporter = _buildExporter();
    final sink = MemoryExportSink();
    final summary = await _pump(
      exporter,
      sink,
      total: _cachedCount,
    );
    if (summary == null || !mounted) return;

    final text = sink.asText();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() {
      // Only preview a bounded slice: a 200 MB preview would freeze the UI.
      _exportPreview =
          text.length > _kPreviewLimit ? '${text.substring(0, _kPreviewLimit)}\n…' : text;
      _statusText = 'Copied ${summary.documents} '
          'document${summary.documents == 1 ? '' : 's'} to clipboard '
          '(${summary.humanSize}).';
      _statusIsError = false;
    });
  }

  static const int _kPreviewLimit = 20000;

  /// Saves the current scope to a file.
  ///
  /// Desktop streams straight into the chosen path. Android/iOS stream to a
  /// temp file and hand it to the OS share sheet ("Save to Files", Drive,
  /// email…), because the platform save dialog only accepts the full file as
  /// one `Uint8List` and would put a big export right back in memory.
  Future<void> _handleDownload() async {
    if (_isExportRunning) return;
    final exporter = _buildExporter();
    final isJson = _format == 'json';
    final extension = isJson ? 'json' : 'csv';
    final suggestedName = '${widget.collName}.$extension';
    final total = _cachedCount;

    if (Platform.isAndroid || Platform.isIOS) {
      await _downloadViaShareSheet(
        exporter,
        suggestedName: suggestedName,
        total: total,
      );
      return;
    }

    final FileSink? sink;
    try {
      final location = await getSaveLocation(
        suggestedName: suggestedName,
        acceptedTypeGroups: [
          XTypeGroup(
            label: isJson ? 'JSON files' : 'CSV files',
            extensions: [extension],
          ),
        ],
      );
      if (location == null) return;
      sink = FileSink(File(location.path));
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _statusText = 'Could not save file: $err';
        _statusIsError = true;
      });
      return;
    }

    final summary = await _pump(exporter, sink, total: total);
    if (summary == null || !mounted) return;
    final savedPath = sink.file.path;

    setState(() {
      // The streamed content is not held anywhere, so there is nothing to
      // preview after a download.
      _exportPreview = '';
      _hasDownloaded = true;
      _statusText = 'Saved ${summary.documents} '
          'document${summary.documents == 1 ? '' : 's'} (${summary.humanSize}) '
          'to $savedPath';
      _statusIsError = false;
    });
  }

  /// Streams the export into a temp file, then opens the OS share sheet.
  ///
  /// The temp file is removed when the sheet returns (the user has either
  /// saved/copied it or dismissed the sheet).
  Future<void> _downloadViaShareSheet(
    CollectionExporter exporter, {
    required String suggestedName,
    required int? total,
  }) async {
    Directory? tempDir;
    try {
      tempDir = await getTemporaryDirectory();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _statusText = 'Could not prepare a temporary file: $err';
        _statusIsError = true;
      });
      return;
    }

    // A per-export subdirectory avoids clobbering a file with the same
    // collection name from an earlier export the share target may still hold.
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dir = Directory('${tempDir.path}/rusa-export-$stamp');
    await dir.create(recursive: true);
    final file = File('${dir.path}/$suggestedName');

    final summary = await _pump(exporter, FileSink(file), total: total);
    if (summary == null || !mounted) {
      await _deleteQuietly(dir);
      return;
    }

    setState(() {
      _exportPreview = '';
      _hasDownloaded = true;
      _statusText = 'Prepared ${summary.documents} '
          'document${summary.documents == 1 ? '' : 's'} (${summary.humanSize}). '
          'Choose where to save or share it.';
      _statusIsError = false;
    });

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: _mimeType)],
          fileNameOverrides: [suggestedName],
        ),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _statusText = 'Could not open the share sheet (file is at '
            '${file.path}): $err';
        _statusIsError = true;
      });
      return;
    } finally {
      // The share sheet has returned by now: the file was copied to wherever
      // the user chose (or abandoned). Nothing reads the temp copy any more.
      await _deleteQuietly(dir);
    }
  }

  static Future<void> _deleteQuietly(Directory dir) async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {
      // Best effort: the OS temp directory is cleaned up eventually.
    }
  }

  String get _mimeType => _format == 'csv' ? 'text/csv' : 'application/json';

  /// Cancels the running export. The exporter stops at the next document and
  /// the sink discards the partial file.
  void _handleCancelExport() {
    if (!_isExportRunning) return;
    setState(() => _cancelRequested = true);
    _running?.cancel();
  }

  /// Opens the native file picker, reads the chosen `.json` file, and loads it
  /// into the importer (so the user can review/edit before importing).
  Future<void> _pickJsonFile() async {
    if (_isPickingFile) return;
    setState(() => _isPickingFile = true);
    try {
      // iOS ignores `extensions` and rejects a group without UTIs, so declare
      // public.json as well; Android/desktop keep using the extension filter.
      const typeGroup = XTypeGroup(
        label: 'JSON files',
        extensions: ['json'],
        uniformTypeIdentifiers: ['public.json'],
      );
      final file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (!mounted) return;
      if (file == null) {
        // User cancelled the dialog.
        setState(() => _isPickingFile = false);
        return;
      }

      final content = await file.readAsString();
      if (!mounted) return;

      int? documentCount;
      String? parseError;
      try {
        final parsed = jsonDecode(content);
        documentCount = parsed is List ? parsed.length : 1;
      } catch (err) {
        parseError = err.toString();
      }

      setState(() {
        _isPickingFile = false;
        _fileName = file.name;
        _fileDocumentCount = documentCount;
        _importController.text = content;
        if (parseError != null) {
          _statusText =
              'File loaded, but the JSON could not be parsed: $parseError';
          _statusIsError = true;
        } else {
          _statusText = 'Loaded "${file.name}" ($documentCount document'
              '${documentCount == 1 ? '' : 's'}). Ready to import.';
          _statusIsError = false;
        }
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isPickingFile = false;
        _statusText = 'Could not read file: $err';
        _statusIsError = true;
      });
    }
  }

  void _handleImport() {
    if (_importController.text.trim().isEmpty) {
      setState(() {
        _statusText = 'Please paste JSON documents';
        _statusIsError = true;
      });
      return;
    }

    try {
      final parsed = jsonDecode(_importController.text);
      final docsToInsert = parsed is List ? parsed : [parsed];
      final service = mongoEngine;

      for (final d in docsToInsert) {
        if (d is Map) {
          service.insertDocument(
              widget.dbName, widget.collName, Map<String, dynamic>.from(d));
        }
      }

      setState(() {
        _statusText = 'Successfully imported ${docsToInsert.length} documents!';
        _statusIsError = false;
      });

      Future.delayed(const Duration(seconds: 1), () {
        if (!mounted) return;
        widget.onImportComplete();
        widget.onClose();
      });
    } catch (err) {
      setState(() {
        _statusText = 'Import parsing error: $err';
        _statusIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isExport = widget.mode == ImportExportMode.export;
    return CompassModalShell(
      isOpen: widget.isOpen,
      maxWidth: 512.0,
      onBackdropTap: widget.onClose,
      children: [
        CompassModalHeader(
          title: isExport
              ? 'Export Collection "${widget.collName}"'
              : 'Import into "${widget.collName}"',
          iconSvg: isExport ? CompassSvgIcons.download : CompassSvgIcons.upload,
          onClose: widget.onClose,
        ),
        const SizedBox(height: 14.0),
        if (isExport) ..._buildExportBody() else ..._buildImportBody(),
      ],
    );
  }

  List<Widget> _buildExportBody() {
    return [
      const CompassFieldLabel(label: 'Select Export Format'),
      LayoutBuilder(
        builder: (context, constraints) {
          final jsonCard = _formatCard(
            id: 'json',
            title: 'JSON',
            description: 'Full BSON / nested structures',
            iconSvg: CompassSvgIcons.code,
          );
          final csvCard = _formatCard(
            id: 'csv',
            title: 'CSV',
            description: 'Spreadsheet comma-separated',
            iconSvg: CompassSvgIcons.table,
          );
          // Two side-by-side cards leave ~100 px for the description on a
          // phone; stack them instead so the text can wrap.
          if (constraints.maxWidth < 360.0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                jsonCard,
                const SizedBox(height: 10.0),
                csvCard,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: jsonCard),
              const SizedBox(width: 10.0),
              Expanded(child: csvCard),
            ],
          );
        },
      ),
      const SizedBox(height: 14.0),
      const CompassFieldLabel(label: 'Documents to Export'),
      _scopeOption(
        scope: ExportScope.active,
        title: 'Current query',
        description: 'Only the documents matching the active filter.',
        count: widget.queryOptions == null ? widget.documents.length : null,
      ),
      const SizedBox(height: 8.0),
      _scopeOption(
        scope: ExportScope.whole,
        title: 'Entire collection',
        description: 'Every document, ignoring the filter. Streams in batches.',
        count: widget.totalDocumentCount,
      ),
      const SizedBox(height: 12.0),
      Text(
        _scopeSummary(),
        style: CompassTypography.caption(color: _theme.textMuted),
      ),
      if (_isExportRunning) ...[
        const SizedBox(height: 10.0),
        _buildProgressPanel(),
      ],
      if (_exportPreview.isNotEmpty && !_isExportRunning) ...[
        const SizedBox(height: 10.0),
        Container(
          constraints: const BoxConstraints(maxHeight: 140.0),
          padding: const EdgeInsets.all(10.0),
          decoration: BoxDecoration(
            color: _theme.bgInput,
            borderRadius: BorderRadius.circular(8.0),
            border: Border.all(color: _theme.border, width: 1.0),
          ),
          child: SingleChildScrollView(
            child: Text(
              _exportPreview,
              style: CompassTypography.monoSmall(color: _theme.textSecondary),
            ),
          ),
        ),
      ],
      if (_statusText != null) ...[
        const SizedBox(height: 10.0),
        _statusBanner(),
      ],
      LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 420.0;
          if (_isExportRunning) return _buildExportProgressFooter();
          if (compact) {
            return _buildCompactExportFooter();
          }
          return CompassModalFooter(
            children: [
              CompassSecondaryButton(label: 'Cancel', onTap: widget.onClose),
              CompassSecondaryButton(
                label: 'Copy to Clipboard',
                iconSvg: CompassSvgIcons.copy,
                onTap: _handleExport,
              ),
              CompassPrimaryButton(
                label: _downloadLabel,
                iconSvg: CompassSvgIcons.download,
                onTap: _handleDownload,
              ),
            ],
          );
        },
      ),
    ];
  }

  /// File verbs differ by platform: desktop writes a path, phones open the
  /// share sheet. After a successful save the action becomes "… Again", since
  /// the same dialog stays open and the natural next action is a re-export.
  String get _downloadLabel {
    final isMobile = Platform.isAndroid || Platform.isIOS;
    if (_hasDownloaded) return isMobile ? 'Export Again' : 'Download Again';
    return isMobile ? 'Export File' : 'Download';
  }

  /// One selectable radio-style card for the export scope.
  Widget _scopeOption({
    required ExportScope scope,
    required String title,
    required String description,
    int? count,
  }) {
    final selected = _scope == scope;
    final countLabel = count == null
        ? null
        : '$count document${count == 1 ? '' : 's'}';
    return GestureDetector(
      onTap: _isExportRunning
          ? null
          : () => setState(() {
                _scope = scope;
                _exportPreview = '';
                _statusText = null;
                _refreshScopeCount();
                // Scope changes what a re-export would contain.
                _hasDownloaded = false;
              }),
      child: Container(
        padding: const EdgeInsets.all(12.0),
        decoration: BoxDecoration(
          color: selected ? _theme.greenBadgeBg : _theme.bgInput,
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(
            color: selected ? _theme.accent : _theme.border,
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 14.0,
              height: 14.0,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? _theme.accent : _theme.textMuted,
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 6.0,
                      height: 6.0,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _theme.accent,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CompassTypography.header(color: _theme.textPrimary),
                  ),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CompassTypography.caption(color: _theme.textMuted),
                  ),
                ],
              ),
            ),
            if (countLabel != null) ...[
              const SizedBox(width: 8.0),
              Text(
                countLabel,
                style: CompassTypography.caption(color: _theme.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _scopeSummary() {
    final count = _cachedCount;
    final where = _scope == ExportScope.active ? 'current query' : 'entire collection';
    final estimate = count == null ? '' : ' ($count)';
    if (_isExportRunning) {
      final progress = _progress;
      final done = progress?.documents ?? 0;
      return 'Exporting $where: $done document${done == 1 ? '' : 's'}…';
    }
    return 'Will export $where$estimate as ${_format.toUpperCase()}.';
  }

  Widget _buildProgressPanel() {
    final progress = _progress;
    final documents = progress?.documents ?? 0;
    final fraction = progress?.fraction;
    final total = progress?.total;
    final bytes = progress?.bytes ?? 0;
    final status = _cancelRequested
        ? 'Cancelling…'
        : (total == null
            ? '$documents documents · ${_humanBytes(bytes)}'
            : '$documents / $total documents · ${_humanBytes(bytes)}');

    return Container(
      padding: const EdgeInsets.all(10.0),
      decoration: BoxDecoration(
        color: _theme.bgInput,
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: _theme.border, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  status,
                  style: CompassTypography.caption(color: _theme.textSecondary),
                ),
              ),
              Text(
                fraction == null ? 'Working…' : '${(fraction * 100).round()}%',
                style: CompassTypography.caption(color: _theme.accent),
              ),
            ],
          ),
          const SizedBox(height: 8.0),
          ClipRRect(
            borderRadius: BorderRadius.circular(3.0),
            child: SizedBox(
              height: 6.0,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: _theme.bgSubtle),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: fraction ?? 0.0,
                    child: ColoredBox(color: _theme.accent),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportProgressFooter() {
    return Container(
      padding: const EdgeInsets.only(top: 12.0),
      margin: const EdgeInsets.only(top: 4.0),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _theme.border, width: 1.0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: CompassSecondaryButton(
              label: _cancelRequested ? 'Cancelling…' : 'Cancel Export',
              onTap: _cancelRequested ? null : _handleCancelExport,
            ),
          ),
        ],
      ),
    );
  }

  static String _humanBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Phone footer: three equal columns so Cancel / Copy / Download stay on
  /// one line. Labels ellipsize rather than forcing the buttons to wrap.
  Widget _buildCompactExportFooter() {
    if (_isExportRunning) return _buildExportProgressFooter();

    return Container(
      padding: const EdgeInsets.only(top: 12.0),
      margin: const EdgeInsets.only(top: 4.0),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _theme.border, width: 1.0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: CompassSecondaryButton(
              label: 'Cancel',
              onTap: widget.onClose,
            ),
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: CompassSecondaryButton(
              label: 'Copy',
              onTap: _handleExport,
            ),
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: CompassPrimaryButton(
              label: _downloadLabel,
              onTap: _handleDownload,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildImportBody() {
    return [
      const CompassFieldLabel(label: 'Upload JSON File'),
      _buildFilePicker(),
      const SizedBox(height: 14.0),
      const CompassFieldLabel(label: 'or Paste JSON Data'),
      CompassInput(
        controller: _importController,
        placeholder: "[ { title: 'Document 1' }, { title: 'Document 2' } ]",
        maxLines: 8,
        autoIndent: true,
        onChanged: (_) {
          if (_statusText != null) setState(() => _statusText = null);
        },
      ),
      if (_statusText != null) ...[
        const SizedBox(height: 10.0),
        _statusBanner(),
      ],
      CompassModalFooter(
        children: [
          CompassSecondaryButton(label: 'Cancel', onTap: widget.onClose),
          CompassPrimaryButton(
            label: 'Import Documents',
            iconSvg: CompassSvgIcons.upload,
            onTap: _handleImport,
          ),
        ],
      ),
    ];
  }

  Widget _buildFilePicker() {
    final hasFile = _fileName != null;
    final subtitle = hasFile
        ? (_fileDocumentCount != null
            ? '$_fileDocumentCount document${_fileDocumentCount == 1 ? '' : 's'} ready'
            : 'Selected file')
        : 'Choose a .json file exported from Compass or MongoDB';

    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: hasFile ? _theme.greenBadgeBg : _theme.bgInput,
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(
          color: hasFile ? _theme.accent : _theme.border,
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          CompassSvg(
            svgString: hasFile ? CompassSvgIcons.file : CompassSvgIcons.upload,
            size: 18.0,
            color: hasFile ? _theme.accent : _theme.textMuted,
          ),
          const SizedBox(width: 10.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasFile ? _fileName! : 'No file selected',
                  style: CompassTypography.bodyMedium(
                    color: hasFile ? _theme.textPrimary : _theme.textSecondary,
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  subtitle,
                  style: CompassTypography.caption(color: _theme.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8.0),
          CompassSecondaryButton(
            label: _isPickingFile
                ? 'Opening…'
                : (hasFile ? 'Change File' : 'Choose JSON File'),
            onTap: _isPickingFile ? null : _pickJsonFile,
          ),
        ],
      ),
    );
  }

  Widget _formatCard({
    required String id,
    required String title,
    required String description,
    required String iconSvg,
  }) {
    final selected = _format == id;
    return GestureDetector(
      onTap: () => setState(() {
        _format = id;
        _exportPreview = '';
        _statusText = null;
        // A different format is a different export: the "… Again" wording
        // would refer to a file that no longer matches these settings.
        _hasDownloaded = false;
      }),
      child: Container(
        padding: const EdgeInsets.all(12.0),
        decoration: BoxDecoration(
          color: selected ? _theme.greenBadgeBg : _theme.bgInput,
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(
            color: selected ? _theme.accent : _theme.border,
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            CompassSvg(
                svgString: iconSvg,
                size: 15.0,
                color: _theme.accent),
            const SizedBox(width: 8.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        CompassTypography.header(color: _theme.textPrimary),
                  ),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        CompassTypography.caption(color: _theme.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBanner() {
    final color = _statusIsError ? CompassColors.errorRed : _theme.accent;
    final bg = _statusIsError ? CompassColors.errorRedBg : _theme.greenBadgeBg;
    final border =
        _statusIsError ? CompassColors.errorRedBorder : _theme.greenBadgeBorder;
    return Container(
      padding: const EdgeInsets.all(10.0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: border, width: 1.0),
      ),
      child: Row(
        children: [
          CompassSvg(
            svgString: _statusIsError
                ? CompassSvgIcons.activity
                : CompassSvgIcons.check,
            size: 13.0,
            color: color,
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: Text(_statusText!,
                style: CompassTypography.caption(color: color)),
          ),
        ],
      ),
    );
  }
}
