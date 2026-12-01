import '../comun/json.dart';

/// Firma de un profesional (rubros 70, 80, 104 y 130) o del paciente/familiar
/// (rubro 129). La imagen de la firma se guarda aparte, cifrada (RF-10); aquí
/// solo va su identificador.
class Firma {
  const Firma({required this.nombre, required this.firmaId, required this.fecha, this.cedula = ''});

  final String nombre;
  final String cedula;
  final String firmaId;
  final DateTime fecha;

  Json toJson() =>
      {'nombre': nombre, 'cedula': cedula, 'firmaId': firmaId, 'fecha': fecha.toIso8601String()};

  static Firma? fromJsonOpcional(Object? j) => j == null ? null : Firma.fromJson(j as Json);

  factory Firma.fromJson(Json j) => Firma(
        nombre: j['nombre'] as String,
        cedula: j['cedula'] as String,
        firmaId: j['firmaId'] as String,
        fecha: aFecha(j['fecha']),
      );
}
