import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../commercials/commercial_pool.dart';
import '../library/library_index.dart';
import '../theme/tv_theme.dart';
import 'folder_picker_screen.dart';
import 'menu_screen.dart' show confirm;
import 'widgets/adaptive.dart';
import 'widgets/screen_layout.dart';
import 'widgets/tv_focus.dart';
import '../l10n/tr.dart';
import 'widgets/server_text.dart';

/// Rename a commercial pool, set its type, choose its folders, or delete it.
class PoolEditorScreen extends StatefulWidget {
  const PoolEditorScreen({super.key, required this.pool});

  final CommercialPool pool;

  @override
  State<PoolEditorScreen> createState() => _PoolEditorScreenState();
}

class _PoolEditorScreenState extends State<PoolEditorScreen> {
  late final _name = TextEditingController(text: widget.pool.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  CommercialPool get _pool => widget.pool;

  Future<void> _rename() async {
    await AppScope.read(context).renamePool(_pool, _name.text);
    if (mounted) setState(() => _name.text = _pool.name);
  }

  Future<void> _setKind(PoolKind kind) async {
    final tuner = AppScope.tunerOf(context);
    await AppScope.read(context).setPoolKind(_pool, kind);
    // What's playing plays on; the new breaks start after it.
    await tuner.reschedule();
  }

  Future<void> _addFolders() async {
    final roots = await Navigator.of(context).push<List<PoolRoot>>(
      MaterialPageRoute(builder: (_) => FolderPickerScreen(initial: _pool.roots, poolName: _pool.name)),
    );
    if (roots == null || !mounted) return;
    await AppScope.read(context).setPoolRoots(_pool, roots);
  }

  Future<void> _remove(PoolRoot root) =>
      AppScope.read(context).setPoolRoots(_pool, [for (final r in _pool.roots) if (r.itemId != root.itemId) r]);

  Future<void> _delete() async {
    final ok = await confirm(context,
        title: tr.delete2(_pool.name),
        message: tr.itsVideosGo,
        action: tr.delete);
    if (!ok || !mounted) return;
    final app = AppScope.read(context);
    final tuner = AppScope.tunerOf(context);
    await app.deletePool(_pool);
    await tuner.reschedule();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final g = context.guide;
    final clips = app.catalog.clipsFor(_pool.id);
    final items = [for (final c in app.library.commercials) if (c.poolIds.contains(_pool.id)) c];
    final reels = items.where((c) => c.runtime > LibraryIndex.maxClip).toList();
    final unsplit = reels.where((r) => !app.catalog.clipsFor(_pool.id).any((c) => c.sourceId == r.id)).length;
    final portrait = ScreenLayout.of(context).isPortrait;
    final bumpers = _pool.kind == PoolKind.bumpers;

    return TvPage(
      title: tr.commercialPool,
      hints: tr.moveOkSelectEsc,
      onBack: () => Navigator.of(context).pop(),
      child: AdaptiveColumns(
                mainPadding: const EdgeInsetsDirectional.fromSTEB(100, 32, 40, 40),
                sideWidth: 640,
                main: [
                  Row(
                    children: [
                      Expanded(child: TvTextField(controller: _name, label: tr.poolName, onSubmitted: (_) => _rename())),
                      const SizedBox(width: 16),
                      TvButton(label: tr.rename, icon: Icons.check, onPressed: _rename),
                    ],
                  ),
                  const SizedBox(height: 36),
                  Text(tr.type, style: g.display(26, weight: FontWeight.w800, color: g.accent)),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final kind in PoolKind.values)
                        TvToggle(
                          label: kind.label,
                          radio: true,
                          on: kind == _pool.kind,
                          onPressed: () => _setKind(kind),
                        ),
                    ],
                  ),
                  const SizedBox(height: 36),
                  Text(tr.folders2, style: g.display(26, weight: FontWeight.w800, color: g.accent)),
                  const SizedBox(height: 6),
                  Text(
                    bumpers ? tr.poolFoldersBumpers : tr.poolFoldersCommercials,
                    style: g.body(24, color: g.textDim),
                  ),
                  const SizedBox(height: 16),
                  if (_pool.roots.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(tr.noFoldersYet, style: g.body(28)),
                    ),
                  for (final root in _pool.roots)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(root.isWholeLibrary ? Icons.video_library : Icons.folder, size: 36, color: g.accent),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(root.label.isEmpty ? tr.libraryLabel2 : app.rootLabel(root),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: g.display(30, weight: FontWeight.w600)),
                          ),
                          TvButton(label: tr.remove, icon: Icons.close, onPressed: () => _remove(root)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TvButton(
                      label: tr.addFolders,
                      icon: Icons.create_new_folder,
                      autofocus: true,
                      onPressed: _addFolders,
                    ),
                  ),
                  // Apart, so ▼ through the folders never lands on it.
                  const SizedBox(height: 48),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TvButton(label: tr.deletePool, icon: Icons.delete, danger: true, onPressed: _delete),
                  ),
                  const SizedBox(height: 24),
                  if (app.refreshing)
                    Text(app.syncStatus, style: g.body(26, weight: FontWeight.w600, color: g.accent))
                  else if (app.syncError != null)
                    Text(tr.lastScanFailed('${app.syncError}'), style: g.body(24, color: g.nowLine)),
                ],
            side: Container(
              margin: portrait ? EdgeInsets.zero : const EdgeInsetsDirectional.fromSTEB(0, 40, 80, 40),
              padding: EdgeInsets.all(portrait ? 28 : 36),
              decoration: BoxDecoration(
                color: g.panel,
                borderRadius: BorderRadius.circular(g.radius * 2),
                border: Border.all(color: g.cellBorder, width: 2),
              ),
              // The help below can outgrow a TV screen in the longer languages.
              child: SingleChildScrollView(
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ServerText(_pool.name.toUpperCase(),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: g.display(30, weight: FontWeight.w800, color: g.accent)),
                  const SizedBox(height: 16),
                  Text(tr.clips3(clips.length), style: g.display(56, weight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                    [
                      tr.videosInFolders(items.length),
                      if (reels.isNotEmpty) tr.longOnesSplit(reels.length),
                      if (unsplit > 0) tr.stillToSplit(unsplit),
                    ].joinShown(' · '),
                    style: g.body(24, color: g.textDim),
                  ),
                  const SizedBox(height: 24),
                  for (final line in [
                    if (bumpers) ...[
                      tr.aMidRollOpens,
                      tr.bumpersTakeAt,
                    ] else
                      tr.commercialsFillBreaks,
                    tr.videosOf5,
                    tr.longerVideosAd,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text('•  $line', style: g.body(24, color: g.textDim)),
                    ),
                ],
              ),
              ),
            ),
      ),
    );
  }
}
