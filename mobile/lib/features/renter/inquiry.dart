import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/network/api.dart';
import 'feed.dart';

class Inquiry extends StatefulWidget {
  const Inquiry({
    super.key,
    required this.api,
    required this.id,
    required this.available,
    required this.expired,
    required this.onSent,
    required this.inbox,
  });
  final DormoraApi api;
  final int id;
  final bool available;
  final VoidCallback expired, onSent, inbox;
  @override
  State<Inquiry> createState() => InquiryState();
}

class InquiryState extends State<Inquiry> {
  final message = TextEditingController();
  bool sending = false, checking = true, pending = false, verified = false;
  String feedback = '';
  DateTime? moveIn;
  DateTime get today {
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    check();
  }

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  Future<void> check() async {
    setState(() {
      checking = true;
      verified = false;
    });
    try {
      final data = await widget.api.renterData('rental-inquiries/mine');
      if (!mounted) return;
      pending = (data['inquiries'] as List).any(
        (r) => r['property_id'] == widget.id && r['status'] == 'pending',
      );
      verified = true;
      if (pending) feedback = '';
    } catch (e) {
      if (!mounted) return;
      if (e is DioException && e.response?.statusCode == 401) widget.expired();
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  Future<void> send() async {
    if (sending || checking || pending || !verified || !widget.available) {
      return;
    }
    if ((moveIn?.isBefore(today) ?? false) || message.text.length > 1000) {
      setState(() => feedback = 'Check your move-in date and message length.');
      return;
    }
    setState(() {
      sending = true;
      feedback = '';
    });
    try {
      await widget.api.inquire(
        widget.id,
        message.text,
        moveIn?.toIso8601String().split('T').first,
      );
      if (!mounted) return;
      pending = true;
      feedback = 'Inquiry sent.';
      message.clear();
      widget.onSent();
    } catch (e) {
      if (!mounted) return;
      final status = e is DioException ? e.response?.statusCode : null;
      if (status == 401) {
        widget.expired();
        return;
      }
      if (status == 409) {
        pending = true;
        widget.onSent();
        return;
      }
      if (status == 400 || status == 422) {
        feedback = 'Check your message and preferred move-in date.';
        return;
      }
      if (status == 403 || status == 404) {
        feedback =
            'Request declined. Refresh the property and check availability.';
        return;
      }
      feedback =
          'Submission unconfirmed. Check My Inquiries before trying again.';
      await check();
      if (mounted && pending) widget.onSent();
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Rental inquiry', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('An inquiry does not reserve a room or create a payment.'),
      const SizedBox(height: 16),
      if (feedback.isNotEmpty)
        Semantics(liveRegion: true, child: Text(feedback)),
      if (checking)
        const LinearProgressIndicator()
      else if (pending) ...[
        const ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.schedule),
          title: Text('Inquiry pending'),
          subtitle: Text('The owner can review your request.'),
        ),
        OutlinedButton(
          onPressed: widget.inbox,
          child: const Text('View my inquiries'),
        ),
      ] else if (!widget.available)
        const Text('No rooms available right now.')
      else if (!verified) ...[
        const Text('Could not check pending inquiries.'),
        TextButton(onPressed: check, child: const Text('Check again')),
      ] else ...[
        TextField(
          controller: message,
          enabled: !sending,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Message (optional)',
            alignLabelWithHint: true,
            helperText: 'Keep sensitive account details private.',
            helperMaxLines: 2,
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          enabled: !sending,
          title: const Text('Preferred move-in date'),
          subtitle: Text(moveIn == null ? 'Optional' : date(moveIn)),
          leading: const Icon(Icons.calendar_today_outlined),
          trailing: moveIn == null
              ? null
              : IconButton(
                  tooltip: 'Clear date',
                  onPressed: sending
                      ? null
                      : () => setState(() => moveIn = null),
                  icon: const Icon(Icons.close),
                ),
          onTap: () async {
            final first = today;
            final selected = await showDatePicker(
              context: context,
              firstDate: first,
              lastDate: DateTime(9999, 12, 31),
              initialDate: moveIn != null && !moveIn!.isBefore(first)
                  ? moveIn
                  : first,
            );
            if (mounted && selected != null) setState(() => moveIn = selected);
          },
        ),
        FilledButton.icon(
          onPressed: sending ? null : send,
          icon: const Icon(Icons.send_outlined),
          label: Text(sending ? 'Sending…' : 'Send inquiry'),
        ),
      ],
      const SizedBox(height: 24),
    ],
  );
}
