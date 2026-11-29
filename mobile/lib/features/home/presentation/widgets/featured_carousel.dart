import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/models/product.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../discover/presentation/shop_actions.dart';

/// "Pick of the week" carousel: the product card slides on its own every few
/// seconds (endless loop), pauses while the user touches it, and the product
/// image spins slightly as it leaves. A PageView + a periodic Timer.
class FeaturedCarousel extends StatefulWidget {
  const FeaturedCarousel({
    super.key,
    required this.products,
    this.interval = const Duration(seconds: 4),
  });

  final List<ProductSummary> products;
  final Duration interval;

  @override
  State<FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<FeaturedCarousel> {
  // start far from 0 so the user can also swipe backwards in an endless loop
  late final PageController _controller = PageController(
    initialPage: widget.products.length * 1000,
  );
  final ValueNotifier<int> _index = ValueNotifier<int>(0);
  Timer? _timer;
  bool _paused = false;

  int get _count => widget.products.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  void _start() {
    _timer?.cancel();
    if (_count < 2 || context.reduceMotion) return;
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted || _paused || !_controller.hasClients) return;
      if (!TickerMode.of(context)) return; // screen is covered by another page
      _controller.nextPage(
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _hold() => _paused = true;

  void _release() {
    _paused = false;
    _start(); // restart the countdown so it doesn't slide right after a swipe
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _index.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);

    return Semantics(
      container: true,
      label: 'Featured products',
      child: SizedBox(
        height: 314 * scale,
        child: Listener(
          onPointerDown: (_) => _hold(),
          onPointerUp: (_) => _release(),
          onPointerCancel: (_) => _release(),
          child: PageView.builder(
            controller: _controller,
            itemCount: _count > 1 ? null : 1,
            onPageChanged: (i) => _index.value = i % _count,
            itemBuilder: (context, i) => _Slide(
              product: widget.products[i % _count],
              pageIndex: i,
              controller: _controller,
              activeDot: _index,
              dotCount: _count,
            ),
          ),
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({
    required this.product,
    required this.pageIndex,
    required this.controller,
    required this.activeDot,
    required this.dotCount,
  });

  final ProductSummary product;
  final int pageIndex;
  final PageController controller;
  final ValueNotifier<int> activeDot;
  final int dotCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final t = context.textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stage = (constraints.maxWidth * 0.40).clamp(110.0, 200.0);

        return Padding(
          // room for the card shadow (PageView clips its children)
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadii.sheetAll,
              boxShadow: colors.shadowSm,
              border: Border.all(
                color: context.isDark
                    ? colors.border
                    : colors.border.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PICK OF THE WEEK',
                              style: t.labelSmall!.copyWith(
                                color: colors.primary,
                                letterSpacing: 1.1,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              product.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.titleLarge,
                            ),
                            if (product.brand != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                product.brand!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.bodySmall!.copyWith(color: colors.muted),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.sm),
                            if (product.rating > 0)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: RatingStars(
                                  product.rating,
                                  count: product.ratingCount,
                                ),
                              ),
                            PriceText(
                              product.price,
                              compareAt: product.compareAtPrice,
                              singleLine: true,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: AppButton(
                                label: 'Take a look',
                                size: AppButtonSize.small,
                                trailingIcon: Icons.arrow_forward_rounded,
                                semanticLabel:
                                    'Open ${product.title}, ${Formatters.price(product.price)}',
                                onPressed: () => openProduct(context, product),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (dotCount > 1) ...[
                        const SizedBox(height: AppSpacing.sm),
                        _Dots(count: dotCount, active: activeDot),
                      ],
                    ],
                  ),
                ),
                SizedBox(
                  width: stage,
                  child: _Visual(
                    product: product,
                    pageIndex: pageIndex,
                    controller: controller,
                    stage: stage,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Disc + contact shadow + product. While swiping, the product drifts and
/// tilts a little against the slide, and the disc moves less (depth).
class _Visual extends StatelessWidget {
  const _Visual({
    required this.product,
    required this.pageIndex,
    required this.controller,
    required this.stage,
  });

  final ProductSummary product;
  final int pageIndex;
  final PageController controller;
  final double stage;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final page = controller.hasClients && controller.position.haveDimensions
            ? (controller.page ?? pageIndex.toDouble())
            : pageIndex.toDouble();
        // -1 (previous) ... 0 (current) ... 1 (next)
        final delta = (page - pageIndex).clamp(-1.0, 1.0);
        final away = delta.abs();

        return Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: const Alignment(0, 0.86),
              child: Opacity(
                opacity: 1 - away,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.shadow.withValues(
                      alpha: context.isDark ? 0.4 : 0.14,
                    ),
                    borderRadius: const BorderRadius.all(
                      Radius.elliptical(100, 20),
                    ),
                  ),
                  child: SizedBox(width: stage * 0.6, height: 12),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(delta * stage * 0.2, 0),
              child: Transform.scale(
                scale: 1 - 0.12 * away,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(width: stage * 0.86, height: stage * 0.86),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(delta * stage * 0.45, 0),
              child: Transform.rotate(
                angle: delta * 0.5,
                child: Transform.scale(
                  scale: 1.04 - 0.14 * away,
                  child: RepaintBoundary(
                    child: AppNetworkImage(
                      product.thumbnail,
                      width: stage * 0.92,
                      height: stage * 0.92,
                      fit: BoxFit.contain,
                      backgroundColor: Colors.transparent,
                      semanticLabel: product.title,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.active});

  final int count;
  final ValueNotifier<int> active;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ValueListenableBuilder<int>(
      valueListenable: active,
      builder: (context, current, _) => Row(
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: context.motion(const Duration(milliseconds: 250)),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.only(right: 6),
              width: i == current ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == current ? colors.primary : colors.border,
                borderRadius: AppRadii.pillAll,
              ),
            ),
        ],
      ),
    );
  }
}