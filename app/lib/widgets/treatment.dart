import 'package:flutter/material.dart';

import '../api/models.dart';
import '../theme.dart';
import 'sheets.dart';
import 'ui.dart';

/// UC IPM's strawberry guidelines: where to look when our database has no prevention advice.
const ucIpmStrawberryUrl = 'https://ipm.ucanr.edu/agriculture/strawberry/';

/// How well a database treatment row is backed up (`disease_treatments.verification_status`). Unknown values are
/// shown as they are, so a new status is never hidden or relabelled by guesswork.
String verificationLabel(String status) => switch (status) {
  'unverified' => 'Not verified for this disease',
  'manufacturer_general' => "Manufacturer's general directions",
  'us_strawberry_reference' => 'US strawberry label reference',
  '' => 'Verification status not listed',
  _ => 'Verification: ${status.replaceAll('_', ' ')}',
};

/// `disease_treatments.local_registration_status`.
String registrationLabel(String status) => switch (status) {
  'not_verified' => 'Local registration not verified',
  '' => 'Registration status not listed',
  _ => 'Registration: ${status.replaceAll('_', ' ')}',
};

/// True for statuses that mean "we have not confirmed this", which get the warning colour.
bool _unconfirmed(String status) => status == 'not_verified' || status == 'unverified' || status.isEmpty;

/// The top-K list: rank, name, confidence and a bar. The highest-confidence row is marked, the selected row has a
/// green outline and drives the sections below it.
class PredictionList extends StatelessWidget {
  const PredictionList({super.key, required this.predictions, required this.selected, required this.onSelect});

  final List<Prediction> predictions;
  final int? selected;
  final void Function(int) onSelect;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, p) in predictions.indexed) ...[
        if (i > 0) const SizedBox(height: 10),
        _PredictionRow(prediction: p, rank: i + 1, isTop: i == 0, selected: i == selected, onTap: () => onSelect(i)),
      ],
    ],
  );
}

class _PredictionRow extends StatelessWidget {
  const _PredictionRow({
    required this.prediction,
    required this.rank,
    required this.isTop,
    required this.selected,
    required this.onTap,
  });

  final Prediction prediction;
  final int rank;
  final bool isTop, selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: 'Rank $rank, ${prediction.name}, ${percent(prediction.probability)}',
    excludeSemantics: true,
    child: Material(
      color: isTop ? C.chip : C.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: selected ? C.leaf : C.line, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: isTop ? C.leaf : C.lineSoft),
                    child: Text(
                      '$rank',
                      style: TextStyle(fontWeight: FontWeight.w700, color: isTop ? Colors.white : C.muted),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      prediction.name,
                      style: TextStyle(fontSize: isTop ? 17 : 15, fontWeight: isTop ? FontWeight.w800 : FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    percent(prediction.probability),
                    style: TextStyle(
                      fontSize: isTop ? 17 : 15,
                      fontWeight: FontWeight.w800,
                      color: isTop ? C.leaf : C.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: prediction.probability,
                  minHeight: 8,
                  color: isTop ? C.leaf : C.sage,
                  backgroundColor: C.lineSoft,
                ),
              ),
              if (isTop) ...[
                const SizedBox(height: 8),
                const Text('Highest confidence', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.leaf)),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// About this disease: what the database knows, and an explicit "not available" for what it does not.
class DiseaseInfo extends StatelessWidget {
  const DiseaseInfo({super.key, required this.prediction});

  final Prediction prediction;

  @override
  Widget build(BuildContext context) {
    final d = prediction.disease;
    if (d == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle('About ${prediction.name}'),
          const SizedBox(height: 12),
          const RowGroup(
            rows: [
              InfoRow(
                icon: Icons.info_outline_rounded,
                title: 'No disease record',
                subtitle: 'Our database has no record for this disease yet. Ask a licensed PCA.',
                accent: C.berry,
              ),
            ],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('About ${prediction.name}'),
        const SizedBox(height: 12),
        RowGroup(
          rows: [
            InfoRow(
              icon: Icons.coronavirus_outlined,
              title: 'Cause',
              status: d.pathogen.isEmpty ? 'Not listed' : d.pathogen,
              subtitle: d.category.isEmpty ? null : d.category,
            ),
            InfoRow(
              icon: Icons.visibility_outlined,
              title: 'Symptoms',
              status: d.symptoms.isEmpty ? 'Not available yet' : d.symptoms,
              subtitle: d.symptoms.isEmpty
                  ? 'Our database has no symptom description for this disease. Compare your plant with UC IPM photos.'
                  : null,
              onTap: d.symptoms.isEmpty ? () => openLink(ucIpmStrawberryUrl) : null,
            ),
            InfoRow(
              icon: Icons.shield_outlined,
              title: 'Prevention and field management',
              status: 'Not available yet',
              subtitle:
                  'Our database has no prevention advice for this disease. UC IPM strawberry guidelines cover '
                  'cultural and field management.',
              onTap: () => openLink(ucIpmStrawberryUrl),
            ),
          ],
        ),
      ],
    );
  }
}

/// The database's treatment candidates for the selected disease, each with its verification status.
class TreatmentSection extends StatelessWidget {
  const TreatmentSection({super.key, required this.prediction});

  final Prediction prediction;

  @override
  Widget build(BuildContext context) {
    final missing = prediction.issues.contains('product_not_found');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(
          'Treatment options',
          subtitle: 'Candidates from our database, for reference only. None is a recommendation.',
        ),
        const SizedBox(height: 14),
        if (prediction.treatments.isEmpty)
          const RowGroup(
            rows: [
              InfoRow(
                icon: Icons.info_outline_rounded,
                title: 'No treatment information available',
                subtitle: 'Our database lists no product for this disease. Ask a licensed PCA what to do.',
                accent: C.berry,
              ),
            ],
          )
        else
          for (final (i, t) in prediction.treatments.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            TreatmentCard(treatment: t),
          ],
        if (missing && prediction.treatments.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Some product details are missing from our database.',
            style: TextStyle(fontSize: 13, color: C.muted),
          ),
        ],
      ],
    );
  }
}

class TreatmentCard extends StatelessWidget {
  const TreatmentCard({super.key, required this.treatment});

  final Treatment treatment;

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
        const SizedBox(height: 2),
        Text(value.isEmpty ? 'Not available' : value, style: TextStyle(fontSize: 14, height: 1.45, color: value.isEmpty ? C.muted : C.ink)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = treatment, p = t.product;
    final notes = [t.notes, p?.notes ?? ''].where((n) => n.isNotEmpty).toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(p?.name ?? 'Product not found in database', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          if (t.role.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(t.role, style: const TextStyle(fontSize: 13, color: C.muted)),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Tag(
                verificationLabel(t.verificationStatus),
                bold: true,
                bg: _unconfirmed(t.verificationStatus) ? C.trapSoft : C.chip,
                fg: _unconfirmed(t.verificationStatus) ? C.trapSoftInk : C.leaf,
                border: null,
              ),
              Tag(
                registrationLabel(t.localRegistrationStatus),
                bold: true,
                bg: _unconfirmed(t.localRegistrationStatus) ? C.trapSoft : C.chip,
                fg: _unconfirmed(t.localRegistrationStatus) ? C.trapSoftInk : C.leaf,
                border: null,
              ),
            ],
          ),
          if (p != null) _line('Active ingredient', p.activeIngredient),
          if (p != null && p.manufacturer.isNotEmpty) _line('Manufacturer', p.manufacturer),
          _line('Application rate', t.applicationRate),
          _line('Application method', t.applicationMethod),
          for (final n in notes) _line('Note', n),
          if (t.sourceDocument.isNotEmpty) _line('Source', t.sourceDocument),
          if (p != null && (p.labelPdfUrl.isNotEmpty || p.tdsPdfUrl.isNotEmpty) || t.sourceUrl.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (p != null && p.labelPdfUrl.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => openLink(p.labelPdfUrl),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text('Product label'),
                  ),
                if (p != null && p.tdsPdfUrl.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => openLink(p.tdsPdfUrl),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text('Technical data sheet'),
                  ),
                if (t.sourceUrl.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => openLink(t.sourceUrl),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Source'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Always shown under a result: the label is the law, and a product in our database is not an approval.
class CaliforniaNotice extends StatelessWidget {
  const CaliforniaNotice({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: C.trapSoft, borderRadius: BorderRadius.circular(18)),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.gavel_outlined, size: 24, color: C.trapSoftInk),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Before you apply anything',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: C.trapSoftInk),
              ),
              SizedBox(height: 4),
              Text(
                'A product listed here is not approved for your field. In California, a pesticide must be registered '
                'with the Department of Pesticide Regulation (DPR) and applied exactly as its label says. Confirm that '
                'the label covers strawberries and this disease, and get a recommendation from a licensed PCA or your '
                'county Agricultural Commissioner.',
                style: TextStyle(fontSize: 14, height: 1.45, color: C.trapSoftInk),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
