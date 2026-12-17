import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/web/shared/admin_page_spacing.dart';

class SolicitudesLoadingSkeleton extends StatelessWidget {
  const SolicitudesLoadingSkeleton({
    super.key,
    required this.showFinancials,
    required this.tabs,
  });

  final bool showFinancials;
  final Widget tabs;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, viewport) {
          final horizontal =
              AdminPageSpacing.horizontalForWidth(viewport.maxWidth);
          final tableHeight =
              math.max(360.0, viewport.maxHeight - 246).toDouble();

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 0),
                sliver: SliverList.list(
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: _SolicitudesTitleSkeleton(),
                    ),
                    tabs,
                    const SizedBox(height: 24),
                    const _SolicitudesFiltersSkeleton(),
                  ],
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 8),
                sliver: SliverToBoxAdapter(
                  child: _SolicitudesTableSkeleton(
                    height: tableHeight,
                    showFinancials: showFinancials,
                  ),
                ),
              ),
            ],
          );
        },
      );
}

class _SolicitudesTitleSkeleton extends StatelessWidget {
  const _SolicitudesTitleSkeleton();

  @override
  Widget build(BuildContext context) => const Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          _SolicitudesSkeletonBlock(width: 190, height: 34),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _SolicitudesSkeletonBlock(width: 200, height: 40),
              _SolicitudesSkeletonBlock(width: 120, height: 40),
              _SolicitudesSkeletonBlock(width: 180, height: 40),
            ],
          ),
        ],
      );
}

class _SolicitudesFiltersSkeleton extends StatelessWidget {
  const _SolicitudesFiltersSkeleton();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final innerWidth = constraints.maxWidth - 28;
          final columns = innerWidth >= 1000 ? 4 : (innerWidth >= 600 ? 2 : 1);
          final compacto = columns < 4;
          final fieldWidth = (innerWidth - (columns - 1) * 16) / columns;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0x7C766C4D), width: 0.7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: compacto
                ? Column(
                    children: [
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: List.generate(
                          4,
                          (_) => SizedBox(
                            width: fieldWidth,
                            child: const _SolicitudesSkeletonBlock(height: 48),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _moreFiltersPlaceholder(),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      for (var index = 0; index < 4; index++) ...[
                        const Expanded(
                          child: _SolicitudesSkeletonBlock(height: 48),
                        ),
                        const SizedBox(width: 16),
                      ],
                      _moreFiltersPlaceholder(),
                    ],
                  ),
          );
        },
      );

  Widget _moreFiltersPlaceholder() => Container(
        width: 150,
        height: 48,
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFF0B6244)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _SolicitudesSkeletonBlock(width: 74, height: 14),
            SizedBox(width: 8),
            Icon(Icons.keyboard_arrow_down, color: Color(0xFF0B6244), size: 20),
          ],
        ),
      );
}

class _SolicitudesFinancialSummarySkeleton extends StatelessWidget {
  const _SolicitudesFinancialSummarySkeleton({this.width});

  final double? width;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5EF),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            for (var index = 0; index < 4; index++) ...[
              if (index > 0)
                Container(
                  width: 1,
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: const Color(0xFFD9E1D9),
                ),
              Expanded(
                child: Row(
                  children: [
                    if (index < 3) ...[
                      _SolicitudesSkeletonBlock(
                        width: 18,
                        height: 18,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(width: 6),
                    ] else
                      const SizedBox(width: 4),
                    const Expanded(
                      child: _SolicitudesSkeletonBlock(height: 14),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
}

class _SolicitudesTableSkeleton extends StatelessWidget {
  const _SolicitudesTableSkeleton({
    required this.height,
    required this.showFinancials,
  });

  final double height;
  final bool showFinancials;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth =
              math.max(constraints.maxWidth, 2240.0).toDouble();
          final compacto = constraints.maxWidth < 1200;
          final tableHeight = compacto
              ? height - (showFinancials ? 90 : 48)
              : height - 64;

          final table = _tableContent(tableWidth, tableHeight);
          return Container(
            height: height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: compacto
                ? Column(
                    children: [
                      Expanded(child: table),
                      SizedBox(height: 48, child: _paginatorPlaceholder()),
                      if (showFinancials)
                        const _SolicitudesFinancialSummarySkeleton(),
                      if (!showFinancials)
                        const SizedBox(
                          height: 42,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _SolicitudesSkeletonBlock(
                              width: 128,
                              height: 18,
                            ),
                          ),
                        ),
                    ],
                  )
                : Stack(
                    children: [
                      Positioned.fill(bottom: 64, child: table),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 56,
                        child: Row(
                          children: [
                            if (showFinancials)
                              _SolicitudesFinancialSummarySkeleton(
                                width: math
                                    .max(0, constraints.maxWidth - 500)
                                    .toDouble(),
                              )
                            else
                              const Expanded(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: _SolicitudesSkeletonBlock(
                                    width: 128,
                                    height: 18,
                                  ),
                                ),
                              ),
                            SizedBox(
                              width: 500,
                              child: _paginatorPlaceholder(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          );
        },
      );

  Widget _tableContent(double tableWidth, double height) => Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: tableWidth,
                height: height - 8,
                child: Column(
                  children: [
                    Container(
                      height: 56,
                      color: const Color(0xFFFAF9F8),
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: const _SolicitudesTableRowSkeleton(isHeader: true),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          children: List.generate(
                            6,
                            (index) => Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: _SolicitudesTableRowSkeleton(
                                  rowIndex: index,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: const Color(0xFFE8ECE9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: 0.68,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFCDD3D0),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
        ],
      );

  Widget _paginatorPlaceholder() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: const [
            _SolicitudesSkeletonBlock(width: 78, height: 14),
            SizedBox(width: 12),
            _SolicitudesSkeletonBlock(width: 44, height: 34),
            SizedBox(width: 18),
            _SolicitudesSkeletonBlock(width: 78, height: 14),
            SizedBox(width: 10),
            Icon(Icons.first_page, color: Color(0xFFCDD3D0), size: 24),
            Icon(Icons.chevron_left, color: Color(0xFFCDD3D0), size: 24),
            Icon(Icons.chevron_right, color: Color(0xFFCDD3D0), size: 24),
            Icon(Icons.last_page, color: Color(0xFFCDD3D0), size: 24),
          ],
        ),
      );
}

class _SolicitudesTableRowSkeleton extends StatelessWidget {
  const _SolicitudesTableRowSkeleton({
    this.isHeader = false,
    this.rowIndex = 0,
  });

  final bool isHeader;
  final int rowIndex;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (var column = 0; column < 13; column++) ...[
            if (column > 0) const SizedBox(width: 18),
            if (_columnWidths[column] == null)
              Expanded(
                flex: _columnFlex[column],
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _block(column),
                ),
              )
            else
              SizedBox(
                width: _columnWidths[column],
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _block(column),
                ),
              ),
          ],
        ],
      );

  static const _columnWidths = <double?>[
    null, 130, 160, null, 210, 230, null, 280, null, 220, null, 160, 140,
  ];
  static const _columnFlex = [2, 0, 0, 3, 0, 0, 2, 0, 3, 0, 2, 0, 0];

  Widget _block(int column) => _SolicitudesSkeletonBlock(
        width: isHeader
            ? const [
                42.0, 58.0, 70.0, 108.0, 110.0, 122.0, 64.0, 78.0,
                72.0, 74.0, 50.0, 48.0, 62.0,
              ][column]
            : _rowBlockWidth(column, rowIndex),
        height: isHeader ? 17 : 15,
        borderRadius: BorderRadius.circular(isHeader ? 4 : 6),
        color: isHeader
            ? const Color(0xFFE7E5E2)
            : const Color(0xFFE8ECE9),
      );

  double _rowBlockWidth(int column, int index) {
    const patterns = [
      [
        42.0, 58.0, 76.0, 106.0, 110.0, 142.0, 78.0, 160.0, 140.0, 118.0,
        58.0, 68.0, 72.0,
      ],
      [
        48.0, 68.0, 62.0, 112.0, 120.0, 118.0, 82.0, 145.0, 124.0, 120.0,
        52.0, 74.0, 66.0,
      ],
      [
        42.0, 58.0, 84.0, 124.0, 105.0, 154.0, 76.0, 172.0, 160.0, 108.0,
        60.0, 60.0, 70.0,
      ],
    ];
    return patterns[index % patterns.length][column];
  }
}

class _SolicitudesSkeletonBlock extends StatelessWidget {
  const _SolicitudesSkeletonBlock({
    this.width,
    required this.height,
    this.color = const Color(0xFFE8ECE9),
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  final double? width;
  final double height;
  final Color color;
  final BorderRadiusGeometry borderRadius;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: color, borderRadius: borderRadius),
      );
}
