// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'core_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class CoreLocalizationsPt extends CoreLocalizations {
  CoreLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get settingsTitle => 'Configurações';

  @override
  String get settingsOpen => 'Configurações';

  @override
  String get back => 'Voltar';

  @override
  String get close => 'Fechar';

  @override
  String get generalSection => 'Geral';

  @override
  String get appearance => 'Aparência';

  @override
  String get appearanceSystem => 'Sistema';

  @override
  String get appearanceLight => 'Claro';

  @override
  String get appearanceDark => 'Escuro';

  @override
  String get haptics => 'Vibração ao tocar';

  @override
  String get hapticsSubtitle => 'Vibração leve em toques e resultados';

  @override
  String get supportAndRate => 'Apoiar e avaliar';

  @override
  String get helpAndAbout => 'Ajuda e sobre';

  @override
  String get supportExplainer =>
      'Este app é gratuito, sem anúncios e sem rastreamento. Uma compra única apoia o desenvolvimento. Ela não desbloqueia nada a mais.';

  @override
  String get supportFreeApp =>
      'Este app é gratuito, sem anúncios e sem rastreamento.';

  @override
  String supportOnce(String price) {
    return 'Apoiar · $price uma vez';
  }

  @override
  String get supportPriceLoading => 'Buscando o preço…';

  @override
  String get supportStoreUnavailable =>
      'A loja não está disponível agora. Tente mais tarde.';

  @override
  String get supporterThanks => 'Você apoia este app. Obrigado!';

  @override
  String get rateOnGooglePlay => 'Avaliar no Google Play';

  @override
  String get rateOnAppStore => 'Avaliar na App Store';

  @override
  String get restorePurchase => 'Restaurar compra';

  @override
  String get supportPending => 'Aguardando a loja…';

  @override
  String get supportPurchased => 'Obrigado pelo seu apoio!';

  @override
  String get supportRestored => 'Compra restaurada. Obrigado!';

  @override
  String get supportNothingToRestore =>
      'Nenhuma compra para restaurar nesta conta da loja.';

  @override
  String get supportFailed => 'A loja informou um problema. Tente mais tarde.';

  @override
  String get linkFailed => 'Não foi possível abrir o link.';

  @override
  String get helpSection => 'Ajuda';

  @override
  String get helpAndTips => 'Ajuda e dicas';

  @override
  String get helpNoTips => 'Ainda não há dicas para este app.';

  @override
  String get aboutSection => 'Sobre';

  @override
  String get version => 'Versão';

  @override
  String get collectsNoData => 'Este app não coleta nenhum dado.';

  @override
  String get licence => 'Licença';

  @override
  String get licenceValue => 'Apache 2.0, livre e de código aberto';

  @override
  String get sourceCode => 'Código-fonte';

  @override
  String get openSourceLicences => 'Licenças de código aberto';

  @override
  String get licencesPackages => 'Software';

  @override
  String get licencesAssets => 'Sons, imagens e outros arquivos';

  @override
  String get licencesLoading => 'Carregando licenças…';

  @override
  String assetCredit(String author, String licence) {
    return '$author · $licence';
  }

  @override
  String get privacy => 'Privacidade';

  @override
  String get privacyNoData =>
      'Este app não coleta nenhum dado. Não tem anúncios, contas, análises nem rastreamento.';

  @override
  String get privacyOnDevice =>
      'O que você digita e suas configurações ficam neste celular. Suas configurações podem fazer parte do backup do próprio celular, que você controla.';

  @override
  String get privacyPurchases =>
      'A compra opcional é feita pelo Google Play ou pela App Store. Este app só fica sabendo se você é apoiador.';

  @override
  String get privacyDiagnostics =>
      'O diagnóstico guarda mensagens recentes do app na memória deste celular. Nada é enviado. Você mesmo pode copiá-las para relatar um problema.';

  @override
  String get diagnostics => 'Diagnóstico';

  @override
  String get diagnosticsIntro =>
      'Mensagens recentes do app, guardadas só na memória deste celular. Nada é enviado. Copie-as para incluir num relato de problema.';

  @override
  String get diagnosticsEmpty => 'Ainda não há mensagens.';

  @override
  String get diagnosticsCopy => 'Copiar';

  @override
  String get diagnosticsCopied => 'Copiado';

  @override
  String get diagnosticsCopyFailed => 'Não foi possível copiar. Tente de novo.';

  @override
  String get supportCardTitle => 'Apoie este app';

  @override
  String supportCardMessage(String appName) {
    return '$appName é gratuito, sem anúncios e sem rastreamento. Uma compra única apoia o desenvolvimento. Nada muda, seja qual for a sua escolha.';
  }

  @override
  String get supportCardAnnouncement => 'Apoie este app, cartão';

  @override
  String get noThanks => 'Não, obrigado';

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
    return '$first e $second';
  }

  @override
  String durationJoin3(String first, String second, String third) {
    return '$first, $second e $third';
  }

  @override
  String timeLeft(String time) {
    return 'Tempo restante: $time';
  }

  @override
  String get transportStart => 'Iniciar';

  @override
  String get transportPause => 'Pausar';

  @override
  String get transportResume => 'Retomar';

  @override
  String get transportStop => 'Parar';

  @override
  String get transportSkip => 'Pular para o próximo';

  @override
  String get transportBack => 'Voltar ao início';

  @override
  String stepperDecrease(String name) {
    return 'Diminuir $name';
  }

  @override
  String stepperIncrease(String name) {
    return 'Aumentar $name';
  }

  @override
  String get volume => 'Volume';

  @override
  String volumePercent(int percent) {
    return '$percent%';
  }

  @override
  String volumeSpoken(int percent) {
    return '$percent por cento';
  }

  @override
  String get volumeTest => 'Testar';

  @override
  String textFieldClear(String name) {
    return 'Limpar $name';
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
      other: 'Restam $count caracteres',
      one: 'Resta 1 caractere',
      zero: 'Restam 0 caracteres',
    );
    return '$_temp0';
  }

  @override
  String get color => 'Cor';

  @override
  String get colorCustom => 'Cor personalizada';

  @override
  String colorCustomName(String color) {
    return 'Personalizada ($color)';
  }

  @override
  String colorFamily(String family) {
    String _temp0 = intl.Intl.selectLogic(family, {
      'red': 'vermelho',
      'orange': 'laranja',
      'yellow': 'amarelo',
      'green': 'verde',
      'teal': 'verde-azulado',
      'blue': 'azul',
      'purple': 'roxo',
      'pink': 'rosa',
      'gray': 'cinza',
      'black': 'preto',
      'white': 'branco',
      'other': 'cor',
    });
    return '$_temp0';
  }

  @override
  String get colorHue => 'Matiz';

  @override
  String get colorSaturation => 'Saturação';

  @override
  String get colorBrightness => 'Brilho';

  @override
  String colorDegrees(int degrees) {
    return '$degrees°';
  }

  @override
  String colorHueSpoken(int degrees, String color) {
    return '$degrees graus, $color';
  }

  @override
  String get colorOcean => 'Oceano';

  @override
  String get colorLagoon => 'Laguna';

  @override
  String get colorSage => 'Sálvia';

  @override
  String get colorSand => 'Areia';

  @override
  String get colorSunset => 'Pôr do sol';

  @override
  String get colorRose => 'Rosa';

  @override
  String get colorLavender => 'Lavanda';

  @override
  String get colorSlate => 'Ardósia';
}
