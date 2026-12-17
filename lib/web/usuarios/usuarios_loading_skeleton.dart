import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/components/responsive_layout_rows.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/web/shared/admin_loading_skeleton.dart';
import '/web/shared/admin_page_spacing.dart';

class UsuariosLoadingSkeleton extends StatelessWidget {
  const UsuariosLoadingSkeleton({
    super.key,
    this.breadcrumb,
    this.isShortViewport = false,
  });

  final Widget? breadcrumb;
  final bool isShortViewport;

  @override
  Widget build(BuildContext context) {
    final horizontal = AdminPageSpacing.contentHorizontal(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (breadcrumb != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [breadcrumb!],
            ),
          Padding(
            padding: EdgeInsetsDirectional.only(
              top: isShortViewport ? 8 : 16,
            ),
            child: const _UsuariosHeadingSkeleton(),
          ),
          Padding(
            padding: EdgeInsetsDirectional.only(
              top: isShortViewport ? 8 : 24,
            ),
            child: const _UsuariosFiltersSkeleton(),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                0,
                isShortViewport ? 8 : 20,
                0,
                isShortViewport ? 8 : 16,
              ),
              child: const _UsuariosTableSkeleton(),
            ),
          ),
        ],
      ),
    );
  }
}

class _UsuariosHeadingSkeleton extends StatelessWidget {
  const _UsuariosHeadingSkeleton();

  @override
  Widget build(BuildContext context) => const Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          AdminSkeletonBlock(width: 132, height: 34),
          AdminSkeletonBlock(width: 160, height: 42),
        ],
      );
}

class _UsuariosFiltersSkeleton extends StatelessWidget {
  const _UsuariosFiltersSkeleton();

  @override
  Widget build(BuildContext context) {
    final labelStyle = FlutterFlowTheme.of(context).bodyMedium.override(
          color: const Color(0xFF4A4A4A),
          fontSize: 16,
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: FlutterFlowTheme.of(context).secondaryBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x7C766C4D), width: 0.5),
      ),
      child: ResponsiveProviderFilterLayout(
        breakpoint: 900,
        label: Text('Filtrar por:', style: labelStyle),
        filters: const [
          _UsuariosFilterFieldSkeleton(width: 220),
          _UsuariosFilterFieldSkeleton(width: 220),
          _UsuariosFilterFieldSkeleton(width: 280),
        ],
        summary: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Total registrados: ',
              style: labelStyle.copyWith(color: const Color(0xFF0B6244)),
            ),
            const AdminSkeletonBlock(width: 28, height: 20),
          ],
        ),
      ),
    );
  }
}

class _UsuariosFilterFieldSkeleton extends StatelessWidget {
  const _UsuariosFilterFieldSkeleton({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => ResponsiveFilterField(
        selector: Container(
          width: width,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFBFAF9),
            border: Border.all(color: const Color(0xFFDFDFDF)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(
            children: [
              Expanded(child: AdminSkeletonBlock(width: 96, height: 14)),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                color: Color(0xFF69736E),
                size: 24,
              ),
            ],
          ),
        ),
      );
}

class _UsuariosTableSkeleton extends StatelessWidget {
  const _UsuariosTableSkeleton();

  static const _encabezados = [
    40.0,
    112.0,
    62.0,
    60.0,
    64.0,
    108.0,
    74.0,
    64.0,
    50.0,
    90.0,
  ];

  static const _anchosCeldas = [
    [
      124.0,
      94.0,
      100.0,
      122.0,
      84.0,
      94.0,
      44.0,
      60.0,
    ],
    [
      110.0,
      112.0,
      112.0,
      128.0,
      86.0,
      92.0,
      44.0,
      72.0,
    ],
    [
      118.0,
      76.0,
      94.0,
      126.0,
      108.0,
      86.0,
      36.0,
      58.0,
    ],
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final width = math.max(constraints.maxWidth, 1450.0).toDouble();
          final height = constraints.maxHeight;

          return Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width,
                height: height,
                child: Column(
                  children: [
                    Container(
                      height: 56,
                      color: const Color(0xFFFBFAF9),
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: _buildHeader(),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: 10,
                        itemExtent: 68,
                        itemBuilder: (context, index) => _buildUserRow(index),
                      ),
                    ),
                    _buildPaginator(),
                  ],
                ),
              ),
            ),
          );
        },
      );

  Widget _buildHeader() => Row(
        children: [
          for (var column = 0; column < 10; column++) ...[
            if (column > 0) const SizedBox(width: 20),
            if (column == 0)
              SizedBox(
                width: 80,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AdminSkeletonBlock(
                    width: _encabezados[column],
                    height: 17,
                    color: const Color(0xFFE7E5E2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              )
            else
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AdminSkeletonBlock(
                    width: _encabezados[column],
                    height: 17,
                    color: const Color(0xFFE7E5E2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ],
      );

  Widget _buildUserRow(int index) => Container(
        height: 68,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            SizedBox(width: 80, child: Center(child: _avatarSkeleton())),
            for (var column = 1; column < 10; column++) ...[
              const SizedBox(width: 20),
              if (column == 9)
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AdminSkeletonBlock(
                      width: 36,
                      height: 36,
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                    ),
                  ),
                )
              else
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _cellSkeleton(column, index),
                  ),
                ),
            ],
          ],
        ),
      );

  Widget _avatarSkeleton() => const AdminSkeletonBlock(
        width: 52,
        height: 52,
        color: Color(0xFFE8ECE9),
        borderRadius: BorderRadius.all(Radius.circular(26)),
      );

  Widget _cellSkeleton(int column, int index) {
    final widths = _anchosCeldas[index % _anchosCeldas.length];
    final firstLine = widths[column - 1];
    final secondLine = switch ((column, index)) {
      (2, 0) => 58.0,
      (3, 4) => 28.0,
      (5, 3) => 70.0,
      _ => null,
    };

    if (column == 7) {
      return AdminSkeletonBlock(
        width: firstLine,
        height: 14,
        color: const Color(0xFFE7E5E2),
        borderRadius: BorderRadius.circular(4),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSkeletonBlock(width: firstLine, height: 14),
        if (secondLine != null) ...[
          const SizedBox(height: 4),
          AdminSkeletonBlock(width: secondLine, height: 14),
        ],
      ],
    );
  }

  Widget _buildPaginator() => SizedBox(
        height: 56,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: const [
              AdminSkeletonBlock(width: 104, height: 14),
              SizedBox(width: 8),
              AdminSkeletonBlock(width: 44, height: 34),
              SizedBox(width: 24),
              AdminSkeletonBlock(width: 72, height: 14),
              SizedBox(width: 16),
              Icon(Icons.chevron_left, color: Color(0xFFCDD3D0), size: 24),
              SizedBox(width: 18),
              Icon(Icons.chevron_right, color: Color(0xFFCDD3D0), size: 24),
            ],
          ),
        ),
      );
}
