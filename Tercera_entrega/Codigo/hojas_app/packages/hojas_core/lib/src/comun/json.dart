import 'turno.dart';

/// Ayudas pequeñas para leer y escribir JSON con tipos estrictos.
typedef Json = Map<String, Object?>;

DateTime? aFechaOpcional(Object? v) => v == null ? null : DateTime.parse(v as String);
DateTime aFecha(Object? v) => DateTime.parse(v as String);
String? isoOpcional(DateTime? d) => d?.toIso8601String();
double? decimalOpcional(Object? v) => (v as num?)?.toDouble();
int? enteroOpcional(Object? v) => (v as num?)?.toInt();
List<Json> listaJson(Object? v) => (v as List<Object?>? ?? const []).cast<Json>();
List<String> listaTexto(Object? v) => (v as List<Object?>? ?? const []).cast<String>();
List<int> listaEnteros(Object? v) =>
    [for (final x in (v as List<Object?>? ?? const [])) (x as num).toInt()];
Json mapaJson(Object? v) => v as Json? ?? const {};

/// Muchos apartados del formato tienen una casilla por turno (M / V / N).
Json porTurnoJson<T>(Map<Turno, T> m, Object? Function(T) a) =>
    {for (final e in m.entries) e.key.abreviatura: a(e.value)};

Map<Turno, T> porTurnoDesde<T>(Object? j, T Function(Object?) de) => {
      for (final e in mapaJson(j).entries) Turno.desdeAbreviatura(e.key): de(e.value),
    };
