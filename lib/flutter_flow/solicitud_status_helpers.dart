import 'package:flutter/material.dart';

bool get usaEstadosSprint3 => true;

String? estadoSolicitudParaFiltro(String? estado) {
  if (!usaEstadosSprint3) return estado;
  return switch (estado) {
    'iniciadas' => 'aceptadas',
    'cancelada' => 'canceladas',
    'reagendada' => 'reagendadas',
    _ => estado,
  };
}

String etiquetaEstadoSprint3(String? estado) => switch (estado) {
      'entrantes' => 'Pendiente',
      'confirmado' => 'Confirmado',
      'aceptadas' || 'iniciadas' => 'Aceptado',
      'en camino' => 'En camino',
      'en proceso' => 'En curso',
      'finalizadas' => 'Finalizado',
      'cancelada' || 'canceladas' => 'Cancelado',
      'reagendada' || 'reagendadas' => 'Reagendada',
      _ => 'Estado desconocido',
    };

Color solicitudStatusBackgroundColor(String? estado) {
  switch (estadoSolicitudParaFiltro(estado)) {
    case 'entrantes':
      return const Color(0xFFE9EBEC);
    case 'confirmado':
      return const Color(0xFFD9EEE2);
    case 'en camino':
      return const Color(0xFFE9E0F6);
    case 'aceptadas':
      return const Color(0xFFDAE7F6);
    case 'finalizadas':
      return const Color(0xFF2D664F);
    case 'canceladas':
    case 'reagendadas':
      return const Color(0xFFF9DCDF);
    default:
      return const Color(0xFFFFF5D6);
  }
}

Color solicitudStatusForegroundColor(String? estado) {
  switch (estadoSolicitudParaFiltro(estado)) {
    case 'entrantes':
      return const Color(0xFF6C757D);
    case 'confirmado':
      return const Color(0xFF214E3D);
    case 'en camino':
      return const Color(0xFF4C3276);
    case 'aceptadas':
      return const Color(0xFF234875);
    case 'finalizadas':
      return const Color(0xFFFFFFFF);
    case 'canceladas':
    case 'reagendadas':
      return const Color(0xFFDC3545);
    default:
      return const Color(0xFF6C4B12);
  }
}

String solicitudStatusLabel(String? estado) {
  if (usaEstadosSprint3) return etiquetaEstadoSprint3(estado);
  switch (estado) {
    case 'entrantes':
      return 'Pendiente';
    case 'aceptadas':
      return 'Activo';
    case 'canceladas':
      return 'Cancelado';
    case 'finalizadas':
      return 'Finalizado';
    case 'reagendadas':
      return 'Reagendada';
    default:
      return 'En curso';
  }
}
