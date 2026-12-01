import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hojas_core/hojas_core.dart';

import '../datos/almacenamiento.dart';
import '../datos/perfil.dart';

/// Horario de la jornada ISSSTE (7–14, 14–21, 21–7).
const horario = HorarioJornada();

/// Turno según la hora actual del teléfono.
Turno turnoActual() => horario.turnoDe(DateTime.now());

/// Turnos de una hoja que ya empezaron (los que se deben revisar). Para una
/// jornada pasada son los tres.
Set<Turno> turnosTranscurridos(HojaHospitalizacion hoja, DateTime ahora) {
  final r = <Turno>{};
  var inicio = hoja.inicio;
  for (final t in Turno.values) {
    if (!ahora.isBefore(inicio)) r.add(t);
    inicio = horario.finDeTurno(hoja.jornada, t);
  }
  return r;
}

// Estos tres se configuran en main.dart con `overrideWithValue`, después de
// abrir la base de datos cifrada.
final repositorioProvider =
    Provider<RepositorioHojas>((ref) => throw UnimplementedError('Se configura en main.dart'));
final firmasProvider =
    Provider<AlmacenFirmas>((ref) => throw UnimplementedError('Se configura en main.dart'));
final almacenPerfilProvider =
    Provider<AlmacenPerfil>((ref) => throw UnimplementedError('Se configura en main.dart'));
final perfilInicialProvider = Provider<Perfil?>((ref) => null);

/// Perfil del enfermero de este teléfono.
final perfilProvider = NotifierProvider<PerfilNotifier, Perfil?>(PerfilNotifier.new);

class PerfilNotifier extends Notifier<Perfil?> {
  @override
  Perfil? build() => ref.read(perfilInicialProvider);

  Future<void> guardar(Perfil p) async {
    await ref.read(almacenPerfilProvider).guardar(p);
    state = p;
  }
}

/// Todas las hojas abiertas en el teléfono, ordenadas por cama.
final hojasProvider =
    AsyncNotifierProvider<HojasNotifier, List<HojaHospitalizacion>>(HojasNotifier.new);

class HojasNotifier extends AsyncNotifier<List<HojaHospitalizacion>> {
  RepositorioHojas get _repo => ref.read(repositorioProvider);

  @override
  Future<List<HojaHospitalizacion>> build() async {
    // RF-19: al abrir la app se borran las hojas vencidas o finalizadas.
    await const PoliticaRetencion().limpiar(_repo, DateTime.now());
    return _ordenar(await _repo.listar());
  }

  List<HojaHospitalizacion> _ordenar(List<HojaHospitalizacion> l) =>
      l..sort((a, b) => a.ficha.cama.compareTo(b.ficha.cama));

  Future<void> guardar(HojaHospitalizacion hoja) async {
    await _repo.guardar(hoja);
    final lista = [...?state.valueOrNull]..removeWhere((h) => h.id == hoja.id);
    state = AsyncData(_ordenar([...lista, hoja]));
  }

  Future<void> eliminar(String id) async {
    await _repo.eliminar(id);
    state = AsyncData([...?state.valueOrNull]..removeWhere((h) => h.id == id));
  }

  /// Vuelve a aplicar la política de retención (al volver a primer plano).
  Future<void> limpiarVencidas() async {
    final borradas = await const PoliticaRetencion().limpiar(_repo, DateTime.now());
    if (borradas.isNotEmpty) {
      state = AsyncData([...?state.valueOrNull]..removeWhere((h) => borradas.contains(h.id)));
    }
  }
}

/// Busca una hoja por id y se actualiza cuando cambia cualquier hoja.
HojaHospitalizacion? verHoja(WidgetRef ref, String id) =>
    ref.watch(hojasProvider).valueOrNull?.where((h) => h.id == id).firstOrNull;

/// Lee una hoja una sola vez (para llenar formularios al abrir una pantalla).
HojaHospitalizacion? verHojaUnaVez(WidgetRef ref, String id) =>
    ref.read(hojasProvider).valueOrNull?.where((h) => h.id == id).firstOrNull;
