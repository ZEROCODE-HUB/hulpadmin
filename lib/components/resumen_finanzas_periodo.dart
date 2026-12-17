import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ResumenFinanzasPeriodo extends StatefulWidget {
  const ResumenFinanzasPeriodo({
    super.key,
    this.inicio,
    this.fin,
    this.compacto = false,
    this.solicitudes,
  });
  final DateTime? inicio;
  final DateTime? fin;
  final bool compacto;
  final int? solicitudes;
  @override
  State<ResumenFinanzasPeriodo> createState() => _ResumenFinanzasPeriodoState();
}

class _ResumenFinanzasPeriodoState extends State<ResumenFinanzasPeriodo> {
  late Future<Map<String, dynamic>> _datos;

  Widget _compactCard(Widget metrics) {
    final count = Text.rich(
      TextSpan(children: [
        const TextSpan(text: 'Solicitudes: '),
        TextSpan(
          text: '${widget.solicitudes ?? 0}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
        ),
      ]),
      style: const TextStyle(color: Color(0xFF0B6244), fontSize: 15),
      maxLines: 1,
    );
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5EF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(children: [
        Expanded(child: metrics),
        const SizedBox(height: 22, child: VerticalDivider(width: 16)),
        count,
      ]),
    );
  }

  @override
  void initState() {
    super.initState();
    _datos = _cargar();
  }

  Future<Map<String, dynamic>> _cargar() async {
    // Resumen oculto en Solicitudes: se deja comentada la consulta de métricas
    // para no invocar la función ni consultar estos datos mientras no se muestran.
    // final now = DateTime.now();
    // final inicio = widget.inicio ?? DateTime(now.year, now.month, 1);
    // final end = widget.fin ?? now;
    // final fin = DateTime(end.year, end.month, end.day, 23, 59, 59, 999);
    // final r =
    //     await SupaFlow.client.functions.invoke('solicitudes-finanzas', body: {
    //   'accion': 'metricas',
    //   'inicio': inicio.toUtc().toIso8601String(),
    //   'fin': fin.toUtc().toIso8601String(),
    // });
    // return Map<String, dynamic>.from(r.data as Map);
    return <String, dynamic>{};
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _datos,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final retry = TextButton(
                onPressed: () => setState(() => _datos = _cargar()),
                child: Text(widget.compacto
                    ? 'Reintentar resumen'
                    : 'Reintentar resumen financiero'));
            return widget.compacto ? _compactCard(retry) : retry;
          }
          if (!snapshot.hasData) {
            const loading = LinearProgressIndicator();
            return widget.compacto ? _compactCard(loading) : loading;
          }
          final metrics = [
            (
              key: 'cobros_confirmados',
              label: 'Cobros confirmados',
              icon: Icons.savings_outlined,
            ),
            (
              key: 'comision_neta',
              label: 'Comisión neta Hulp',
              icon: Icons.sell_outlined,
            ),
            (
              key: 'iva',
              label: 'IVA',
              icon: Icons.calculate_outlined,
            ),
          ];
          final currency = NumberFormat.currency(
            locale: 'en_US',
            symbol: '\$',
            decimalDigits: 2,
          );
          final periodLabel = widget.inicio == null && widget.fin == null
              ? 'Mensual'
              : 'Período seleccionado';

          Widget metric(int index, {String? compactLabel}) {
            final item = metrics[index];
            final amount = snapshot.data![item.key];
            final value = amount is num
                ? amount
                : num.tryParse(amount?.toString() ?? '') ?? 0;
            final label = compactLabel ?? item.label;
            final content = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(item.icon,
                    color: const Color(0xFF0B6244),
                    size: widget.compacto ? 18 : 25),
                SizedBox(width: widget.compacto ? 6 : 14),
                Flexible(
                  child: Text.rich(
                    TextSpan(children: [
                      if (label.isNotEmpty) TextSpan(text: '$label:  '),
                      TextSpan(
                        text: currency.format(value),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFF171B1D),
                      fontSize: widget.compacto ? 12 : 15,
                    ),
                  ),
                ),
              ],
            );
            return Tooltip(
              message:
                  '${item.label} · $periodLabel: ${currency.format(value)}',
              child: content,
            );
          }

          if (widget.compacto) {
            return _compactCard(
              LayoutBuilder(builder: (context, constraints) {
                final shortLabels = constraints.maxWidth < 710;
                final amountsOnly = constraints.maxWidth < 390;
                final labels = amountsOnly
                    ? const ['', '', '']
                    : shortLabels
                        ? const ['Cobros', 'Comisión', 'IVA']
                        : const [
                            'Cobros confirmados',
                            'Comisión neta Hulp',
                            'IVA'
                          ];
                return Row(children: [
                  Expanded(child: metric(0, compactLabel: labels[0])),
                  const SizedBox(height: 22, child: VerticalDivider(width: 12)),
                  Expanded(child: metric(1, compactLabel: labels[1])),
                  const SizedBox(height: 22, child: VerticalDivider(width: 12)),
                  Expanded(child: metric(2, compactLabel: labels[2])),
                ]);
              }),
            );
          }

          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5EF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: LayoutBuilder(builder: (context, constraints) {
              if (constraints.maxWidth < 900) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var index = 0; index < metrics.length; index++) ...[
                      if (index > 0) ...[
                        const SizedBox(height: 12),
                        const Divider(height: 1, color: Color(0xFFD0D4CE)),
                        const SizedBox(height: 12),
                      ],
                      metric(index),
                    ],
                  ],
                );
              }
              return Row(children: [
                Expanded(child: metric(0)),
                const SizedBox(height: 24, child: VerticalDivider(width: 28)),
                Expanded(child: metric(1)),
                const SizedBox(height: 24, child: VerticalDivider(width: 28)),
                Expanded(child: metric(2)),
              ]);
            }),
          );
        },
      );
}
