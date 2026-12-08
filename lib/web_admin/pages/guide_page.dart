import 'package:flutter/material.dart';

import '../../channels/channel.dart';
import '../../ui/format.dart';
import '../app.dart';
import '../widgets/channel_icon.dart';
import '../widgets/common.dart';
import '../../l10n/tr.dart';
import '../../ui/widgets/server_text.dart';

/// What airs on each channel, at most 24 hours ahead: channel rows over a
/// time axis on wide screens, one channel's list on phones. Each channel,
/// and the program on now, can be watched (web-player); a later program
/// shows its details.
class GuidePage extends StatefulWidget {
  const GuidePage({super.key, required this.profileId});
  final String profileId;

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  /// Hours shown at once on a wide screen.
  static const span = 3;

  late final DateTime _start = () {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, now.hour);
  }();
  int _offset = 0;
  String? _channel;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
        final wide = size.maxWidth >= 720;
        final from = _start.add(Duration(hours: wide ? _offset : 0));
        final hours = wide ? span : 24;
        return DataView<Map<String, Object?>>(
          key: ValueKey('$wide $_offset'),
          load: () async => (await context.api.get('profiles/${widget.profileId}/guide',
              {'from': from.toUtc().toIso8601String(), 'hours': '$hours'}))! as Map<String, Object?>,
          builder: (context, data, _) {
            final channels = (data['channels'] as List).cast<Map<String, Object?>>();
            _colors = data['colors'] as Map?;
            return wide ? _grid(context, channels, from, hours) : _list(context, channels);
          },
        );
      });

  /// The profile's server colours (guide-server-colors), when it shows them.
  Map? _colors;

  /// The key: each source's colour and name; Default (no hex) in the
  /// guide's own programme colour.
  Widget _key(BuildContext context) {
    final sources = (_colors?['sources'] as List? ?? const []).cast<Map>();
    return Wrap(spacing: 16, runSpacing: 4, children: [
      for (final s in sources)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 14, height: 14, decoration: BoxDecoration(color: hexColor(s['hex']) ?? Theme.of(context).colorScheme.secondaryContainer, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          ServerText('${s['name']}'),
        ]),
    ]);
  }

  Widget _grid(BuildContext context, List<Map<String, Object?>> channels, DateTime from, int hours) {
    final scheme = Theme.of(context).colorScheme;
    final to = from.add(Duration(hours: hours));
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Semantics(header: true, child: Text(tr.guide2, style: Theme.of(context).textTheme.headlineSmall)),
          ),
          IconButton(
            tooltip: tr.earlier,
            icon: const Icon(Icons.chevron_left),
            onPressed: _offset == 0 ? null : () => setState(() => _offset -= span),
          ),
          Text('${formatDate(from)}  ${formatRange(from, to)}'),
          IconButton(
            tooltip: tr.later,
            icon: const Icon(Icons.chevron_right),
            onPressed: _offset + span >= 24 ? null : () => setState(() => _offset += span),
          ),
        ]),
        if (_colors != null) ...[const SizedBox(height: 4), _key(context)],
        const SizedBox(height: 8),
        Expanded(
          child: LayoutBuilder(builder: (context, size) {
            const label = 180.0;
            final perMinute = (size.maxWidth - label) / (hours * 60);
            double x(DateTime t) => t.difference(from).inSeconds / 60 * perMinute;
            return Column(children: [
              SizedBox(
                height: 28,
                child: Stack(children: [
                  for (var m = 0; m < hours * 60; m += 30)
                    PositionedDirectional(
                      start: label + m * perMinute,
                      child: Text(formatTime(from.add(Duration(minutes: m))), style: Theme.of(context).textTheme.labelSmall),
                    ),
                ]),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: channels.length,
                  itemBuilder: (context, i) {
                    final c = channels[i];
                    final airings = (c['airings'] as List).cast<Map<String, Object?>>();
                    return SizedBox(
                      height: 56,
                      child: Stack(children: [
                        PositionedDirectional(
                          start: 0,
                          width: label - 4,
                          top: 2,
                          bottom: 2,
                          child: Row(children: [
                            ChannelIconView(
                              icon: ChannelIcon.fromJson((c['icon'] as Map).cast<String, Object?>()),
                              profileId: widget.profileId,
                              channelId: c['id'] as String,
                              size: 28,
                              fallbackText: c['name'] as String,
                            ),
                            const SizedBox(width: 4),
                            Expanded(child: ServerText('${c['number']} ${c['name']}', maxLines: 2, overflow: TextOverflow.ellipsis)),
                            IconButton(
                              key: ValueKey('guide-watch-${c['id']}'),
                              tooltip: tr.watch,
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.play_circle_outline),
                              onPressed: () => _watch(c),
                            ),
                          ]),
                        ),
                        for (final a in airings)
                          () {
                            final start = DateTime.parse(a['start'] as String).toLocal();
                            final end = DateTime.parse(a['end'] as String).toLocal();
                            final left = x(start).clamp(0.0, size.maxWidth - label);
                            final right = x(end).clamp(0.0, size.maxWidth - label);
                            return PositionedDirectional(
                              start: label + left,
                              width: (right - left - 2).clamp(0.0, double.infinity),
                              top: 2,
                              bottom: 2,
                              child: Tooltip(
                                message: _describe(a, start, end),
                                child: Material(
                                  color: a['offAir'] == true
                                      ? scheme.surfaceContainerLow
                                      : hexColor(a['color']) ?? scheme.secondaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                  child: InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () => _details(c, a, start, end),
                                  child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                  child: ServerText(
                                    a['title'] as String,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: hexColor(a['color']) != null ? Colors.white : scheme.onSecondaryContainer, fontSize: 13),
                                  ),
                                  ),
                                  ),
                                ),
                              ),
                            );
                          }(),
                      ]),
                    );
                  },
                ),
              ),
            ]);
          }),
        ),
      ]),
    );
  }

  Widget _list(BuildContext context, List<Map<String, Object?>> channels) {
    if (channels.isEmpty) return PageBody(title: tr.guide2, children: [Text(tr.noChannelsYet2)]);
    final selected = channels.firstWhere((c) => c['id'] == _channel, orElse: () => channels.first);
    final airings = (selected['airings'] as List).cast<Map<String, Object?>>();
    return PageBody(title: tr.guide2, children: [
      DropdownButtonFormField<String>(
        initialValue: selected['id'] as String,
        isExpanded: true,
        decoration: InputDecoration(labelText: tr.channel3),
        items: [
          for (final c in channels)
            DropdownMenuItem(value: c['id'] as String, child: ServerText('${c['number']}  ${c['name']}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (id) => setState(() => _channel = id),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.icon(
          key: ValueKey('guide-watch-${selected['id']}'),
          icon: const Icon(Icons.play_arrow),
          label: Text(tr.watch),
          onPressed: () => _watch(selected),
        ),
      ),
      if (_colors != null) ...[const SizedBox(height: 8), _key(context)],
      const SizedBox(height: 8),
      for (final a in airings)
        () {
          final start = DateTime.parse(a['start'] as String).toLocal();
          final end = DateTime.parse(a['end'] as String).toLocal();
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: SizedBox(
                width: 72,
                child: Row(children: [
                  if (hexColor(a['color']) case final c?) ...[
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                    const SizedBox(width: 4),
                  ],
                  Flexible(child: Text(formatTime(start))),
                ])),
            title: ServerText(a['title'] as String),
            subtitle: Text(_describe(a, start, end)),
            onTap: () => _details(selected, a, start, end),
          );
        }(),
    ]);
  }

  /// Opens channel [c] in the player for its kind; Back comes here.
  void _watch(Map<String, Object?> c) =>
      context.go('/profiles/${widget.profileId}/watch/${Uri.encodeComponent('${c['id']}')}?from=guide');

  /// A program's details; one on now also offers Watch.
  Future<void> _details(Map<String, Object?> c, Map<String, Object?> a, DateTime start, DateTime end) async {
    final now = DateTime.now();
    final on = !now.isBefore(start) && now.isBefore(end) && a['offAir'] != true;
    final watch = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: ServerText(a['title'] as String),
        content: ServerText('${c['number']}  ${c['name']}\n${_describe(a, start, end)}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr.close)),
          if (on)
            FilledButton.icon(
              key: const ValueKey('guide-watch-now'),
              icon: const Icon(Icons.play_arrow),
              onPressed: () => Navigator.of(context).pop(true),
              label: Text(tr.watch),
            ),
        ],
      ),
    );
    if (watch == true && mounted) _watch(c);
  }

  static String _describe(Map<String, Object?> a, DateTime start, DateTime end) {
    final breaks = a['breaks'] as Map?;
    final mids = breaks?['mids'] as int? ?? 0;
    return [
      formatRange(start, end),
      if ((a['detail'] as String?)?.isNotEmpty == true) a['detail'] as String,
      if (a['block'] != null) a['block'] as String,
      if (a['premiere'] == true) tr.newEpisode,
      if (a['songs'] != null) tr.songs2('${a['songs']}'),
      if (breaks != null) mids > 0 ? tr.breaksInside2(mids) : tr.breaksBetweenPrograms,
    ].joinShown(' · ');
  }
}
