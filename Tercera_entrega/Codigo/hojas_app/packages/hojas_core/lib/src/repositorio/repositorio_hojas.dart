import '../hospitalizacion/hoja_hospitalizacion.dart';

/// Dónde se guardan las hojas. La app usará una base de datos local cifrada
/// (drift + SQLCipher, RNF-07); las pruebas usan [RepositorioHojasMemoria].
abstract interface class RepositorioHojas {
  Future<void> guardar(HojaHospitalizacion hoja);
  Future<HojaHospitalizacion?> obtener(String id);
  Future<List<HojaHospitalizacion>> listar();

  /// Debe borrar sin dejar copias en caché (RNF-05).
  Future<void> eliminar(String id);
}

class RepositorioHojasMemoria implements RepositorioHojas {
  // Se guarda como JSON para comportarse como una BD real: modificar el
  // objeto después de guardarlo no cambia lo guardado.
  final Map<String, Map<String, Object?>> _datos = {};

  @override
  Future<void> guardar(HojaHospitalizacion hoja) async => _datos[hoja.id] = hoja.toJson();

  @override
  Future<HojaHospitalizacion?> obtener(String id) async {
    final j = _datos[id];
    return j == null ? null : HojaHospitalizacion.fromJson(j);
  }

  @override
  Future<List<HojaHospitalizacion>> listar() async =>
      [for (final j in _datos.values) HojaHospitalizacion.fromJson(j)];

  @override
  Future<void> eliminar(String id) async => _datos.remove(id);
}

/// Cuándo borrar una hoja del dispositivo (RF-19, RNF-05).
///
/// - Finalizada (impresa + verificada): de inmediato.
/// - Sin finalizar: cuando pasan las 24 h de la jornada más [horasGracia].
///
/// En iOS las tareas en segundo plano no son confiables: la app debe llamar
/// a [limpiar] al abrirse y al volver a primer plano.
class PoliticaRetencion {
  const PoliticaRetencion({this.horasGracia = 10});
  final int horasGracia;

  DateTime limite(HojaHospitalizacion h) => h.inicio.add(Duration(hours: 24 + horasGracia));

  bool debeEliminarse(HojaHospitalizacion h, DateTime ahora) =>
      h.estado == EstadoHoja.finalizada || !ahora.isBefore(limite(h));

  Duration tiempoRestante(HojaHospitalizacion h, DateTime ahora) {
    final r = limite(h).difference(ahora);
    return r.isNegative ? Duration.zero : r;
  }

  /// Borra las hojas vencidas o finalizadas. Devuelve sus ids.
  Future<List<String>> limpiar(RepositorioHojas repo, DateTime ahora) async {
    final borradas = <String>[];
    for (final h in await repo.listar()) {
      if (debeEliminarse(h, ahora)) {
        await repo.eliminar(h.id);
        borradas.add(h.id);
      }
    }
    return borradas;
  }
}
