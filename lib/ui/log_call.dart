import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../models/call_record.dart';
import '../theme/app_theme.dart';
import 'widgets.dart';

/// Opens the quick logger as a dialog (desktop) or full-height sheet (mobile).
Future<void> showLogCall(BuildContext context, {CallRecord? existing}) {
  final wide = MediaQuery.sizeOf(context).width > 720;
  final form = LogCallForm(existing: existing, onDone: () => Navigator.of(context).pop());
  if (wide) {
    return showDialog(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 820),
          child: form,
        ),
      ),
    );
  }
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(heightFactor: .95, child: form),
  );
}

class LogCallForm extends StatefulWidget {
  const LogCallForm({super.key, this.existing, this.onDone});
  final CallRecord? existing;
  final VoidCallback? onDone;

  @override
  State<LogCallForm> createState() => _LogCallFormState();
}

class _LogCallFormState extends State<LogCallForm> {
  late DateTime time;
  double duration = 8;
  CallCategory category = CallCategory.general;
  bool opportunity = false, offer = false, sale = false, resolved = true;
  bool noSaleRight = false;
  int confidence = 3, communication = 3;
  bool? needs, benefits, objections;
  DeclineReason? reason;
  final areas = <SkillArea>{};
  final wentWell = TextEditingController();
  final improve = TextEditingController();
  bool showUpsell = false, showNotes = false;
  final budget = TextEditingController();
  final original = TextEditingController();
  final recommended = TextEditingController();
  final benefit = TextEditingController();
  int transactions = 0;
  bool mobileSale = false, tvSale = false, recontractEligible = false, recontracted = false;
  final prevBill = TextEditingController();
  final newBill = TextEditingController();

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    time = e?.timestamp ?? DateTime.now();
    if (e != null) {
      duration = e.durationMinutes;
      category = e.category;
      opportunity = e.opportunity;
      offer = e.offerMade;
      sale = e.saleCompleted;
      resolved = e.issueResolved;
      noSaleRight = e.noSaleWasRight;
      confidence = e.confidence;
      communication = e.communication;
      needs = e.identifiedNeeds;
      benefits = e.explainedBenefits;
      objections = e.attemptedObjections;
      reason = e.declineReason;
      areas.addAll(e.improvementAreas);
      wentWell.text = e.wentWell;
      improve.text = e.improveNext;
      showNotes = e.wentWell.isNotEmpty || e.improveNext.isNotEmpty;
      transactions = e.transactions;
      mobileSale = e.mobileSale;
      tvSale = e.tvSale;
      recontractEligible = e.recontractEligible;
      recontracted = e.recontracted;
      prevBill.text = e.previousMonthly?.toString() ?? '';
      newBill.text = e.newMonthly?.toString() ?? '';
      final u = e.upsell;
      if (u != null && !u.isEmpty) {
        showUpsell = true;
        budget.text = u.budget?.toString() ?? '';
        original.text = u.originalPrice?.toString() ?? '';
        recommended.text = u.recommendedPrice?.toString() ?? '';
        benefit.text = u.benefit ?? '';
      }
    }
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.replaceAll('£', '').trim());

  void _save() {
    final store = StoreScope.of(context);
    final up = UpsellDetails(
      budget: _num(budget),
      originalPrice: _num(original),
      recommendedPrice: _num(recommended),
      benefit: benefit.text.trim().isEmpty ? null : benefit.text.trim(),
      explainedValue: benefits,
      accepted: offer ? sale : null,
    );
    // Any product sold counts as a completed sale.
    final sold = opportunity && offer && sale || mobileSale || tvSale || (recontractEligible && recontracted);
    final anySale = sold;
    final rec = CallRecord(
      id: widget.existing?.id ?? 'c${DateTime.now().microsecondsSinceEpoch}',
      timestamp: time,
      durationMinutes: duration,
      category: category,
      opportunity: opportunity || anySale,
      offerMade: (opportunity && offer) || anySale,
      saleCompleted: anySale,
      issueResolved: resolved,
      confidence: confidence,
      communication: communication,
      identifiedNeeds: opportunity ? needs : null,
      explainedBenefits: offer ? benefits : null,
      attemptedObjections: offer && !sale ? objections : (offer ? objections : null),
      noSaleWasRight: opportunity && !sale && noSaleRight,
      declineReason: offer && !sale ? reason : null,
      improvementAreas: areas.toList(),
      wentWell: wentWell.text.trim(),
      improveNext: improve.text.trim(),
      upsell: showUpsell && !up.isEmpty ? up : null,
      transactions: transactions,
      mobileSale: sold && mobileSale,
      tvSale: sold && tvSale,
      recontractEligible: recontractEligible,
      recontracted: recontractEligible && recontracted,
      previousMonthly: recontractEligible && recontracted ? _num(prevBill) : null,
      newMonthly: recontractEligible && recontracted ? _num(newBill) : null,
    );
    store.upsert(rec);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(widget.existing == null ? 'Call logged' : 'Call updated'),
        duration: const Duration(seconds: 2)));
    if (widget.onDone != null) {
      widget.onDone!();
    } else {
      _reset();
    }
  }

  void _reset() => setState(() {
        time = DateTime.now();
        opportunity = offer = sale = noSaleRight = false;
        resolved = true;
        confidence = communication = 3;
        needs = benefits = objections = null;
        reason = null;
        areas.clear();
        transactions = 0;
        mobileSale = tvSale = recontractEligible = recontracted = false;
        for (final c in [wentWell, improve, budget, original, recommended, benefit, prevBill, newBill]) {
          c.clear();
        }
        showUpsell = showNotes = false;
      });

  Future<void> _pickTime() async {
    final d = await showDatePicker(
        context: context, initialDate: time, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(time));
    setState(() => time = DateTime(d.year, d.month, d.day, t?.hour ?? time.hour, t?.minute ?? time.minute));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.surfaces;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.enter, control: true): _save,
                 const SingleActivator(LogicalKeyboardKey.enter, meta: true): _save},
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.add_call, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(widget.existing == null ? 'Log a call' : 'Edit call', style: context.text.titleLarge),
            ),
            TextButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule, size: 16),
              label: Text(DateFormat('d MMM, HH:mm').format(time)),
            ),
            if (widget.onDone != null)
              IconButton(onPressed: widget.onDone, icon: const Icon(Icons.close)),
          ]),
        ),
        const Divider(),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 16, 24, 24), children: [
            _label('Call duration'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final m in [2.0, 5.0, 8.0, 12.0, 15.0, 20.0, 30.0])
                ChoiceChip(
                  label: Text('${m.toStringAsFixed(0)}${m == 30 ? '+' : ''} min'),
                  selected: duration == m,
                  onSelected: (_) => setState(() => duration = m),
                ),
            ]),
            _label('Call type'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in CallCategory.values)
                ChoiceChip(
                  avatar: Icon(c.icon, size: 15),
                  label: Text(c.label),
                  selected: category == c,
                  onSelected: (_) => setState(() => category = c),
                ),
            ]),
            _label('Transactions on this call'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final n in [0, 1, 2, 3, 4])
                ChoiceChip(
                  label: Text(n == 4 ? '4+' : '$n'),
                  selected: transactions == n,
                  onSelected: (_) => setState(() => transactions = n),
                ),
            ]),
            _label('Products sold'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              FilterChip(
                avatar: const Icon(Icons.smartphone_rounded, size: 15),
                label: const Text('Mobile'),
                selected: mobileSale,
                onSelected: (v) => setState(() => mobileSale = v),
              ),
              FilterChip(
                avatar: const Icon(Icons.tv_rounded, size: 15),
                label: const Text('TV'),
                selected: tvSale,
                onSelected: (v) => setState(() => tvSale = v),
              ),
            ]),
            const SizedBox(height: 8),
            _yesNo('Customer eligible to recontract?', recontractEligible,
                (v) => setState(() => recontractEligible = v)),
            if (recontractEligible) ...[
              _yesNo('Recontracted?', recontracted, (v) => setState(() => recontracted = v)),
              if (recontracted) _enrichFields(),
            ],
            _yesNo('Customer\'s issue resolved?', resolved, (v) => setState(() => resolved = v)),
            _yesNo('Suitable sales opportunity?', opportunity, (v) => setState(() => opportunity = v)),
            if (opportunity) ...[
              _triState('Identified the customer\'s needs?', needs, (v) => setState(() => needs = v)),
              _yesNo('Made an offer?', offer, (v) => setState(() => offer = v)),
              if (!offer)
                _yesNo('Not offering was right for the customer?', noSaleRight,
                    (v) => setState(() => noSaleRight = v)),
              if (offer) ...[
                _triState('Explained the benefits clearly?', benefits, (v) => setState(() => benefits = v)),
                _yesNo('Sale completed?', sale, (v) => setState(() => sale = v)),
                _triState('Attempted to overcome objections?', objections, (v) => setState(() => objections = v)),
                if (!sale) ...[
                  _label('Why did they decline?'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final r in DeclineReason.values)
                      ChoiceChip(
                        label: Text(r.label),
                        selected: reason == r,
                        onSelected: (sel) => setState(() => reason = sel ? r : null),
                      ),
                  ]),
                  _yesNo('Not selling was the right outcome for them?', noSaleRight,
                      (v) => setState(() => noSaleRight = v)),
                ],
              ],
            ],
            _label('How confident did you feel?'),
            _rating(confidence, (v) => setState(() => confidence = v), 'Not confident', 'Very confident'),
            _label('How effectively did you communicate?'),
            _rating(communication, (v) => setState(() => communication = v), 'Poorly', 'Very well'),
            _label('What could you improve?'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final a in SkillArea.values)
                FilterChip(
                  avatar: Icon(a.icon, size: 15),
                  label: Text(a.label),
                  selected: areas.contains(a),
                  onSelected: (sel) => setState(() => sel ? areas.add(a) : areas.remove(a)),
                ),
            ]),
            const SizedBox(height: 12),
            if (offer) _expander('Upsell details', Icons.trending_up_rounded, showUpsell,
                () => setState(() => showUpsell = !showUpsell)),
            if (offer && showUpsell) _upsellFields(),
            _expander('Reflection notes (optional)', Icons.edit_note_rounded, showNotes,
                () => setState(() => showNotes = !showNotes)),
            if (showNotes) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: AppColors.amber.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.amber.withValues(alpha: .3))),
                child: Row(children: [
                  const Icon(Icons.privacy_tip_outlined, size: 16, color: AppColors.amber),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(
                          'Never include customer names, numbers, account details or anything identifiable.',
                          style: context.text.bodySmall)),
                ]),
              ),
              TextField(controller: wentWell, maxLines: 2, decoration: const InputDecoration(hintText: 'What went well?')),
              const SizedBox(height: 8),
              TextField(controller: improve, maxLines: 2, decoration: const InputDecoration(hintText: 'What could I improve next time?')),
            ],
          ]),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: s.border))),
          child: Row(children: [
            Text('Ctrl + Enter to save', style: context.text.bodySmall),
            const Spacer(),
            FilledButton.icon(
                onPressed: _save, icon: const Icon(Icons.check, size: 18), label: const Text('Save call')),
          ]),
        ),
      ]),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(t, style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
      );

  Widget _yesNo(String label, bool value, ValueChanged<bool> onChanged) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label)),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(value: true, label: Text('Yes')),
              ButtonSegment(value: false, label: Text('No')),
            ],
            selected: {value},
            onSelectionChanged: (v) => onChanged(v.first),
          ),
        ]),
      );

  Widget _triState(String label, bool? value, ValueChanged<bool?> onChanged) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label)),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            emptySelectionAllowed: true,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(value: true, label: Text('Yes')),
              ButtonSegment(value: false, label: Text('No')),
            ],
            selected: {?value},
            onSelectionChanged: (v) => onChanged(v.isEmpty ? null : v.first),
          ),
        ]),
      );

  Widget _rating(int value, ValueChanged<int> onChanged, String low, String high) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            for (var i = 1; i <= 5; i++) ...[
              Expanded(
                child: _RatingButton(n: i, selected: value == i, onTap: () => onChanged(i)),
              ),
              if (i < 5) const SizedBox(width: 6),
            ],
          ]),
          const SizedBox(height: 4),
          Row(children: [
            Text(low, style: context.text.labelSmall),
            const Spacer(),
            Text(high, style: context.text.labelSmall),
          ]),
        ],
      );

  Widget _expander(String label, IconData icon, bool open, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Icon(icon, size: 18, color: context.colors.primary),
            const SizedBox(width: 8),
            Text(label, style: context.text.labelLarge),
            const Spacer(),
            Icon(open ? Icons.expand_less : Icons.expand_more, color: context.surfaces.muted),
          ]),
        ),
      );

  Widget _enrichFields() {
    final o = _num(prevBill), n = _num(newBill);
    final enrich = (o != null && n != null && o > 0) ? n / o * 100 : null;
    Widget field(TextEditingController c, String label) => Expanded(
          child: TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: label, prefixText: '£'),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Row(children: [
        field(prevBill, 'Previous monthly'),
        const SizedBox(width: 8),
        field(newBill, 'New monthly'),
        const SizedBox(width: 10),
        Pill(enrich == null ? 'Enrich —' : 'Enrich ${enrich.toStringAsFixed(0)}%',
            color: enrich != null && enrich >= 118 ? AppColors.emerald : AppColors.amber),
      ]),
    );
  }

  Widget _upsellFields() {
    final o = _num(original), r = _num(recommended);
    final diff = (o != null && r != null) ? r - o : null;
    Widget field(TextEditingController c, String hint) => Expanded(
          child: TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: hint, prefixText: '£'),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          field(budget, 'Budget'),
          const SizedBox(width: 8),
          field(original, 'Original'),
          const SizedBox(width: 8),
          field(recommended, 'Recommended'),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: benefit,
          decoration: const InputDecoration(hintText: 'Extra benefit offered, e.g. streaming included (illustrative)'),
        ),
        if (diff != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 8, runSpacing: 6, children: [
              Pill('${diff >= 0 ? '+' : '−'}£${diff.abs().toStringAsFixed(2)} / month'),
              Pill('£${(diff * 12).abs().toStringAsFixed(2)} / year', color: AppColors.sky),
              if (sale) Pill('+£${diff.clamp(0, 9999).toStringAsFixed(2)} monthly value', color: AppColors.violet),
            ]),
          ),
      ]),
    );
  }
}

class _RatingButton extends StatelessWidget {
  const _RatingButton({required this.n, required this.selected, required this.onTap});
  final int n;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.surfaces;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 42,
      decoration: BoxDecoration(
        gradient: selected ? AppColors.brandGradient : null,
        color: selected ? null : s.subtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: selected ? Colors.transparent : s.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Center(
            child: Text('$n',
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: selected ? Colors.white : null)),
          ),
        ),
      ),
    );
  }
}
