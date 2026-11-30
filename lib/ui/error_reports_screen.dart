import 'package:flutter/material.dart';

import '../l10n/tr.dart';
import '../platform/platform_info.dart';
import '../reporting/error_reports.dart';
import '../reporting/report_switch.dart';
import '../reporting/session_record.dart';
import '../reporting/video_report.dart';
import '../theme/tv_theme.dart';
import 'format.dart';
import 'widgets/screen_layout.dart';
import 'widgets/tv_focus.dart';

/// Error reports (error-reporting D8): this device's switch, what a report
/// holds, a test report, and the last report's ID for a tester to quote.
/// Builds without a reporting address show why nothing can be sent, with
/// the switch and the button disabled.
class ErrorReportsScreen extends StatefulWidget {
  const ErrorReportsScreen({super.key});

  @override
  State<ErrorReportsScreen> createState() => _ErrorReportsScreenState();
}

class _ErrorReportsScreenState extends State<ErrorReportsScreen> {
  bool _sending = false;

  /// The last test's outcome: its ID, or null when it couldn't be sent.
  ({String? id})? _test;

  /// What the video report button last did (video-report D11).
  ButtonResult? _video;

  void _armVideoReport() => setState(() => _video = VideoReports.instance.armButton());

  Future<void> _sendTest() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _test = null;
    });
    final id = await ErrorReports.sendTest();
    if (!mounted) return;
    setState(() {
      _sending = false;
      _test = (id: id == null ? null : ReportSwitch.shortId(id));
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final available = ErrorReports.available;
    final reports = ReportSwitch.instance;
    Widget help(String text, {Color? color}) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100), child: Text(text, style: g.body(24, color: color ?? g.textDim)));

    return TvPage(
      title: tr.errorReports,
      hints: tr.moveOkSelectEscBack,
      onBack: () => Navigator.of(context).pop(),
      child: ListenableBuilder(
        listenable: Listenable.merge([reports, VideoReports.instance, ?ErrorReports.session]),
        builder: (context, _) {
          final on = available && reports.on;
          final test = _test;
          // Newest first (crash-visibility D6).
          final recent = [...?ErrorReports.session?.reports].reversed.toList();
          return FocusTraversalGroup(
            child: ListView(
              padding: ScreenLayout.of(context).pagePadding(const EdgeInsetsDirectional.fromSTEB(100, 40, 100, 40)),
              children: [
                if (!available) ...[
                  help(tr.reportsNotInBuild, color: g.nowLine),
                  const SizedBox(height: 28),
                ],
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TvToggle(
                    label: tr.sendErrorReportsFrom,
                    on: on,
                    autofocus: available,
                    onPressed: available ? () => ErrorReports.setOn(!reports.on) : null,
                  ),
                ),
                const SizedBox(height: 12),
                help(tr.errorReportsExplain),
                const SizedBox(height: 8),
                help(tr.errorReportsAutomatic),
                const SizedBox(height: 8),
                help(tr.errorReportsOff),
                const SizedBox(height: 40),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TvButton(
                    label: tr.sendATestReport,
                    icon: Icons.send,
                    // Stays enabled while sending, so focus stays put.
                    onPressed: on ? _sendTest : null,
                  ),
                ),
                const SizedBox(height: 18),
                if (test != null)
                  Text(test.id == null ? tr.testReportNotSent : tr.testReportSent(test.id!),
                      style: g.body(26, color: test.id == null ? g.nowLine : g.text))
                else if (available)
                  Text(reports.shortLastId == null ? tr.noReportSentYet : tr.lastReportId(reports.shortLastId!),
                      style: g.body(26, color: g.text)),
                if (test?.id != null || (test == null && available && reports.shortLastId != null)) ...[
                  const SizedBox(height: 8),
                  help(tr.quoteReportId),
                ],
                if (available && recent.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(tr.recentReports, style: g.body(26, color: g.text)),
                  const SizedBox(height: 6),
                  for (final r in recent)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(recentReportLine(r), style: g.body(24, color: g.textDim)),
                    ),
                ],
                // Video reports are Android's (video-report).
                if (PlatformInfo.isAndroid) ...[
                  const SizedBox(height: 40),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TvButton(
                      label: tr.sendAVideoReport,
                      icon: Icons.videocam,
                      onPressed: on ? _armVideoReport : null,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (on && (VideoReports.instance.armed == VideoTrigger.button || _video == ButtonResult.alreadyArmed))
                    Text(tr.videoReportArmed, style: g.body(26, color: g.text))
                  else if (on && _video == ButtonResult.tooSoon)
                    Text(tr.videoReportTooSoon, style: g.body(26, color: g.nowLine))
                  else
                    help(tr.videoReportHelp),
                  const SizedBox(height: 8),
                  help(tr.videoReportsExplain),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// "Unexpected exit · today 9:05 PM · 3fa9c2d1": a recent report's kind,
/// local time and short ID.
String recentReportLine(RecentReport r) {
  final kind = switch (r.kind) {
    'test' => tr.reportKindTest,
    'video' => tr.reportKindVideo,
    'exit' => tr.reportKindExit,
    'slowStart' => tr.reportKindSlowStart,
    _ => tr.reportKindError,
  };
  return '$kind  ·  ${formatRecent(r.at.toLocal())}  ·  ${ReportSwitch.shortId(r.id)}';
}
