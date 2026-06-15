import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/models/stamp.dart';
import 'package:pdf_pro/models/tool_mode.dart';
import 'package:pdf_pro/services/remove_bg_service.dart';

class StampPickerDialog extends ConsumerStatefulWidget {
  const StampPickerDialog({super.key, required this.ref});

  final WidgetRef ref;

  @override
  ConsumerState<StampPickerDialog> createState() => _StampPickerDialogState();
}

class _StampPickerDialogState extends ConsumerState<StampPickerDialog> {
  late final StampService _stampService;
  StampCategory _category = StampCategory.dynamic;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _stampService = StampService(ref.read(settingsServiceProvider));
    _loadStamps();
  }

  Future<void> _loadStamps() async {
    await _stampService.loadCustomStamps();
    if (mounted) setState(() => _loaded = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const AlertDialog(
        content: SizedBox(
          width: 200,
          height: 100,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final stamps = _stampService.stampsForCategory(_category);

    return AlertDialog(
      title: const Text('Stamp Library'),
      content: SizedBox(
        width: 400,
        height: 400,
        child: Column(
          children: [
            SegmentedButton<StampCategory>(
              segments: const [
                ButtonSegment(
                  value: StampCategory.dynamic,
                  label: Text('Dynamic'),
                ),
                ButtonSegment(
                  value: StampCategory.signHere,
                  label: Text('Sign Here'),
                ),
                ButtonSegment(
                  value: StampCategory.business,
                  label: Text('Business'),
                ),
                ButtonSegment(
                  value: StampCategory.custom,
                  label: Text('Custom'),
                ),
              ],
              selected: {_category},
              onSelectionChanged: (s) => setState(() => _category = s.first),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 2.5,
                ),
                itemCount: stamps.length,
                itemBuilder: (context, index) {
                  final stamp = stamps[index];
                  return InkWell(
                    onTap: () {
                      widget.ref.read(selectedStampProvider.notifier).state =
                          stamp.id;
                      widget.ref.read(toolModeProvider.notifier).state =
                          ToolMode.stamp;
                      Navigator.pop(context);
                    },
                    child: Container(
                      margin: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        border: Border.all(color: Color(stamp.color)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Center(
                        child: Text(
                          stamp.label,
                          style: TextStyle(
                            color: Color(stamp.color),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
