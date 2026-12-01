import 'package:flutter/material.dart';

class MaskPicker extends StatefulWidget {
  final Map<String, List<String>> masksMap;
  final void Function(String mode, String mask) onChanged;

  const MaskPicker({
    required this.masksMap,
    required this.onChanged,
    super.key,
  });

  @override
  State<MaskPicker> createState() => _MaskPickerState();
}

class _MaskPickerState extends State<MaskPicker> {
  String? _mode;
  String? _mask;

  List<String> get _modes => widget.masksMap.keys.toList();

  List<String> get _masks =>
      _mode == null ? const [] : (widget.masksMap[_mode] ?? const []);

  @override
  void initState() {
    super.initState();
    _pickDefaults();
  }

  @override
  void didUpdateWidget(MaskPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final modeValid = _mode != null && widget.masksMap.containsKey(_mode);
    if (!modeValid && widget.masksMap.isNotEmpty) {
      _pickDefaults();
    }
  }

  void _pickDefaults() {
    if (widget.masksMap.isEmpty) {
      return;
    }
    final mode = widget.masksMap.keys.first;
    final masks = widget.masksMap[mode] ?? [];
    if (masks.isEmpty) {
      return;
    }
    _mode = mode;
    _mask = masks.first;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onChanged(_mode!, _mask!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.masksMap.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButton<String>(
          value: _mode,
          isExpanded: true,
          hint: const Text('Group'),
          items: _modes
              .map(
                (m) => DropdownMenuItem(
                  value: m,
                  child: Text(m, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (mode) {
            if (mode == null) {
              return;
            }
            final masks = widget.masksMap[mode] ?? [];
            setState(() {
              _mode = mode;
              _mask = masks.isNotEmpty ? masks.first : null;
            });
            if (_mask != null) {
              widget.onChanged(mode, _mask!);
            }
          },
        ),
        const SizedBox(height: 8),
        DropdownButton<String>(
          value: _mask,
          isExpanded: true,
          hint: const Text('Mask'),
          items: _masks
              .map(
                (m) => DropdownMenuItem(
                  value: m,
                  child: Text(m, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (mask) {
            if (mask == null || _mode == null) {
              return;
            }
            setState(() => _mask = mask);
            widget.onChanged(_mode!, mask);
          },
        ),
      ],
    );
  }
}
