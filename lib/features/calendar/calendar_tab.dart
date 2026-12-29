import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:kalender/kalender.dart';
import 'package:superapp/features/calendar/calendar_event.dart';
import 'package:superapp/features/calendar/event_pages.dart';
import 'package:tmail_ui_user/features/numberinbox/calendar/calendar_client.dart';

/// The calendar of the signed-in mailbox, with its own pages and back button.
/// Another login starts it again, so nothing of the last one is kept.
class CalendarTab extends StatelessWidget {
  const CalendarTab({
    super.key,
    required this.client,
    required this.login,
    required this.visible,
    this.now = DateTime.now,
  });

  final CalendarClient client;
  final ValueListenable<String?> login;

  /// Whether the tab is on screen. It loads each time it comes there.
  final bool visible;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: login,
    builder: (context, authorization, _) {
      if (authorization == null) return const SizedBox.shrink();
      return MaterialApp(
        key: ValueKey(authorization),
        debugShowCheckedModeBanner: false,
        theme: ThemeUtils.buildAppTheme(context),
        home: _CalendarPage(
          client: client,
          authorization: authorization,
          visible: visible,
          now: now,
        ),
      );
    },
  );
}

class _CalendarPage extends StatefulWidget {
  const _CalendarPage({
    required this.client,
    required this.authorization,
    required this.visible,
    required this.now,
  });

  final CalendarClient client;
  final String authorization;
  final bool visible;
  final DateTime Function() now;

  @override
  State<_CalendarPage> createState() => _CalendarPageState();
}

enum _Mode { upcoming, month }

class _CalendarPageState extends State<_CalendarPage> {
  /// How far the upcoming list looks.
  static const _ahead = 90;

  late final DateTime _today = DateUtils.dateOnly(widget.now());
  late final _upcoming = ScheduleViewConfiguration.continuous(
    name: 'Upcoming',
    initialDateTime: _today,
    displayRange: KalenderDateTimeRange(
      start: _today,
      end: DateUtils.addDaysToDate(_today, _ahead),
    ),
  );
  late final _month = MonthViewConfiguration.singleMonth(
    name: 'Month',
    initialDateTime: _today,
    displayRange: KalenderDateTimeRange(
      start: DateTime(_today.year - 1, _today.month),
      end: DateTime(_today.year + 2, _today.month),
    ),
  );
  late final _controller = KalenderController(viewConfiguration: _upcoming);
  final _events = DefaultEventsController();

  _Mode _mode = _Mode.upcoming;
  bool _loading = false;
  bool _failed = false;
  bool _empty = false;
  int _latest = 0;

  @override
  void initState() {
    super.initState();
    _controller.visibleDateTimeRange.addListener(_pageChanged);
    if (widget.visible) _load();
  }

  @override
  void didUpdateWidget(_CalendarPage old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible) _load();
  }

  @override
  void dispose() {
    _controller.visibleDateTimeRange.removeListener(_pageChanged);
    _controller.dispose();
    _events.dispose();
    super.dispose();
  }

  void _pageChanged() {
    // The list covers its whole range at once.
    if (_mode != _Mode.month || !widget.visible) return;
    // It can report while the views are being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final request = ++_latest;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final shown = _mode == _Mode.month
        ? _controller.visibleDateTimeRange.value
        : _upcoming.dateTimeRange;
    try {
      // A day more on each side: all-day events are stored as UTC days.
      final entries = await widget.client.events(
        widget.authorization,
        from: DateUtils.addDaysToDate(shown.start, -1).toUtc(),
        to: DateUtils.addDaysToDate(shown.end, 1).toUtc(),
      );
      if (!mounted || request != _latest) return;
      _events.clearEvents();
      _events.addEvents([for (final entry in entries) AppEvent(entry)]);
      setState(() {
        _loading = false;
        _empty = entries.isEmpty;
      });
    } catch (error) {
      // A CalendarException carries only a reason; anything else, its type.
      debugPrint(
        'Calendar: loading failed: '
        '${error is CalendarException ? error : error.runtimeType}',
      );
      if (!mounted || request != _latest) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _show(_Mode mode) {
    setState(() => _mode = mode);
    _controller.viewConfiguration = mode == _Mode.month ? _month : _upcoming;
    _load();
  }

  void _open(KalenderEvent event) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EventDetailsPage(event: event as AppEvent),
    ),
  );

  Future<void> _add() async {
    final added = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => AddEventPage(
          now: widget.now(),
          save:
              ({
                required title,
                required start,
                required end,
                required allDay,
                required notes,
              }) => widget.client.add(
                widget.authorization,
                title: title,
                start: start,
                end: end,
                allDay: allDay,
                notes: notes,
              ),
        ),
      ),
    );
    if (added == true && mounted) await _load();
  }

  Widget _tile(BuildContext context, KalenderEvent event, {bool time = false}) {
    final colors = Theme.of(context).colorScheme;
    final shown = event as AppEvent;
    final style = TextStyle(color: colors.onPrimaryContainer);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: time ? 6 : 0),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            shown.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style.copyWith(fontSize: time ? 15 : 11),
          ),
          if (time)
            Text(
              describeTime(context, shown.entry),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _monthTitle() => ValueListenableBuilder(
    valueListenable: _controller.visibleDateTimeRange,
    builder: (context, range, _) => Row(
      children: [
        IconButton(
          tooltip: 'Previous month',
          onPressed: _controller.animateToPreviousPage,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            MaterialLocalizations.of(context).formatMonthYear(
              // The first weeks shown can belong to the month before.
              DateUtils.addDaysToDate(range.start, 15),
            ),
            textAlign: TextAlign.center,
          ),
        ),
        IconButton(
          tooltip: 'Next month',
          onPressed: _controller.animateToNextPage,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Calendar'),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(4),
        child: SizedBox(
          height: 4,
          child: _loading ? const LinearProgressIndicator() : null,
        ),
      ),
    ),
    floatingActionButton: FloatingActionButton(
      tooltip: 'New event',
      onPressed: _add,
      child: const Icon(Icons.add),
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: SegmentedButton<_Mode>(
            segments: const [
              ButtonSegment(value: _Mode.upcoming, label: Text('Upcoming')),
              ButtonSegment(value: _Mode.month, label: Text('Month')),
            ],
            selected: {_mode},
            onSelectionChanged: (selected) => _show(selected.single),
          ),
        ),
        if (_mode == _Mode.month) _monthTitle(),
        if (_failed)
          ListTile(
            title: const Text("Couldn't load your calendar."),
            trailing: TextButton(
              onPressed: _load,
              child: const Text('Try again'),
            ),
          ),
        if (_mode == _Mode.upcoming && _empty && !_loading && !_failed)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No upcoming events'),
          ),
        Expanded(
          child: KalenderView(
            eventsController: _events,
            kalenderController: _controller,
            // Events are changed by their forms only.
            interaction: KalenderInteraction(
              allowResizing: false,
              allowRescheduling: false,
              allowEventCreation: false,
            ),
            callbacks: KalenderCallbacks(onEventTapped: _open),
            components: KalenderComponents(
              monthComponents: MonthComponents(
                headerComponents: MonthHeaderComponents(
                  // Full day names wrap on a phone.
                  weekDayHeaderStringBuilder: (context, date) => const [
                    'Mon',
                    'Tue',
                    'Wed',
                    'Thu',
                    'Fri',
                    'Sat',
                    'Sun',
                  ][date.weekday - 1],
                ),
              ),
            ),
            views: [
              MonthViewParts(
                body: MonthBody(
                  tileComponents: TileComponents(
                    tileBuilder: (context, event, _) => _tile(context, event),
                  ),
                ),
              ),
              ScheduleViewParts(
                body: ScheduleBody(
                  configuration: ScheduleBodyConfiguration(
                    emptyDay: EmptyDayBehavior.hide,
                  ),
                  tileComponents: ScheduleTileComponents(
                    tileBuilder: (context, event, _) =>
                        _tile(context, event, time: true),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
