// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'core_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class CoreLocalizationsEs extends CoreLocalizations {
  CoreLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get settingsTitle => 'Configuración';

  @override
  String get settingsOpen => 'Configuración';

  @override
  String get back => 'Atrás';

  @override
  String get close => 'Cerrar';

  @override
  String get generalSection => 'General';

  @override
  String get appearance => 'Apariencia';

  @override
  String get appearanceSystem => 'Sistema';

  @override
  String get appearanceLight => 'Claro';

  @override
  String get appearanceDark => 'Oscuro';

  @override
  String get haptics => 'Vibración al tocar';

  @override
  String get hapticsSubtitle => 'Vibración leve en toques y resultados';

  @override
  String get supportAndRate => 'Apoyar y calificar';

  @override
  String get helpAndAbout => 'Ayuda e información';

  @override
  String get supportExplainer =>
      'Esta app es gratuita, sin anuncios y sin rastreo. Una compra única apoya su desarrollo. No desbloquea nada extra.';

  @override
  String get supportFreeApp =>
      'Esta app es gratuita, sin anuncios y sin rastreo.';

  @override
  String supportOnce(String price) {
    return 'Apoyar · $price una vez';
  }

  @override
  String get supportPriceLoading => 'Obteniendo el precio…';

  @override
  String get supportStoreUnavailable =>
      'La tienda no está disponible ahora. Inténtalo más tarde.';

  @override
  String get supporterThanks => 'Apoyas esta app. ¡Gracias!';

  @override
  String get rateOnGooglePlay => 'Calificar en Google Play';

  @override
  String get rateOnAppStore => 'Calificar en la App Store';

  @override
  String get restorePurchase => 'Restaurar compra';

  @override
  String get supportPending => 'Esperando a la tienda…';

  @override
  String get supportPurchased => '¡Gracias por tu apoyo!';

  @override
  String get supportRestored => 'Compra restaurada. ¡Gracias!';

  @override
  String get supportNothingToRestore =>
      'No hay ninguna compra para restaurar en esta cuenta de la tienda.';

  @override
  String get supportFailed =>
      'La tienda informó un problema. Inténtalo más tarde.';

  @override
  String get linkFailed => 'No se pudo abrir el enlace.';

  @override
  String get helpSection => 'Ayuda';

  @override
  String get helpAndTips => 'Ayuda y consejos';

  @override
  String get helpNoTips => 'Todavía no hay consejos para esta app.';

  @override
  String get aboutSection => 'Información';

  @override
  String get version => 'Versión';

  @override
  String get collectsNoData => 'Esta app no recopila ningún dato.';

  @override
  String get licence => 'Licencia';

  @override
  String get licenceValue => 'Apache 2.0, libre y de código abierto';

  @override
  String get sourceCode => 'Código fuente';

  @override
  String get openSourceLicences => 'Licencias de código abierto';

  @override
  String get licencesPackages => 'Software';

  @override
  String get licencesAssets => 'Sonidos, imágenes y otros archivos';

  @override
  String get licencesLoading => 'Cargando licencias…';

  @override
  String assetCredit(String author, String licence) {
    return '$author · $licence';
  }

  @override
  String get privacy => 'Privacidad';

  @override
  String get privacyNoData =>
      'Esta app no recopila ningún dato. No tiene anuncios, cuentas, analíticas ni rastreo.';

  @override
  String get privacyOnDevice =>
      'Lo que escribes y tu configuración se quedan en este teléfono. Tu configuración puede formar parte de la copia de seguridad del propio teléfono, que tú controlas.';

  @override
  String get privacyPurchases =>
      'Google Play o la App Store gestionan la compra opcional. Esta app solo sabe si eres colaborador.';

  @override
  String get privacyDiagnostics =>
      'El diagnóstico guarda mensajes recientes de la app en la memoria de este teléfono. No se envía nada. Puedes copiarlos tú mismo para informar un problema.';

  @override
  String get diagnostics => 'Diagnóstico';

  @override
  String get diagnosticsIntro =>
      'Mensajes recientes de la app, guardados solo en la memoria de este teléfono. No se envía nada. Cópialos para agregarlos a un informe de problema.';

  @override
  String get diagnosticsEmpty => 'Todavía no hay mensajes.';

  @override
  String get diagnosticsCopy => 'Copiar';

  @override
  String get diagnosticsCopied => 'Copiado';

  @override
  String get diagnosticsCopyFailed => 'No se pudo copiar. Inténtalo de nuevo.';

  @override
  String get supportCardTitle => 'Apoya esta app';

  @override
  String supportCardMessage(String appName) {
    return '$appName es gratuita, sin anuncios y sin rastreo. Una compra única apoya su desarrollo. Nada cambia, elijas lo que elijas.';
  }

  @override
  String get supportCardAnnouncement => 'Apoya esta app, tarjeta';

  @override
  String get noThanks => 'No, gracias';

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count horas',
      one: '1 hora',
    );
    return '$_temp0';
  }

  @override
  String durationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutos',
      one: '1 minuto',
    );
    return '$_temp0';
  }

  @override
  String durationSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count segundos',
      one: '1 segundo',
      zero: '0 segundos',
    );
    return '$_temp0';
  }

  @override
  String durationJoin2(String first, String second) {
    return '$first y $second';
  }

  @override
  String durationJoin3(String first, String second, String third) {
    return '$first, $second y $third';
  }

  @override
  String timeLeft(String time) {
    return 'Tiempo restante: $time';
  }

  @override
  String get transportStart => 'Iniciar';

  @override
  String get transportPause => 'Pausar';

  @override
  String get transportResume => 'Reanudar';

  @override
  String get transportStop => 'Detener';

  @override
  String get transportSkip => 'Saltar al siguiente';

  @override
  String get transportBack => 'Volver al inicio';

  @override
  String stepperDecrease(String name) {
    return 'Disminuir $name';
  }

  @override
  String stepperIncrease(String name) {
    return 'Aumentar $name';
  }

  @override
  String get volume => 'Volumen';

  @override
  String volumePercent(int percent) {
    return '$percent %';
  }

  @override
  String volumeSpoken(int percent) {
    return '$percent por ciento';
  }

  @override
  String get volumeTest => 'Probar';

  @override
  String textFieldClear(String name) {
    return 'Borrar $name';
  }

  @override
  String textFieldCount(int length, int max) {
    return '$length/$max';
  }

  @override
  String textFieldCharactersLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Quedan $count caracteres',
      one: 'Queda 1 carácter',
      zero: 'Quedan 0 caracteres',
    );
    return '$_temp0';
  }

  @override
  String get color => 'Color';

  @override
  String get colorCustom => 'Color personalizado';

  @override
  String colorCustomName(String color) {
    return 'Personalizado ($color)';
  }

  @override
  String colorFamily(String family) {
    String _temp0 = intl.Intl.selectLogic(family, {
      'red': 'rojo',
      'orange': 'naranja',
      'yellow': 'amarillo',
      'green': 'verde',
      'teal': 'verde azulado',
      'blue': 'azul',
      'purple': 'morado',
      'pink': 'rosa',
      'gray': 'gris',
      'black': 'negro',
      'white': 'blanco',
      'other': 'color',
    });
    return '$_temp0';
  }

  @override
  String get colorHue => 'Tono';

  @override
  String get colorSaturation => 'Saturación';

  @override
  String get colorBrightness => 'Brillo';

  @override
  String colorDegrees(int degrees) {
    return '$degrees°';
  }

  @override
  String colorHueSpoken(int degrees, String color) {
    return '$degrees grados, $color';
  }

  @override
  String get colorOcean => 'Océano';

  @override
  String get colorLagoon => 'Laguna';

  @override
  String get colorSage => 'Salvia';

  @override
  String get colorSand => 'Arena';

  @override
  String get colorSunset => 'Atardecer';

  @override
  String get colorRose => 'Rosa';

  @override
  String get colorLavender => 'Lavanda';

  @override
  String get colorSlate => 'Pizarra';
}
