import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../domain/crm_performance_models.dart';
import '../../widgets/team_kit.dart';

/// One question card on the one-on-one and skill-test marking screens
/// (team_app #162, #164): the level and topic chips, the question, the
/// expected answer collapsed, the four marks 0 / ½ / 1 / SKIP and a remark.
/// It never shows a percentage or a total.
class CrmEvalCard extends StatefulWidget {
  const CrmEvalCard({
    super.key,
    required this.item,
    required this.onMark,
    this.onRedraw,
  });

  final CrmEvalItem item;

  /// A score of 0, 0.5 or 1, or a skip; [remark] is the card's field.
  final void Function({double? score, required bool skipped, String? remark})
      onMark;

  /// Null when this question can no longer be redrawn.
  final VoidCallback? onRedraw;

  @override
  State<CrmEvalCard> createState() => _CrmEvalCardState();
}

class _CrmEvalCardState extends State<CrmEvalCard> {
  late final TextEditingController _remark =
      TextEditingController(text: widget.item.remark ?? '');

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  void _mark({double? score, required bool skipped}) {
    widget.onMark(
      score: score,
      skipped: skipped,
      remark: _remark.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final item = widget.item;
    final marked = item.marked;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: RvmSpacing.xs,
            runSpacing: RvmSpacing.xs,
            children: [
              if (item.level != null)
                TeamPill(label: 'Level ${item.level}', dense: true),
              if (item.topic != null)
                TeamPill(label: item.topic!, tone: TeamPillTone.info, dense: true),
              TeamPill(label: 'Q${item.qNo}', dense: true),
              if (marked)
                TeamPill(
                  label: item.skipped ? 'Skipped' : 'Marked',
                  tone: TeamPillTone.neutral,
                  dense: true,
                ),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(item.question,
              style: RvmType.body.copyWith(
                  fontWeight: FontWeight.w700, color: p.text)),
          if (item.expected != null) ...[
            const SizedBox(height: RvmSpacing.xs),
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: RvmSpacing.sm),
                title: Text('Expected answer',
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(item.expected!,
                        style: RvmType.bodySm.copyWith(color: p.text)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: RvmSpacing.xs),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              _markButton('0', selected: item.score == 0 && !item.skipped,
                  onTap: () => _mark(score: 0, skipped: false)),
              _markButton('½', selected: item.score == 0.5 && !item.skipped,
                  onTap: () => _mark(score: 0.5, skipped: false)),
              _markButton('1', selected: item.score == 1 && !item.skipped,
                  onTap: () => _mark(score: 1, skipped: false)),
              _markButton('SKIP', selected: item.skipped,
                  onTap: () => _mark(skipped: true)),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          TextField(
            controller: _remark,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'Remark (optional)'),
          ),
          if (widget.onRedraw != null && !item.marked)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: widget.onRedraw,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Redraw'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _markButton(String label,
      {required bool selected, required VoidCallback onTap}) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      child: SizedBox(
        height: 40,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            backgroundColor: selected ? p.primaryTint : null,
            side: BorderSide(color: selected ? p.primary : p.border),
            padding: const EdgeInsets.symmetric(horizontal: RvmSpacing.md),
            textStyle: RvmType.buttonSm,
          ),
          child: Text(label,
              style: RvmType.buttonSm.copyWith(
                  color: selected ? p.text : p.text)),
        ),
      ),
    );
  }
}
