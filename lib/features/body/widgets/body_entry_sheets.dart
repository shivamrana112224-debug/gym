import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../data/models/body_measurement_part.dart';
import '../../../data/repositories/body_progress_repository.dart';
import 'interactive_body_model.dart';

Future<void> showBodyPartEntrySheet({
  required BuildContext context,
  required WidgetRef ref,
  required BodyPartDefinition part,
  required List<BodyMeasurementRecord> allRecords,
  required String preferredUnit,
  BodyMeasurementRecord? editingRecord,
}) async {
  var unit = preferredUnit;
  var condition =
      editingRecord?.condition ?? (part.supportsCondition ? 'relaxed' : 'none');
  var recordedDate = editingRecord != null
      ? (DateTime.tryParse(editingRecord.recordedAt) ?? DateTime.now())
      : DateTime.now();

  final ctrl = TextEditingController(
    text: editingRecord != null
        ? (part.isPercentage || unit == 'cm'
              ? editingRecord.valueCm.toStringAsFixed(1)
              : (editingRecord.valueCm / 2.54).toStringAsFixed(1))
        : '',
  );
  final notesCtrl = TextEditingController(text: editingRecord?.notes ?? '');

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final matching = allRecords.where((r) {
          if (r.partKey != part.key) return false;
          if (part.supportsCondition && r.condition != condition) return false;
          return true;
        }).toList();
        final current = matching.isNotEmpty ? matching.first : null;
        final prev = matching.length > 1 ? matching[1] : null;
        final diff = (current != null && prev != null)
            ? current.valueCm - prev.valueCm
            : null;

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    part.fullName,
                                    style: const TextStyle(
                                      color: AppColors.primaryText,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (part.side != 'none') ...[
                                  const SizedBox(width: 8),
                                  CategoryBadge(
                                    label: part.side.toUpperCase(),
                                    color: AppColors.primaryOrange,
                                    compact: true,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              current != null
                                  ? 'Last recorded: ${formatShortDateYmd(current.dateYmd)}'
                                  : 'Not recorded yet',
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!part.isPercentage)
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'cm', label: Text('cm')),
                            ButtonSegment(value: 'in', label: Text('in')),
                          ],
                          selected: {unit},
                          onSelectionChanged: (s) {
                            final next = s.first;
                            final curVal = double.tryParse(ctrl.text.trim());
                            if (curVal != null && next != unit) {
                              final converted = next == 'in'
                                  ? curVal / 2.54
                                  : curVal * 2.54;
                              ctrl.text = converted.toStringAsFixed(1);
                            }
                            setModalState(() => unit = next);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _statPill(
                        'Current',
                        current != null
                            ? formatDisplayMeasurement(
                                current.valueCm,
                                unit,
                                isPct: part.isPercentage,
                              )
                            : '—',
                      ),
                      const SizedBox(width: 8),
                      _statPill(
                        'Previous',
                        prev != null
                            ? formatDisplayMeasurement(
                                prev.valueCm,
                                unit,
                                isPct: part.isPercentage,
                              )
                            : '—',
                      ),
                      const SizedBox(width: 8),
                      _statPill(
                        'Change',
                        diff != null
                            ? '${diff >= 0 ? '+' : ''}${formatDisplayMeasurement(diff, unit, isPct: part.isPercentage)}'
                            : '—',
                      ),
                    ],
                  ),
                  if (part.supportsCondition) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Text(
                          'Condition:',
                          style: TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 10),
                        ChoiceChip(
                          label: const Text('Relaxed'),
                          selected: condition == 'relaxed',
                          selectedColor: AppColors.primaryOrange,
                          onSelected: (_) =>
                              setModalState(() => condition = 'relaxed'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Flexed'),
                          selected: condition == 'flexed',
                          selectedColor: AppColors.primaryOrange,
                          onSelected: (_) =>
                              setModalState(() => condition = 'flexed'),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: ctrl,
                          autofocus: editingRecord == null,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d{0,2}$'),
                            ),
                          ],
                          decoration: InputDecoration(
                            labelText: part.isPercentage
                                ? 'Value (%)'
                                : 'Measurement ($unit)',
                            hintText: 'e.g. 36.5',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: recordedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(
                                const Duration(days: 1),
                              ),
                            );
                            if (picked != null) {
                              setModalState(() => recordedDate = picked);
                            }
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Date',
                            ),
                            child: Text(
                              DateFormat('MMM d').format(recordedDate),
                              style: const TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      hintText: 'Morning fasted, post-pump, etc.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.inputBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border, width: 0.75),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.straighten_rounded,
                          size: 15,
                          color: AppColors.primaryOrange,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            part.tapeGuide,
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 11.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            showPartHistorySheet(
                              context: context,
                              ref: ref,
                              part: part,
                              preferredUnit: unit,
                            );
                          },
                          icon: const Icon(Icons.timeline_rounded, size: 17),
                          label: const Text('History'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () async {
                            final parsed = double.tryParse(ctrl.text.trim());
                            if (parsed == null || parsed <= 0) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Enter a valid positive number.',
                                  ),
                                ),
                              );
                              return;
                            }
                            final valueCm = (part.isPercentage || unit == 'cm')
                                ? parsed
                                : parsed * 2.54;
                            final nowIso = DateTime.now().toIso8601String();
                            final ymd = DateFormat(
                              'yyyy-MM-dd',
                            ).format(recordedDate);
                            final timePart = nowIso.substring(10);

                            await ref
                                .read(bodyProgressRepositoryProvider)
                                .saveMeasurementRecord(
                                  BodyMeasurementRecord(
                                    id: editingRecord?.id,
                                    sessionId: editingRecord?.sessionId,
                                    partKey: part.key,
                                    side: part.side,
                                    valueCm: valueCm,
                                    condition: condition,
                                    recordedAt: '$ymd$timePart',
                                    notes: notesCtrl.text,
                                    createdAt:
                                        editingRecord?.createdAt ?? nowIso,
                                    updatedAt: nowIso,
                                  ),
                                );
                            ref.read(bodyDataVersionProvider.notifier).state++;
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: Text(
                            editingRecord != null ? 'Update' : 'Save',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Widget _statPill(String label, String value) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.inputBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border, width: 0.75),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.mutedText, fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> showPartHistorySheet({
  required BuildContext context,
  required WidgetRef ref,
  required BodyPartDefinition part,
  required String preferredUnit,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      builder: (_, scrollCtrl) => Consumer(
        builder: (context, ref, _) {
          final recordsAsync = ref.watch(bodyMeasurementRecordsProvider);
          final records = (recordsAsync.valueOrNull ?? [])
              .where((r) => r.partKey == part.key)
              .toList();
          final chartPoints = records.reversed.toList();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${part.fullName} History',
                          style: const TextStyle(
                            color: AppColors.primaryText,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          showBodyPartEntrySheet(
                            context: context,
                            ref: ref,
                            part: part,
                            allRecords: recordsAsync.valueOrNull ?? [],
                            preferredUnit: preferredUnit,
                          );
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (chartPoints.length >= 2) ...[
                    SizedBox(
                      height: 150,
                      child: LineChart(
                        LineChartData(
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            getDrawingHorizontalLine: (_) => const FlLine(
                              color: AppColors.border,
                              strokeWidth: 0.7,
                            ),
                          ),
                          titlesData: const FlTitlesData(
                            topTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          lineBarsData: [
                            LineChartBarData(
                              isCurved: true,
                              color: AppColors.primaryOrange,
                              barWidth: 2.5,
                              spots: List.generate(chartPoints.length, (i) {
                                final raw = chartPoints[i].valueCm;
                                final y =
                                    (part.isPercentage || preferredUnit == 'cm')
                                    ? raw
                                    : raw / 2.54;
                                return FlSpot(i.toDouble(), y);
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Expanded(
                    child: records.isEmpty
                        ? const Center(
                            child: Text(
                              'No measurements logged yet.',
                              style: TextStyle(color: AppColors.secondaryText),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: records.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final r = records[i];
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.inputBackground,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.border,
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            formatDisplayMeasurement(
                                              r.valueCm,
                                              preferredUnit,
                                              isPct: part.isPercentage,
                                            ),
                                            style: const TextStyle(
                                              color: AppColors.primaryText,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          Text(
                                            '${formatShortDateYmd(r.dateYmd)}${r.condition != 'none' ? ' · ${r.condition}' : ''}${r.notes.isNotEmpty ? ' · ${r.notes}' : ''}',
                                            style: const TextStyle(
                                              color: AppColors.secondaryText,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: AppColors.secondaryText,
                                      ),
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        showBodyPartEntrySheet(
                                          context: context,
                                          ref: ref,
                                          part: part,
                                          allRecords:
                                              recordsAsync.valueOrNull ?? [],
                                          preferredUnit: preferredUnit,
                                          editingRecord: r,
                                        );
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                        color: AppColors.error,
                                      ),
                                      onPressed: () async {
                                        await ref
                                            .read(
                                              bodyProgressRepositoryProvider,
                                            )
                                            .deleteMeasurementRecord(r.id!);
                                        ref
                                            .read(
                                              bodyDataVersionProvider.notifier,
                                            )
                                            .state++;
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

Future<void> showRecordAllMeasurementsSheet({
  required BuildContext context,
  required WidgetRef ref,
  required String preferredUnit,
}) async {
  final controllers = <String, TextEditingController>{
    for (final p in BodyPartsCatalog.all) p.key: TextEditingController(),
  };
  final notesCtrl = TextEditingController();
  var unit = preferredUnit;
  var bicepsCondition = 'relaxed';
  var date = DateTime.now();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.94,
      builder: (_, scrollCtrl) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Record All Measurements',
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'cm', label: Text('cm')),
                        ButtonSegment(value: 'in', label: Text('in')),
                      ],
                      selected: {unit},
                      onSelectionChanged: (s) =>
                          setModalState(() => unit = s.first),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: date,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                        );
                        if (picked != null) setModalState(() => date = picked);
                      },
                      icon: const Icon(Icons.calendar_today_outlined, size: 15),
                      label: Text(DateFormat('MMM d, yyyy').format(date)),
                    ),
                    const Spacer(),
                    ChoiceChip(
                      label: const Text('Relaxed'),
                      selected: bicepsCondition == 'relaxed',
                      selectedColor: AppColors.primaryOrange,
                      onSelected: (_) =>
                          setModalState(() => bicepsCondition = 'relaxed'),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('Flexed'),
                      selected: bicepsCondition == 'flexed',
                      selectedColor: AppColors.primaryOrange,
                      onSelected: (_) =>
                          setModalState(() => bicepsCondition = 'flexed'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: ListView(
                    controller: scrollCtrl,
                    children: [
                      for (final group in BodyPartGroup.values) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 6),
                          child: Text(
                            group.label,
                            style: const TextStyle(
                              color: AppColors.primaryOrange,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        ...BodyPartsCatalog.all
                            .where((p) => p.group == group)
                            .map(
                              (p) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TextField(
                                  controller: controllers[p.key],
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: p.isPercentage
                                        ? '${p.fullName} (%)'
                                        : '${p.fullName} ($unit)',
                                    hintText: 'Optional',
                                  ),
                                ),
                              ),
                            ),
                      ],
                      const SizedBox(height: 6),
                      TextField(
                        controller: notesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Session Notes (optional)',
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      final nowIso = DateTime.now().toIso8601String();
                      final ymd = DateFormat('yyyy-MM-dd').format(date);
                      final recordedAt = '$ymd${nowIso.substring(10)}';
                      final batch = <BodyMeasurementRecord>[];

                      for (final p in BodyPartsCatalog.all) {
                        final raw = double.tryParse(
                          controllers[p.key]!.text.trim(),
                        );
                        if (raw != null && raw > 0) {
                          final cm = (p.isPercentage || unit == 'cm')
                              ? raw
                              : raw * 2.54;
                          batch.add(
                            BodyMeasurementRecord(
                              partKey: p.key,
                              side: p.side,
                              valueCm: cm,
                              condition: p.supportsCondition
                                  ? bicepsCondition
                                  : 'none',
                              recordedAt: recordedAt,
                              notes: notesCtrl.text,
                              createdAt: nowIso,
                              updatedAt: nowIso,
                            ),
                          );
                        }
                      }

                      if (batch.isEmpty) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text('Enter at least one measurement.'),
                          ),
                        );
                        return;
                      }

                      await ref
                          .read(bodyProgressRepositoryProvider)
                          .saveBatchMeasurementRecords(batch);
                      ref.read(bodyDataVersionProvider.notifier).state++;
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Save Measurements'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> showLogBodyWeightSheet({
  required BuildContext context,
  required WidgetRef ref,
  required List<BodyWeightLog> weightLogs,
  required String preferredWeightUnit,
  BodyWeightLog? editingLog,
}) async {
  var unit = preferredWeightUnit;
  var date = editingLog != null
      ? (DateTime.tryParse(editingLog.logDate) ?? DateTime.now())
      : DateTime.now();

  final ctrl = TextEditingController(
    text: editingLog != null
        ? (unit == 'lbs'
              ? (editingLog.weightKg * 2.20462262).toStringAsFixed(1)
              : editingLog.weightKg.toStringAsFixed(2))
        : '',
  );
  final notesCtrl = TextEditingController(text: editingLog?.notes ?? '');

  final currentKg = weightLogs.isNotEmpty ? weightLogs.first.weightKg : null;
  final prevKg = weightLogs.length > 1 ? weightLogs[1].weightKg : null;
  final diffKg = (currentKg != null && prevKg != null)
      ? currentKg - prevKg
      : null;

  String fmtW(double? kg, String u) {
    if (kg == null) return '—';
    final v = u == 'lbs' ? kg * 2.20462262 : kg;
    return '${v.toStringAsFixed(2)} $u';
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Log Body Weight',
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'kg', label: Text('kg')),
                        ButtonSegment(value: 'lbs', label: Text('lbs')),
                      ],
                      selected: {unit},
                      onSelectionChanged: (s) {
                        final next = s.first;
                        final curVal = double.tryParse(ctrl.text.trim());
                        if (curVal != null && next != unit) {
                          final converted = next == 'lbs'
                              ? curVal * 2.20462262
                              : curVal / 2.20462262;
                          ctrl.text = converted.toStringAsFixed(2);
                        }
                        setModalState(() => unit = next);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _statPill('Current', fmtW(currentKg, unit)),
                    const SizedBox(width: 8),
                    _statPill('Previous', fmtW(prevKg, unit)),
                    const SizedBox(width: 8),
                    _statPill(
                      'Change',
                      diffKg != null
                          ? '${diffKg >= 0 ? '+' : ''}${fmtW(diffKg, unit)}'
                          : '—',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: ctrl,
                        autofocus: editingLog == null,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Weight ($unit)',
                          hintText: unit == 'kg' ? 'e.g. 72.50' : 'e.g. 159.8',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: date,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(
                              const Duration(days: 1),
                            ),
                          );
                          if (picked != null) {
                            setModalState(() => date = picked);
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Date'),
                          child: Text(
                            DateFormat('MMM d').format(date),
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    hintText: 'Morning fasted weight, post-workout, etc.',
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      final val = double.tryParse(ctrl.text.trim());
                      if (val == null || val <= 0) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text('Enter a valid positive weight.'),
                          ),
                        );
                        return;
                      }
                      final kg = unit == 'lbs' ? val / 2.20462262 : val;
                      final nowIso = DateTime.now().toIso8601String();
                      final repo = ref.read(bodyProgressRepositoryProvider);
                      await repo.saveWeightLog(
                        BodyWeightLog(
                          id: editingLog?.id,
                          logDate: DateFormat('yyyy-MM-dd').format(date),
                          weightKg: kg,
                          notes: notesCtrl.text,
                          createdAt: editingLog?.createdAt ?? nowIso,
                          updatedAt: nowIso,
                        ),
                      );
                      await repo.saveBodySetting('body_weight_unit', unit);
                      ref.read(bodyDataVersionProvider.notifier).state++;
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Save Weight'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> showHeightAndTargetSheet({
  required BuildContext context,
  required WidgetRef ref,
  required String currentHeightCm,
  required String currentTargetKg,
}) async {
  final heightCtrl = TextEditingController(text: currentHeightCm);
  final targetCtrl = TextEditingController(text: currentTargetKg);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Height & Weight Goal',
              style: TextStyle(
                color: AppColors.primaryText,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Height is used with recorded body weight to calculate BMI automatically.',
              style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: heightCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Height (cm)',
                hintText: 'e.g. 175',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: targetCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Target Body Weight (kg, optional)',
                hintText: 'e.g. 72.5',
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () async {
                  final repo = ref.read(bodyProgressRepositoryProvider);
                  final h = double.tryParse(heightCtrl.text.trim());
                  final t = double.tryParse(targetCtrl.text.trim());
                  await repo.saveBodySetting(
                    'user_height_cm',
                    (h != null && h > 0) ? h.toStringAsFixed(1) : '',
                  );
                  await repo.saveBodySetting(
                    'target_weight_kg',
                    (t != null && t > 0) ? t.toStringAsFixed(1) : '',
                  );
                  ref.read(bodyDataVersionProvider.notifier).state++;
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
