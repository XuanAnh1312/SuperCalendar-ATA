import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:flutter_application/app/routes/app_routes.dart';
import 'package:flutter_application/core/services/app_state.dart';
import 'package:flutter_application/core/widgets/app_widgets.dart';
import 'package:flutter_application/features/calendar/presentation/screens/event_form_screen.dart';
import 'package:flutter_application/features/note/domain/quick_note_event_draft.dart';

class QuickNoteEventButton extends StatelessWidget {
  const QuickNoteEventButton({super.key, required this.controller});

  final TextEditingController controller;

  void _openDraft(BuildContext context) {
    final app = AppScope.read(context);
    final draft = QuickNoteEventDraft.parse(
      controller.text,
      today: app.today,
    );
    if (draft == null) {
      showAppSnack(context, 'Schedule name start time - end time');
      return;
    }

    FocusScope.of(context).unfocus();
    pushFullScreen<void>(
      context,
      EventFormScreen(
        initialDate: draft.date,
        initialTitle: draft.title,
        initialStartMinutes: draft.startMinutes,
        initialEndMinutes: draft.endMinutes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => OutlinedActionButton(
    label: 'Create event',
    icon: LucideIcons.calendarPlus,
    onTap: () => _openDraft(context),
  );
}
