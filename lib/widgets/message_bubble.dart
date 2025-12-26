import 'package:flutter/material.dart';

class MessageBubble extends StatelessWidget {
  final String text;
  final bool isMe;
  final DateTime time;

  /// Örn: "Gönderildi" / "Görüldü"
  final String? statusText;

  const MessageBubble({
    super.key,
    required this.text,
    required this.isMe,
    required this.time,
    this.statusText,
  });

  String _fmtTime(DateTime dt) {
    final d = dt.toLocal();
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final bubbleColor = isMe
        ? Theme.of(context).colorScheme.primaryContainer
        : Theme.of(context).colorScheme.surfaceVariant;

    final textColor = Theme.of(context).colorScheme.onSurface;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment:
                isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  text,
                  style: TextStyle(color: textColor),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _fmtTime(time),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  if (isMe && statusText != null) ...[
                    const SizedBox(width: 8),
                    Text(
  statusText!,
  style: Theme.of(context)
      .textTheme
      .labelSmall
      ?.copyWith(color: Colors.grey),
),

                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
