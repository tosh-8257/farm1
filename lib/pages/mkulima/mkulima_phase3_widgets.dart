import 'package:flutter/material.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';

const _gold = Color(0xFFD4AF37);
const _goldLight = Color(0xFFE8D5A6);

/// Prominent curved-glass Call Mkulima button placed beside the chat composer.
class MkulimaCallButton extends StatelessWidget {
  const MkulimaCallButton({
    super.key,
    required this.onPressed,
    this.compact = false,
  });

  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Call Mkulima (Real-Time Voice)',
      child: InkWell(
        key: const Key('mkulima_call_button'),
        borderRadius: BorderRadius.circular(22),
        onTap: onPressed,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 14,
            vertical: 11,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_goldLight, _gold],
            ),
            boxShadow: [
              BoxShadow(
                color: _gold.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.call_rounded,
                size: 18,
                color: FarmGlass.obsidian,
              ),
              if (!compact) ...[
                const SizedBox(width: 6),
                const Text(
                  'Call',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: FarmGlass.obsidian,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Distinct Live Web & X Search results card — separates sourced live results
/// from Mkulima's generated explanation.
class MkulimaSearchResultsCard extends StatelessWidget {
  const MkulimaSearchResultsCard({
    super.key,
    required this.answer,
    required this.sources,
    this.mode = 'web',
    this.receiptLabel,
    this.onTapReceipt,
  });

  final String answer;
  final List<Map<String, dynamic>> sources;
  final String mode;
  final String? receiptLabel;
  final VoidCallback? onTapReceipt;

  @override
  Widget build(BuildContext context) {
    final badgeText = mode == 'x'
        ? 'Live X Search'
        : mode == 'both'
            ? 'Live Web & X Search'
            : 'Live Web Search';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: FarmGlass.panel(
        context,
        fallback: Colors.white,
        r: 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _gold.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.travel_explore_rounded,
                        size: 14, color: _gold),
                    const SizedBox(width: 5),
                    Text(
                      badgeText,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _gold,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '${sources.length} source${sources.length == 1 ? '' : 's'}',
                style: TextStyle(fontSize: 11.5, color: mutedColor(context)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Generated Summary',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: mutedColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            answer,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: fgColor(context),
            ),
          ),
          if (sources.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Text(
              'Verified Live Sources',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: mutedColor(context),
              ),
            ),
            const SizedBox(height: 8),
            for (final s in sources)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _gold.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _gold.withValues(alpha: 0.18),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: s['sourceType'] == 'x'
                                ? Colors.blueGrey.withValues(alpha: 0.25)
                                : _gold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            s['sourceType'] == 'x' ? 'X' : 'WEB',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: _gold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s['title']?.toString() ?? 'Source',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: fgColor(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if ((s['snippet']?.toString() ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        s['snippet'].toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: mutedColor(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      s['url']?.toString() ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: _gold,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (receiptLabel != null && receiptLabel!.isNotEmpty) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: onTapReceipt,
              child: Text(
                receiptLabel!,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _gold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact file attachment chip for chat & workspace.
class MkulimaFileAttachment extends StatelessWidget {
  const MkulimaFileAttachment({
    super.key,
    required this.filename,
    required this.mimeType,
    this.sizeBytes,
    this.onTap,
    this.onRemove,
  });

  final String filename;
  final String mimeType;
  final int? sizeBytes;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  String _formatSize(int? bytes) {
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final sizeLabel = _formatSize(sizeBytes);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: FarmGlass.panel(context, fallback: Colors.white, r: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.attach_file_rounded, size: 16, color: _gold),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                sizeLabel.isEmpty ? filename : '$filename ($sizeLabel)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fgColor(context),
                ),
              ),
            ),
            if (onRemove != null) ...[
              const SizedBox(width: 4),
              InkWell(
                onTap: onRemove,
                child: Icon(Icons.close_rounded,
                    size: 16, color: mutedColor(context)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Curved-glass generated image preview card.
class MkulimaImagePreview extends StatelessWidget {
  const MkulimaImagePreview({
    super.key,
    required this.generation,
    this.onTap,
  });

  final Map<String, dynamic> generation;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final prompt = generation['prompt']?.toString() ?? 'Generated image';
    final status = generation['status']?.toString() ?? 'completed';
    final url = generation['output_url']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: FarmGlass.panel(context, fallback: Colors.white, r: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 170,
              width: double.infinity,
              color: _gold.withValues(alpha: 0.08),
              child: url != null && url.startsWith('http')
                  ? Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Center(
                        child: Icon(Icons.image_outlined,
                            size: 42, color: _gold),
                      ),
                    )
                  : const Center(
                      child: Icon(Icons.image_outlined, size: 42, color: _gold),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  prompt,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: fgColor(context),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(status, filled: status == 'completed'),
            ],
          ),
        ],
      ),
    );
  }
}

/// Curved-glass generated video preview card with status & refresh.
class MkulimaVideoPreview extends StatelessWidget {
  const MkulimaVideoPreview({
    super.key,
    required this.generation,
    this.onRefreshStatus,
  });

  final Map<String, dynamic> generation;
  final VoidCallback? onRefreshStatus;

  @override
  Widget build(BuildContext context) {
    final prompt = generation['prompt']?.toString() ?? 'Generated video';
    final status = generation['status']?.toString() ?? 'processing';
    final url = generation['output_url']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: FarmGlass.panel(context, fallback: Colors.white, r: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 140,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: _gold.withValues(alpha: 0.08),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  status == 'completed'
                      ? Icons.play_circle_fill_rounded
                      : Icons.movie_creation_outlined,
                  size: 46,
                  color: _gold,
                ),
                const SizedBox(height: 6),
                Text(
                  status == 'completed' && url != null
                      ? 'Video ready'
                      : 'Status: $status',
                  style: TextStyle(fontSize: 12.5, color: mutedColor(context)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  prompt,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: fgColor(context),
                  ),
                ),
              ),
              if (onRefreshStatus != null &&
                  (status == 'queued' || status == 'processing'))
                IconButton(
                  tooltip: 'Refresh status',
                  icon: const Icon(Icons.refresh_rounded, color: _gold),
                  onPressed: onRefreshStatus,
                ),
              StatusChip(status, filled: status == 'completed'),
            ],
          ),
        ],
      ),
    );
  }
}

/// Curved-glass uploaded document preview card with Summarize / Delete actions.
class MkulimaDocumentPreview extends StatelessWidget {
  const MkulimaDocumentPreview({
    super.key,
    required this.file,
    this.onSummarize,
    this.onDelete,
  });

  final Map<String, dynamic> file;
  final VoidCallback? onSummarize;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final filename = file['filename']?.toString() ?? 'Document';
    final mime = file['mime_type']?.toString() ?? '';
    final size = (file['size_bytes'] as num?)?.toInt() ?? 0;
    final excerpt = file['extracted_text']?.toString() ?? '';
    final kb = (size / 1024).toStringAsFixed(1);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: FarmGlass.panel(context, fallback: Colors.white, r: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _gold.withValues(alpha: 0.14),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  color: _gold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      filename,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: fgColor(context),
                      ),
                    ),
                    Text(
                      '$mime · $kb KB',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: mutedColor(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete file',
                  icon: Icon(Icons.delete_outline_rounded,
                      size: 20, color: mutedColor(context)),
                  onPressed: onDelete,
                ),
            ],
          ),
          if (excerpt.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              excerpt,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: mutedColor(context),
              ),
            ),
          ],
          if (onSummarize != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onSummarize,
                icon: const Icon(Icons.auto_awesome_outlined,
                    size: 16, color: _gold),
                label: const Text(
                  'Analyze with Mkulima',
                  style: TextStyle(color: _gold, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
