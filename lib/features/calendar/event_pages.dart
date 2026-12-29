import 'package:flutter/material.dart';
import 'package:superapp/features/calendar/calendar_event.dart';
import 'package:tmail_ui_user/features/numberinbox/calendar/calendar_client.dart';

class EventDetailsPage extends StatelessWidget {
  const EventDetailsPage({super.key, required this.event});

  final AppEvent event;

  @override
  Widget build(BuildContext context) {
    final entry = event.entry;
    return Scaffold(
      appBar: AppBar(title: const Text('Event')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(event.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(describeTime(context, entry)),
          if (entry.repeats) const Text('Repeats'),
          if (entry.location.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(entry.location),
          ],
          if (entry.notes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(entry.notes),
          ],
        ],
      ),
    );
  }
}

/// Saves a new event and closes with true.
class AddEventPage extends StatefulWidget {
  const AddEventPage({super.key, required this.save, required this.now});

  final Future<void> Function({
    required String title,
    required DateTime start,
    required DateTime end,
    required bool allDay,
    required String notes,
  })
  save;
  final DateTime now;

  @override
  State<AddEventPage> createState() => _AddEventPageState();
}

class _AddEventPageState extends State<AddEventPage> {
  final _title = TextEditingController();
  final _notes = TextEditingController();
  late DateTime _start = DateTime(
    widget.now.year,
    widget.now.month,
    widget.now.day,
    widget.now.hour + 1,
  );
  late DateTime _end = _start.add(const Duration(hours: 1));
  bool _allDay = false;
  bool _saving = false;
  String? _problem;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate(DateTime current, ValueChanged<DateTime> set) async {
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    set(
      DateTime(date.year, date.month, date.day, current.hour, current.minute),
    );
  }

  Future<void> _pickTime(DateTime current, ValueChanged<DateTime> set) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    set(
      DateTime(
        current.year,
        current.month,
        current.day,
        time.hour,
        time.minute,
      ),
    );
  }

  /// Moving the start keeps the length.
  void _setStart(DateTime start) => setState(() {
    final length = _end.difference(_start);
    _start = start;
    _end = start.add(length);
  });

  void _setEnd(DateTime end) => setState(() => _end = end);

  Future<void> _save() async {
    // In the form the end is the last day; an event ends the day after it.
    final end = _allDay ? DateTime(_end.year, _end.month, _end.day + 1) : _end;
    final start = _allDay
        ? DateTime(_start.year, _start.month, _start.day)
        : _start;
    final problem = _title.text.trim().isEmpty
        ? 'Add a title.'
        : !end.isAfter(start)
        ? 'The end must be after the start.'
        : null;
    setState(() {
      _problem = problem;
      _saving = problem == null;
    });
    if (problem != null) return;
    try {
      await widget.save(
        title: _title.text.trim(),
        start: start,
        end: end,
        allDay: _allDay,
        notes: _notes.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on CalendarException catch (error) {
      debugPrint('Calendar: saving failed: $error');
      if (mounted) {
        setState(() {
          _saving = false;
          _problem = "Couldn't save the event. Try again.";
        });
      }
    }
  }

  Widget _when(String label, DateTime value, ValueChanged<DateTime> set) {
    final words = MaterialLocalizations.of(context);
    return Row(
      children: [
        SizedBox(width: 56, child: Text(label)),
        Expanded(
          child: Wrap(
            children: [
              TextButton(
                onPressed: () => _pickDate(value, set),
                child: Text(words.formatMediumDate(value)),
              ),
              if (!_allDay)
                TextButton(
                  onPressed: () => _pickTime(value, set),
                  child: Text(
                    words.formatTimeOfDay(TimeOfDay.fromDateTime(value)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('New event'),
      actions: [
        TextButton(
          onPressed: _saving ? null : _save,
          child: const Text('Save'),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Title'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('All day'),
          value: _allDay,
          onChanged: (value) => setState(() => _allDay = value),
        ),
        _when('Start', _start, _setStart),
        _when('End', _end, _setEnd),
        TextField(
          controller: _notes,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(labelText: 'Notes'),
        ),
        if (_problem case final problem?)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              problem,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    ),
  );
}
