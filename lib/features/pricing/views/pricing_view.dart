import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/themes/app_colors.dart';
import '../../../core/responsive/page_content.dart';
import '../data/pricing_models.dart';
import '../data/pricing_repository.dart';

/// Read-only SaaS pricing from `GET /v1/public/pricing` (stub until BE ships).
class PricingView extends StatefulWidget {
  const PricingView({super.key});

  @override
  State<PricingView> createState() => _PricingViewState();
}

class _PricingViewState extends State<PricingView> {
  PricingSchema _schema = PricingSchema.stub;
  var _loading = true;
  var _servedStub = true;
  final _workersCtrl = TextEditingController(text: '5');
  final _housesCtrl = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _workersCtrl.dispose();
    _housesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = PricingRepository.ensureRegistered();
    final schema = await repo.load();
    if (!mounted) return;
    setState(() {
      _schema = schema;
      _servedStub = repo.servedStub;
      _loading = false;
    });
  }

  int get _workers => int.tryParse(_workersCtrl.text.trim()) ?? 0;
  int get _houses => int.tryParse(_housesCtrl.text.trim()) ?? 0;

  int get _estimate =>
      _schema.estimateMonthlyAud(workers: _workers, houses: _houses);

  @override
  Widget build(BuildContext context) {
    final schema = _schema;
    final copy = schema.copy;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Pricing')),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PageContent(
                    width: PageContentWidth.narrow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_servedStub)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              'Showing local pricing preview — live rates load '
                              'from the API when available.',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        Card(
                          color: AppColors.surface,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  copy.planTitle,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        color: AppColors.textDark,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  copy.priceHeadline,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(color: AppColors.brand),
                                ),
                                if (schema.trialDays > 0) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    '${schema.trialDays}-day trial · '
                                    '${schema.currency} ${schema.tax == 'ex_gst' ? 'ex GST' : schema.tax}',
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Billing rules',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        for (final rule in copy.billingRules) ...[
                          _BulletLine(rule),
                          const SizedBox(height: 6),
                        ],
                        if (copy.volumeNote.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            copy.volumeNote,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                        if (copy.notes.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Text(
                            'Notes',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final note in copy.notes)
                                Chip(
                                  label: Text(note),
                                  backgroundColor: AppColors.brandSoft,
                                  side: BorderSide.none,
                                  labelStyle: const TextStyle(
                                    color: AppColors.textDark,
                                    fontSize: 12,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 28),
                        Text(
                          'Estimate',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Rough monthly total from the same formula (AUD ex GST). '
                          'Not a quote or checkout.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _workersCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Active support workers (W)',
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _housesCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'SIL/SDA houses (H)',
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'About \$$_estimate / month ex GST',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: AppColors.brand,
                                  fontWeight: FontWeight.w600,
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
}

class _BulletLine extends StatelessWidget {
  const _BulletLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('•  ', style: TextStyle(color: AppColors.textDark)),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.textDark, height: 1.35),
          ),
        ),
      ],
    );
  }
}
