import '/backend/supabase/profesionales_query.dart';
import '/backend/supabase/supabase.dart';
import '/components/aceptar_proveedor_widget.dart';
import '/components/crear_proveedor_widget.dart';
import '/components/dropdown_proveedor_estado_widget.dart';
import '/components/informacion_proveedor_widget.dart';
import '/components/rechazar_proveedor_widget.dart';
import '/flutter_flow/flutter_flow_data_table.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/form_field_controller.dart';
import '/web/menu/menu_widget.dart';
import 'dart:ui';
import '/index.dart';
import 'dart:async';
import 'registro_proveedores_widget.dart' show RegistroProveedoresWidget;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class RegistroProveedoresModel
    extends FlutterFlowModel<RegistroProveedoresWidget> {
  ///  State fields for stateful widgets in this page.

  // Model for Menu component.
  late MenuModel menuModel;
  // Se conserva cada estado para no volver a descargarlo al alternar filtros.
  // Se invalida tras operaciones que modifican las inscripciones.
  final Map<String, Future<List<VwProfesionalesCompletoRow>>>
      listasPorVerificacion = {};
  String filtroVerificado = 'pendiente';
  final Map<String, Future<int>> conteosPorVerificacion = {};
  // State field(s) for TextField widget.
  FocusNode? textFieldFocusNode;
  TextEditingController? textController;
  String? Function(BuildContext, String?)? textControllerValidator;
  Completer<List<VwProfesionalesCompletoRow>>? requestCompleter;
  // State field(s) for DropDown widget.
  String? dropDownValue;
  FormFieldController<String>? dropDownValueController;
  String? ciudadDropdownValue;
  FormFieldController<String>? ciudadDropdownValueController;
  // State field(s) for PaginatedDataTable widget.
  final paginatedDataTableController =
      FlutterFlowDataTableController<VwProfesionalesCompletoRow>();
  // Models for dropdownProveedorEstado dynamic component.
  late FlutterFlowDynamicModels<DropdownProveedorEstadoModel>
      dropdownProveedorEstadoModels;

  @override
  void initState(BuildContext context) {
    menuModel = createModel(context, () => MenuModel());
    dropdownProveedorEstadoModels =
        FlutterFlowDynamicModels(() => DropdownProveedorEstadoModel());
  }

  @override
  void dispose() {
    menuModel.dispose();
    textFieldFocusNode?.dispose();
    textController?.dispose();

    paginatedDataTableController.dispose();
    dropdownProveedorEstadoModels.dispose();
  }

  /// Additional helper methods.

  /// Invalida consultas y conteos tras una modificación de registros.
  void invalidarConsultas() {
    listasPorVerificacion.clear();
    requestCompleter = null;
    conteosPorVerificacion.clear();
  }

  void invalidarBusqueda() {
    requestCompleter = null;
  }

  Future<List<VwProfesionalesCompletoRow>> listaParaEstado(String estado) {
    final existente = listasPorVerificacion[estado];
    if (existente != null) return existente;

    late final Future<List<VwProfesionalesCompletoRow>> solicitud;
    solicitud = consultarProfesionalesRegistro(verificado: estado)
        .catchError((Object error, StackTrace stackTrace) {
      if (identical(listasPorVerificacion[estado], solicitud)) {
        listasPorVerificacion.remove(estado);
      }
      Error.throwWithStackTrace(error, stackTrace);
    });
    listasPorVerificacion[estado] = solicitud;
    return solicitud;
  }

  Future<int> conteoParaEstado(String? estado) =>
      conteosPorVerificacion.putIfAbsent(
        estado ?? '',
        () => contarProveedores(verificado: estado),
      );

  Future waitForRequestCompleted({
    double minWait = 0,
    double maxWait = double.infinity,
  }) async {
    final stopwatch = Stopwatch()..start();
    while (true) {
      await Future.delayed(Duration(milliseconds: 50));
      final timeElapsed = stopwatch.elapsedMilliseconds;
      final requestComplete = requestCompleter?.isCompleted ?? false;
      if (timeElapsed > maxWait || (requestComplete && timeElapsed > minWait)) {
        break;
      }
    }
  }
}
