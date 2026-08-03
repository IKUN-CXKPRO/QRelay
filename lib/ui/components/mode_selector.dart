import 'package:flutter/material.dart';

enum QrxTransferMode { send, receive }

class QrxModeSelector extends StatelessWidget {
  const QrxModeSelector({
    required this.value,
    required this.onChanged,
    super.key,
    this.sendLabel = 'Send',
    this.receiveLabel = 'Receive',
    this.enabled = true,
    this.expanded = true,
  });

  final QrxTransferMode value;
  final ValueChanged<QrxTransferMode> onChanged;
  final String sendLabel;
  final String receiveLabel;
  final bool enabled;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$sendLabel / $receiveLabel',
      child: SegmentedButton<QrxTransferMode>(
        style: const ButtonStyle(
          shape: WidgetStatePropertyAll(StadiumBorder()),
        ),
        showSelectedIcon: false,
        expandedInsets: expanded ? EdgeInsets.zero : null,
        segments: [
          ButtonSegment(
            value: QrxTransferMode.send,
            icon: const Icon(Icons.upload_rounded, size: 18),
            label: Text(sendLabel, overflow: TextOverflow.ellipsis),
          ),
          ButtonSegment(
            value: QrxTransferMode.receive,
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
            label: Text(receiveLabel, overflow: TextOverflow.ellipsis),
          ),
        ],
        selected: {value},
        onSelectionChanged: enabled
            ? (selection) {
                if (selection.isNotEmpty) onChanged(selection.first);
              }
            : null,
      ),
    );
  }
}
