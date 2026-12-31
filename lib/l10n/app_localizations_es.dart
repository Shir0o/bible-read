// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Reto de Lectura Bíblica';

  @override
  String planDayListDayLabel(int day) {
    return 'DÍA $day';
  }

  @override
  String get planDayListSetTag => 'AJUSTADO';

  @override
  String planDayListFewerOnDay(int day) {
    return 'Un capítulo menos el día $day';
  }

  @override
  String planDayListMoreOnDay(int day) {
    return 'Un capítulo más el día $day';
  }

  @override
  String get scheduleItemTileEdit => 'Editar';

  @override
  String get scheduleItemTileDelete => 'Eliminar';

  @override
  String get rebuildConfirmTitle => '¿Reprogramar para todos?';

  @override
  String rebuildConfirmLeadInFinishing(String start, int days, String finish) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días de lectura',
      one: '1 día de lectura',
    );
    return 'El plan continúa en $start, con $_temp0 por delante, hasta el $finish.';
  }

  @override
  String get rebuildConfirmEveryone =>
      'Esto cambia las fechas para todos los miembros del grupo.';

  @override
  String get rebuildConfirmMarksKept =>
      'Los capítulos ya leídos siguen marcados.';

  @override
  String rebuildConfirmMarksKeptLike(String example) {
    return 'Los capítulos ya leídos siguen marcados, como $example.';
  }

  @override
  String get rebuildConfirmCancel => 'Cancelar';

  @override
  String get rebuildConfirmAccept => 'Reprogramar';

  @override
  String rebuildConfirmOneBookLeaving(int count, String book) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capítulos de $book salen del plan.',
      one: '1 capítulo de $book sale del plan.',
    );
    return '$_temp0';
  }

  @override
  String rebuildConfirmBookChapters(int count, String book) {
    return '$count de $book';
  }

  @override
  String rebuildConfirmBooksLeaving(String items, String last) {
    return '$items y $last salen del plan.';
  }

  @override
  String get schedulePreviewOneReading => '1 lectura';

  @override
  String schedulePreviewReadingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lecturas',
      one: '1 lectura',
    );
    return '$_temp0';
  }

  @override
  String schedulePreviewPerWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '~$count lecturas por semana',
      one: '~1 lectura por semana',
    );
    return '$_temp0';
  }

  @override
  String schedulePreviewEarlierHidden(int count) {
    return '$count anteriores';
  }

  @override
  String schedulePreviewLaterHidden(int count) {
    return '$count más';
  }

  @override
  String get schedulePreviewViewFull => 'Ver calendario completo';

  @override
  String get schedulePreviewOnTrack => 'Al día';

  @override
  String schedulePreviewToRevisit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lecturas pendientes',
      one: '1 lectura pendiente',
    );
    return '$_temp0';
  }

  @override
  String schedulePreviewSummary(int count, String pace) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lecturas',
      one: '1 lectura',
    );
    return '$_temp0 · $pace';
  }

  @override
  String schedulePreviewDateRange(String start, String end, String year) {
    return '$start – $end de $year';
  }

  @override
  String scheduleViewPaceWeekly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lecturas por semana',
      one: '1 lectura por semana',
    );
    return '$_temp0';
  }

  @override
  String scheduleViewPaceDaily(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lecturas al día',
      one: '1 lectura al día',
    );
    return '$_temp0';
  }

  @override
  String get scheduleViewToday => 'Hoy';

  @override
  String get scheduleViewThisWeek => 'Esta semana';

  @override
  String get scheduleViewCurrent => 'Actual';

  @override
  String get scheduleViewJumpToToday => 'Ir a hoy';

  @override
  String get scheduleViewJumpToCurrent => 'Ir a la actual';

  @override
  String get scheduleViewScrollToTop => 'Ir arriba';

  @override
  String scheduleViewProgress(int done, int total) {
    return '$done de $total leídas';
  }

  @override
  String get scheduleViewCatchUpTitle => 'Ponte al día a tu ritmo';

  @override
  String get scheduleViewCatchUpBody =>
      'Siguen aquí cuando estés listo, en cualquier orden y sin prisa.';

  @override
  String scheduleViewToRevisit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lecturas pendientes',
      one: '1 lectura pendiente',
    );
    return '$_temp0';
  }

  @override
  String get scheduleViewCatchUpHint =>
      'Toca cualquier día abajo para marcarlo como leído, en cualquier orden.';

  @override
  String get scheduleViewJump => 'Ir';

  @override
  String get scheduleViewInStep => 'Vas al ritmo de tu grupo.';

  @override
  String get scheduleViewFullSchedule => 'Calendario completo';

  @override
  String get scheduleViewTapToMark => 'Toca un día para marcarlo';

  @override
  String get scheduleViewEmpty => 'Elige libros para generar un calendario.';

  @override
  String get scheduleViewMarkMonth => 'Marcar mes';

  @override
  String scheduleViewWithGroupCaption(String label) {
    return '$label · CON EL GRUPO';
  }

  @override
  String get scheduleViewToRevisitCaption => 'PENDIENTE';

  @override
  String get scheduleViewReadCaption => 'Leída';

  @override
  String get bookPickerTitle => 'Elige libros';

  @override
  String get bookPickerClear => 'Borrar';

  @override
  String get bookPickerClose => 'Cerrar';

  @override
  String get bookPickerSearchHint => 'Busca un libro';

  @override
  String get bookPickerSectionLaw => 'La Ley';

  @override
  String get bookPickerSectionHistory => 'Históricos';

  @override
  String get bookPickerSectionPoetry => 'Poéticos';

  @override
  String get bookPickerSectionProphets => 'Profetas';

  @override
  String get bookPickerSectionGospelsActs => 'Evangelios y Hechos';

  @override
  String get bookPickerSectionPaulsLetters => 'Cartas de Pablo';

  @override
  String get bookPickerSectionOtherLetters => 'Otras cartas y Apocalipsis';

  @override
  String get bookPickerSetOldTestament => 'Antiguo Testamento';

  @override
  String get bookPickerSetNewTestament => 'Nuevo Testamento';

  @override
  String get bookPickerSetGospels => 'Evangelios';

  @override
  String bookPickerBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count libros',
      one: '1 libro',
    );
    return '$_temp0';
  }

  @override
  String bookPickerChapterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capítulos',
      one: '1 capítulo',
    );
    return '$_temp0';
  }

  @override
  String bookPickerSelectionSummary(String books, String chapters) {
    return '$books · $chapters';
  }

  @override
  String get bookPickerBibleOrder => 'Se leen en el orden de la Biblia';

  @override
  String get bookPickerDone => 'Listo';

  @override
  String get bookPickerRemoveAll => 'Quitar todos';

  @override
  String get bookPickerAddAll => 'Agregar todos';

  @override
  String get createPlanNameGroupPrompt => 'Ponle nombre a tu grupo.';

  @override
  String get createPlanEnterTitlePrompt => 'Escribe un título para el plan.';

  @override
  String createPlanErrorSaving(String error) {
    return 'Error al guardar el plan: $error';
  }

  @override
  String createPlanErrorCreating(String error) {
    return 'Error al crear el plan: $error';
  }

  @override
  String get createPlanFullScheduleTitle => 'Calendario completo';

  @override
  String get createPlanPreviewTitle => 'Vista previa';

  @override
  String createPlanStartToday(String date) {
    return 'Hoy, $date';
  }

  @override
  String get createPlanEditTitle => 'Editar plan';

  @override
  String get createPlanNewTitle => 'Nuevo plan';

  @override
  String get createPlanSectionAudience => 'Quién lee';

  @override
  String get createPlanSectionName => 'Nombre';

  @override
  String get createPlanSectionWhatToRead => 'Qué leer';

  @override
  String get createPlanSectionPace => 'Ritmo';

  @override
  String get createPlanSectionDayOne => 'Primer día';

  @override
  String get createPlanSaveChanges => 'Guardar cambios';

  @override
  String get createPlanStartGroupPlan => 'Empezar plan de grupo';

  @override
  String get createPlanStartPlan => 'Empezar plan';

  @override
  String get createPlanJustYou => 'Solo tú';

  @override
  String get createPlanJustYouSubtitle => 'Tu propio ritmo y progreso';

  @override
  String get createPlanWithGroup => 'Con un grupo';

  @override
  String get createPlanWithGroupSubtitle => 'Un mismo calendario para todos';

  @override
  String get createPlanInviteNote =>
      'Al empezar, recibirás un enlace y un código para invitar a otros.';

  @override
  String get createPlanGroupNameHint => 'p. ej., Grupo del jueves en la mañana';

  @override
  String get createPlanTitleHint => 'p. ej., Caminar diario';

  @override
  String get createPlanGroupNameHelper =>
      'Los miembros lo verán como el nombre del grupo.';

  @override
  String get createPlanInOrder => 'En orden';

  @override
  String get createPlanInOrderSubtitle => 'De Génesis a Apocalipsis';

  @override
  String get createPlanBalanced => 'Equilibrado';

  @override
  String get createPlanBalancedSubtitle =>
      'Antiguo y Nuevo Testamento cada día';

  @override
  String get createPlanThreeOneNew => '3 del Antiguo, 1 del Nuevo';

  @override
  String get createPlanThreeOneNewSubtitle => 'Un reparto diario fijo';

  @override
  String get createPlanOldTestament => 'Antiguo Testamento';

  @override
  String get createPlanOldTestamentSubtitle => 'De Génesis a Malaquías';

  @override
  String get createPlanNewTestament => 'Nuevo Testamento';

  @override
  String get createPlanNewTestamentSubtitle => 'De Mateo a Apocalipsis';

  @override
  String get createPlanChooseBooks => 'Elegir libros';

  @override
  String get createPlanChooseBooksSubtitle => 'Elige exactamente qué leer';

  @override
  String createPlanBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count libros',
      one: '1 libro',
    );
    return '$_temp0';
  }

  @override
  String createPlanChaptersScheduled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capítulos programados',
      one: '1 capítulo programado',
    );
    return '$_temp0';
  }

  @override
  String createPlanBooksSummary(String books, String chapters) {
    return '$books · $chapters';
  }

  @override
  String get createPlanChangeBooks => 'Cambiar libros';

  @override
  String get createPlanPaceBy => 'Ritmo por';

  @override
  String get createPlanLength => 'Duración';

  @override
  String get createPlanChaptersADay => 'Capítulos al día';

  @override
  String get createPlanOneChapterFewer => 'Un capítulo menos';

  @override
  String get createPlanOneChapterMore => 'Un capítulo más';

  @override
  String createPlanLengthDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return '$_temp0';
  }

  @override
  String get createPlanShorter => 'Más corto';

  @override
  String get createPlanLonger => 'Más largo';

  @override
  String get createPlanFixedScheduleNote =>
      'Para completar este calendario en un año, debes leer tres capítulos del AT seis días y un capítulo del NT cinco días. Elige otro tipo de calendario para escoger los días.';

  @override
  String get createPlanReadingDays => 'Días de lectura';

  @override
  String get createPlanDayLetterSun => 'D';

  @override
  String get createPlanDayLetterMon => 'L';

  @override
  String get createPlanDayLetterTue => 'M';

  @override
  String get createPlanDayLetterWed => 'M';

  @override
  String get createPlanDayLetterThu => 'J';

  @override
  String get createPlanDayLetterFri => 'V';

  @override
  String get createPlanDayLetterSat => 'S';

  @override
  String get createPlanDaySunday => 'domingo';

  @override
  String get createPlanDayMonday => 'lunes';

  @override
  String get createPlanDayTuesday => 'martes';

  @override
  String get createPlanDayWednesday => 'miércoles';

  @override
  String get createPlanDayThursday => 'jueves';

  @override
  String get createPlanDayFriday => 'viernes';

  @override
  String get createPlanDaySaturday => 'sábado';

  @override
  String get createPlanStartDate => 'Fecha de inicio';

  @override
  String createPlanDayLabel(int day) {
    return 'DÍA $day';
  }

  @override
  String get createPlanViewFullSchedule => 'Ver calendario completo';

  @override
  String createPlanPreviewLine(int days, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días de lectura',
      one: '1 día de lectura',
    );
    return '$_temp0 · termina el $date';
  }

  @override
  String readStatusStreakFreezesLeft(int count) {
    return 'Protecciones de racha restantes: $count';
  }

  @override
  String get readStatusAboutStreakFreezes =>
      'Acerca de las protecciones de racha';

  @override
  String get readStatusStreakFreezesInfo =>
      'Cada mes incluye dos créditos de gracia automáticos para proteger un día sin lectura. Cada racha de 15 días te da un crédito extra.';

  @override
  String get readStatusOk => 'Aceptar';

  @override
  String catchUpReadingsBehind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lecturas atrasadas',
      one: '1 lectura atrasada',
    );
    return '$_temp0';
  }

  @override
  String get catchUpOnTrack => 'Vas al día';

  @override
  String get catchUpViewSchedule => 'Ver tu calendario';

  @override
  String get catchUpBehindSubtitle =>
      'Ponte al día en cualquier orden, sin prisa';

  @override
  String readThroughSemanticsLabel(String scope, String ordinal) {
    return 'Terminaste el $scope por $ordinal vez';
  }

  @override
  String readThroughLapEyebrow(String scope, int lap) {
    return '$scope · VUELTA $lap';
  }

  @override
  String get readThroughKeepIt => 'Listo';

  @override
  String get readThroughTheOldTestament => 'El Antiguo Testamento';

  @override
  String get readThroughTheNewTestament => 'El Nuevo Testamento';

  @override
  String readThroughHeadline(String what, String lapKey, int lap) {
    String _temp0 = intl.Intl.selectLogic(
      lapKey,
      {
        'first': '$what,\nde principio a fin.',
        'second': '$what,\npor segunda vez.',
        'third': '$what,\npor tercera vez.',
        'fourth': '$what,\npor cuarta vez.',
        'fifth': '$what,\npor quinta vez.',
        'sixth': '$what,\npor sexta vez.',
        'seventh': '$what,\npor séptima vez.',
        'eighth': '$what,\npor octava vez.',
        'ninth': '$what,\npor novena vez.',
        'tenth': '$what,\npor décima vez.',
        'other': '$what,\npor $lap.ª vez.',
      },
    );
    return '$_temp0';
  }

  @override
  String get readThroughOneMoreTime => 'Es una vuelta más.';

  @override
  String readThroughSoloFooter(int count, String label) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vueltas más al $label y se completan Biblias enteras.',
      one: 'Un $label más y se completa una Biblia.',
    );
    return '$_temp0';
  }

  @override
  String get readThroughScopeOldTestament => 'Antiguo Testamento';

  @override
  String get readThroughScopeNewTestament => 'Nuevo Testamento';

  @override
  String get readThroughScopeWholeBible => 'Biblia completa';

  @override
  String readThroughOrdinal(int n, String suffix) {
    String _temp0 = intl.Intl.selectLogic(
      suffix,
      {
        'other': '$n.ª',
      },
    );
    return '$_temp0';
  }

  @override
  String readThroughWholeBibleEyebrow(String ordinal) {
    return 'Y TU $ordinal BIBLIA COMPLETA';
  }

  @override
  String get readThroughPairedOff => 'Los dos testamentos ya forman un par.';

  @override
  String readThroughTally(int nt, int ot, int bible) {
    String _temp0 = intl.Intl.pluralLogic(
      nt,
      locale: localeName,
      other: '$nt Nuevos Testamentos',
      one: '1 Nuevo Testamento',
    );
    String _temp1 = intl.Intl.pluralLogic(
      ot,
      locale: localeName,
      other: '$ot Antiguos',
      one: '1 Antiguo',
    );
    String _temp2 = intl.Intl.pluralLogic(
      bible,
      locale: localeName,
      other: '$bible vueltas completas',
      one: 'una vuelta completa',
    );
    return '$_temp0, $_temp1 — eso suma $_temp2.';
  }

  @override
  String get readThroughSkeletonTimesThrough => 'Lecturas completas';

  @override
  String get nudgePresetThinkingOfYou =>
      'Pensando en ti hoy, sin presión. Nos alegra que estés en esto con nosotros.';

  @override
  String get nudgePresetSavedYouASeat =>
      'Te guardamos un lugar en la mesa. Lee con nosotros cuando quieras.';

  @override
  String get nudgePresetGentleWave =>
      'Solo un saludo amable. La Palabra permanece, y nosotros también.';

  @override
  String nudgeAlreadySent(String name) {
    return 'Ya animaste a $name hoy.';
  }

  @override
  String get nudgeSendFailed =>
      'No se pudo enviar tu ánimo. Inténtalo de nuevo.';

  @override
  String nudgeSentTo(String name) {
    return 'Enviaste ánimo a $name';
  }

  @override
  String get nudgeSentBody =>
      'Acaba de llegar una nota amable. Sin presión para nadie, ni para ti.';

  @override
  String get nudgeDone => 'Listo';

  @override
  String nudgeTitle(String name) {
    return 'Animar a $name';
  }

  @override
  String get nudgeSubtitle => 'Envía un saludo de ánimo';

  @override
  String get nudgeExplainer =>
      'Animar es un toque suave en el hombro, nunca un recordatorio de lo que se perdieron.';

  @override
  String get nudgeSending => 'Enviando…';

  @override
  String get nudgeSend => 'Enviar ánimo';

  @override
  String burstUndoReadingsMarked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lecturas marcadas como leídas',
      one: 'Lectura marcada como leída',
    );
    return '$_temp0';
  }

  @override
  String get burstUndoUndo => 'Deshacer';

  @override
  String get statusRefreshRefreshing => 'Actualizando...';

  @override
  String get statusRefreshSuccess => 'Actualizado correctamente';

  @override
  String get statusRefreshFailed => 'No se pudo actualizar';

  @override
  String get statusRefreshRelease => 'Suelta para actualizar';

  @override
  String get statusRefreshPull => 'Desliza para actualizar';

  @override
  String get syncSheetTitle => 'Terminaste la lectura de hoy';

  @override
  String get syncSheetSubtitle => 'Una pregunta, solo esta vez';

  @override
  String get syncSheetBody =>
      'Cuando termines una lectura de un plan, ¿también debe contar como que estuviste presente ese día? Tu hábito diario puede ir por su cuenta; esto solo te ahorra el segundo toque. (Marcar “Leí hoy” por sí solo nunca avanza un plan.)';

  @override
  String get syncSheetSettingsHint =>
      'Puedes cambiarlo cuando quieras en Ajustes › La lectura cuenta como estar presente.';

  @override
  String get syncSheetConfirm => 'Sí, que cuente como presente';

  @override
  String get syncSheetKeepSeparate => 'Mantenerlos separados';

  @override
  String get ambientSyncSavedLocallySemantics =>
      'Cambios guardados en el dispositivo, sin conexión';

  @override
  String get ambientSyncAllSyncedSemantics => 'Todos los cambios sincronizados';

  @override
  String get ambientSyncSavedLocally => 'Guardado localmente';

  @override
  String get ambientSyncAllSynced => 'Todo sincronizado';

  @override
  String get syncingIndicatorSyncing => 'Sincronizando...';

  @override
  String get checkInTitle => '¿Leíste hoy?';

  @override
  String get checkInIRead => 'LEÍ';

  @override
  String checkInDaysShownUp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'días presente',
      one: 'día presente',
    );
    return '$_temp0';
  }

  @override
  String get checkInThankYou => 'Gracias por estar aquí';

  @override
  String get checkInDone => 'Listo';

  @override
  String get checkInDismiss => 'Cerrar registro de lectura';

  @override
  String get homeUndoDailyReadingFailed =>
      'No se pudo deshacer la lectura de hoy. Inténtalo de nuevo.';

  @override
  String get homeMarkReadingFailed =>
      'No se pudo marcar la lectura. Inténtalo de nuevo.';

  @override
  String get homeUpdateReadingFailed =>
      'No se pudo actualizar la lectura. Inténtalo de nuevo.';

  @override
  String get homeLikeReadingFailed =>
      'No se pudo dar me gusta a la lectura. Inténtalo de nuevo.';

  @override
  String get homeUnlikeReadingFailed =>
      'No se pudo quitar el me gusta. Inténtalo de nuevo.';

  @override
  String homeDateEyebrow(String weekday, String month, int day) {
    return '$weekday · $day DE $month';
  }

  @override
  String get homeGreetingMorning => 'Buenos días';

  @override
  String get homeGreetingAfternoon => 'Buenas tardes';

  @override
  String get homeGreetingEvening => 'Buenas noches';

  @override
  String get homeUserNotSignedIn => 'No has iniciado sesión.';

  @override
  String get homeTodaysReading => 'Lectura de hoy';

  @override
  String get homeSchedule => 'Calendario';

  @override
  String get homeInStepWithGroup => 'Al ritmo de tu grupo';

  @override
  String get homeOnTrack => 'Vas al día';

  @override
  String get homeAlsoCountsAsShowingUp => 'También cuenta como presente hoy';

  @override
  String homeDoneOfTotalRead(int done, int total) {
    return '$done de $total leídas';
  }

  @override
  String homeReadConfirmation(String reference) {
    return 'Leído · $reference';
  }

  @override
  String get homeMarkAsRead => 'Marcar como leído';

  @override
  String homeTogether(String name) {
    return '$name · juntos';
  }

  @override
  String get homeRestDay => 'Día de descanso';

  @override
  String get homeViewSchedule => 'Ver calendario';

  @override
  String get homeReadWithYourGroupAction => 'Leer con tu grupo';

  @override
  String get homeReadWithYourGroupDone => 'Leído con tu grupo';

  @override
  String get homePlanEndedFinishAtYourPace =>
      'Plan finalizado · termínalo a tu ritmo';

  @override
  String homeEndedOn(String date) {
    return 'terminó el $date';
  }

  @override
  String homeWrapUpBody(int remaining, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other:
          'Quedan $remaining lecturas de $total. El plazo terminó, pero se queda aquí hasta que acabes, sin prisa.',
      one:
          'Queda 1 lectura de $total. El plazo terminó, pero se queda aquí hasta que acabes, sin prisa.',
    );
    return '$_temp0';
  }

  @override
  String get homeKeepReading => 'Seguir leyendo';

  @override
  String get homeAdjustPace => 'Ajustar ritmo';

  @override
  String homeMiniStatusWithRef(String lead, String reference) {
    return '$lead · $reference';
  }

  @override
  String get homeMiniStatusToday => 'Hoy';

  @override
  String homeMiniStatusBehind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count atrasadas',
      one: '1 atrasada',
    );
    return '$_temp0';
  }

  @override
  String homeMiniStatusEnded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Terminado · quedan $count lecturas',
      one: 'Terminado · queda 1 lectura',
    );
    return '$_temp0';
  }

  @override
  String get homeMiniStatusOnTrack => 'Al día';

  @override
  String get homeStartReadingPlan => 'Empieza un plan de lectura';

  @override
  String get homeStartReadingPlanSubtitle =>
      'Opcional: un ritmo tranquilo para leer, por tu cuenta o en grupo.';

  @override
  String get homePresenceBeFirst => 'Lee esto antes que nadie';

  @override
  String homePresenceReadToday(String names, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$names leyeron hoy',
      one: '$names leyó hoy',
    );
    return '$_temp0';
  }

  @override
  String homePresenceReadTodayWithOthers(String names, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: '$names y $others más leyeron hoy',
      one: '$names y 1 más leyeron hoy',
    );
    return '$_temp0';
  }

  @override
  String get bibleProgressTitle => 'Biblioteca bíblica';

  @override
  String get bibleProgressCategoryPentateuch => 'Pentateuco';

  @override
  String get bibleProgressCategoryHistory => 'Historia';

  @override
  String get bibleProgressCategoryPoetry => 'Poesía';

  @override
  String get bibleProgressCategoryProphecy => 'Profecía';

  @override
  String get bibleProgressCategoryGospelsActs => 'Evangelios y Hechos';

  @override
  String get bibleProgressCategoryEpistles => 'Epístolas';

  @override
  String bibleProgressBooksThisLap(int count) {
    return '$count de 66 libros en esta vuelta.';
  }

  @override
  String get bibleProgressReadThisLap => 'Leído en esta vuelta';

  @override
  String get bibleProgressReadEarlierLap => 'Leído en una vuelta anterior';

  @override
  String get bibleProgressNotReadYet => 'Sin leer';

  @override
  String bibleProgressLapHeader(int oldLap, int newLap) {
    return 'ANTIGUO TESTAMENTO: VUELTA $oldLap  ·  NUEVO TESTAMENTO: VUELTA $newLap';
  }

  @override
  String bibleProgressWholeBibleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'La has leído completa $count veces',
      one: 'La has leído completa una vez',
      zero: 'Leyéndola poco a poco',
    );
    return '$_temp0';
  }

  @override
  String get bibleProgressOf66Books => 'de 66 libros';

  @override
  String get planDetailWhenStart => '¿Cuándo quieres empezar?';

  @override
  String get planDetailStartToday => 'Empezar hoy';

  @override
  String get planDetailStartJan1 => 'Empezar el 1 de enero';

  @override
  String get planDetailStartJan1Subtitle => 'Ponte al día o únete tarde';

  @override
  String get planDetailPickDate => 'Elegir una fecha';

  @override
  String get planDetailPickDateSubtitle => 'Elige tu propia fecha de inicio';

  @override
  String get planDetailCadenceToday => 'Hoy';

  @override
  String get planDetailCadenceThisWeek => 'Esta semana';

  @override
  String get planDetailSharedPlan => 'Plan compartido';

  @override
  String planDetailReadersOnSchedule(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lectores en este calendario',
      one: '1 lector en este calendario',
    );
    return '$_temp0';
  }

  @override
  String get planDetailAdjustPace => 'Ajustar ritmo';

  @override
  String planDetailError(String error) {
    return 'Error: $error';
  }

  @override
  String get planDetailNoSchedule => 'No hay calendario disponible';

  @override
  String get planDetailReadStatusFailed =>
      'No se pudo actualizar el estado de lectura';

  @override
  String get planDetailProgressFailed =>
      'No se pudo actualizar tu progreso. Inténtalo de nuevo.';

  @override
  String get planDetailStartThisPlan => 'Empezar este plan';

  @override
  String get planDetailFullSchedule => 'Calendario completo';

  @override
  String planDetailDayNumber(int day) {
    return 'Día $day';
  }

  @override
  String planDetailWithYourGroup(String cadence) {
    return '$cadence · con tu grupo';
  }

  @override
  String get planDetailBeFirst => 'Sé el primero en leer esto';

  @override
  String planDetailPresenceOne(String name) {
    return '$name ya leyó';
  }

  @override
  String planDetailPresenceTwo(String first, String second) {
    return '$first y $second ya leyeron';
  }

  @override
  String planDetailPresenceMore(String first, String second, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas más',
      one: '1 persona más',
    );
    return '$first, $second y $_temp0 ya leyeron';
  }

  @override
  String get planDetailReadWithGroup => 'Lo leí con el grupo';

  @override
  String get planDetailReadWithGroupToday => 'Hoy leíste con tu grupo.';

  @override
  String get planDetailUndo => 'Deshacer';

  @override
  String get plansHubPinFailed => 'No se pudo actualizar tu fijado';

  @override
  String plansHubDeletePlanTitle(String title) {
    return '¿Eliminar “$title”?';
  }

  @override
  String get plansHubDeletePlanBody =>
      'Esto quita el plan de tu lista de lectura. Los capítulos que ya leíste se quedan en tu historial.';

  @override
  String get plansHubCancel => 'Cancelar';

  @override
  String get plansHubDelete => 'Eliminar';

  @override
  String get plansHubLeave => 'Salir';

  @override
  String plansHubDeletePlanFailed(String title) {
    return 'No se pudo eliminar \"$title\". Inténtalo de nuevo.';
  }

  @override
  String plansHubDeleteGroupTitle(String name) {
    return '¿Eliminar “$name”?';
  }

  @override
  String plansHubLeaveGroupTitle(String name) {
    return '¿Salir de “$name”?';
  }

  @override
  String get plansHubDeleteGroupBody =>
      'El plan termina para todos y se quita de su lista de lectura. Los capítulos ya leídos se quedan en el historial de cada uno.';

  @override
  String get plansHubLeaveGroupBody => 'El plan sigue para los demás.';

  @override
  String plansHubDeleteGroupFailed(String name) {
    return 'No se pudo eliminar \"$name\". Inténtalo de nuevo.';
  }

  @override
  String plansHubLeaveGroupFailed(String name) {
    return 'No se pudo salir de \"$name\". Inténtalo de nuevo.';
  }

  @override
  String get plansHubOnYourOwn => 'Por tu cuenta';

  @override
  String get plansHubTogether => 'Juntos';

  @override
  String get plansHubOnTrack => 'Vas al día';

  @override
  String get plansHubContinue => 'Continuar';

  @override
  String get plansHubAdjustPace => 'Ajustar ritmo';

  @override
  String get plansHubEditPlan => 'Editar plan';

  @override
  String get plansHubDeletePlan => 'Eliminar plan';

  @override
  String get plansHubLeavePlan => 'Salir del plan';

  @override
  String get plansHubMembersAndInvites => 'Miembros e invitaciones';

  @override
  String plansHubReadingTogether(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Leyendo juntos · $count miembros',
      one: 'Leyendo juntos · 1 miembro',
    );
    return '$_temp0';
  }

  @override
  String get plansHubInStepWithGroup => 'Al ritmo de tu grupo';

  @override
  String get plansHubPrimaryOnHome => 'Principal en Inicio';

  @override
  String plansHubPercentComplete(int percent) {
    return '$percent % completado';
  }

  @override
  String plansHubDoneOfTotal(int done, int total) {
    return '$done de $total leídos';
  }

  @override
  String get plansHubEnroll => 'Inscríbete en un plan nuevo';

  @override
  String get plansHubEmptyTitle => 'Aún no tienes planes activos';

  @override
  String get plansHubEmptyBody =>
      'Empieza un plan para darle a tu lectura un ritmo tranquilo.';

  @override
  String get plansHubUnpin => 'Desfijar de Inicio';

  @override
  String get plansHubPin => 'Fijar como principal en Inicio';

  @override
  String get plansHubMoreActions => 'Más acciones';

  @override
  String get plansHubDueToday => 'Para hoy';

  @override
  String get plansHubEnded => 'Terminado';

  @override
  String get plansHubNoOneRead => 'Nadie ha leído aún';

  @override
  String plansHubPresenceOne(String name) {
    return '$name leyó';
  }

  @override
  String plansHubPresenceTwo(String first, String second) {
    return '$first y $second leyeron';
  }

  @override
  String plansHubPresenceMore(String first, String second, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas más',
      one: '1 persona más',
    );
    return '$first, $second y $_temp0 leyeron';
  }

  @override
  String get consistencyCalendarTitle => 'Constancia';

  @override
  String get consistencyCalendarPreviousMonth => 'Mes anterior';

  @override
  String get consistencyCalendarNextMonth => 'Mes siguiente';

  @override
  String get consistencyCalendarMissed => 'Sin leer';

  @override
  String get consistencyCalendarRead => 'Leído';

  @override
  String consistencyCalendarDayLabel(String date, String status) {
    return '$date, $status';
  }

  @override
  String consistencyCalendarTodayLabel(String label) {
    return '$label (hoy)';
  }

  @override
  String consistencyCardDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return '$_temp0';
  }

  @override
  String get consistencyCardCurrentStreak => 'Racha actual';

  @override
  String consistencyCardShownUpIn(String month) {
    return 'Días de lectura en $month';
  }

  @override
  String get readThroughCardTitle => 'Lecturas completas';

  @override
  String get readThroughCardWholeBible => 'Biblia completa';

  @override
  String get readThroughCardOldTestament => 'Antiguo Testamento';

  @override
  String get readThroughCardNewTestament => 'Nuevo Testamento';

  @override
  String get readThroughCardEmpty => 'Termina un testamento y aparecerá aquí.';

  @override
  String readThroughCardLapPercent(int percent) {
    return 'Vuelta actual: $percent por ciento';
  }

  @override
  String get readThroughCardLibrary => 'Biblioteca';

  @override
  String get journeyEyebrow => 'Sigue adelante';

  @override
  String get journeyTitle => 'Camino';

  @override
  String get journeyNewPlan => 'Nuevo plan';

  @override
  String get journeyConsistencySection => 'Constancia';

  @override
  String get journeyReadThroughsSection => 'Lecturas completas';

  @override
  String get journeyRhythmSection => 'Tu ritmo';

  @override
  String rhythmUsualTime(String time) {
    return 'Alrededor de las $time';
  }

  @override
  String get rhythmUsualTimeLabel => 'Tu hora habitual de lectura';

  @override
  String get rhythmVaried => 'Distintas horas del día';

  @override
  String get rhythmVariedLabel =>
      'Tus lecturas no se concentran en una sola hora';

  @override
  String get rhythmTimePending =>
      'Tu hora habitual aparecerá aquí después de una semana de lectura.';

  @override
  String rhythmReminderAt(String time) {
    return 'Tu recordatorio llega a las $time.';
  }

  @override
  String rhythmReminderNow(String time) {
    return 'Tu recordatorio ahora llega a las $time.';
  }

  @override
  String get rhythmReminderOffer =>
      '¿Quieres un recordatorio justo antes de tu hora habitual?';

  @override
  String rhythmReminderMove(String time) {
    return 'Cambiar a las $time';
  }

  @override
  String rhythmReminderSet(String time) {
    return 'Recuérdamelo a las $time';
  }

  @override
  String rhythmReminderWeb(String time) {
    return 'Los recordatorios se configuran en la app del teléfono. Te vendría bien a las $time.';
  }

  @override
  String rhythmDaysAWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alrededor de $count días por semana',
      one: 'Alrededor de 1 día por semana',
    );
    return '$_temp0';
  }

  @override
  String get rhythmAlmostEveryDay => 'Casi todos los días';

  @override
  String get rhythmEveryDay => 'Todos los días';

  @override
  String get rhythmLastWeeks => 'En las últimas 8 semanas';

  @override
  String rhythmSince(String date) {
    return 'Desde el $date';
  }

  @override
  String rhythmSteadiestDay(String day) {
    return 'Eres más constante el $day.';
  }

  @override
  String rhythmSteadiestDays(String first, String second) {
    return 'Eres más constante el $first y el $second.';
  }

  @override
  String rhythmBestMonth(int count, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días en $month',
      one: '1 día en $month',
    );
    return '$_temp0';
  }

  @override
  String get rhythmBestMonthLabel => 'Tu mejor mes';

  @override
  String get rhythmBestMonthSoFar => 'Tu mejor mes hasta ahora';

  @override
  String rhythmBestMonthWithCurrent(String month, int count) {
    return 'Tu mejor mes. $month hasta ahora: $count.';
  }

  @override
  String rhythmDaysIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días de lectura',
      one: '1 día de lectura',
      zero: 'Tu ritmo empieza aquí',
    );
    return '$_temp0';
  }

  @override
  String get rhythmDaysInLabel => 'Tu ritmo va tomando forma';

  @override
  String get adjustPaceFinishMovesLater => 'El final se mueve más tarde';

  @override
  String get adjustPaceFinishStays => 'El final se queda igual';

  @override
  String adjustPaceChaptersADay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capítulos',
      one: '1 capítulo',
    );
    return '$_temp0 por día de lectura';
  }

  @override
  String get adjustPaceDayOneToday => 'El día uno pasa a ser hoy';

  @override
  String adjustPacePreviewWithEnd(String base, String date) {
    return '$base · termina el $date';
  }

  @override
  String get adjustPaceEffectStretch =>
      'Nada se marca como perdido: los días que te faltaron dejan de estar en el calendario.';

  @override
  String adjustPaceEffectKeepFinish(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count días completados siguen leídos; el resto se reparte por igual.',
      one: '1 día completado sigue leído; el resto se reparte por igual.',
    );
    return '$_temp0';
  }

  @override
  String adjustPaceEffectChaptersPerDay(int count, int perDay) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count días completados siguen leídos; los capítulos restantes se leen a $perDay por día de lectura.',
      one:
          '1 día completado sigue leído; los capítulos restantes se leen a $perDay por día de lectura.',
    );
    return '$_temp0';
  }

  @override
  String get adjustPaceEffectBeginAgain =>
      'Tu registro de constancia se queda. El plan empieza de nuevo desde hoy.';

  @override
  String adjustPaceChPerDay(String value) {
    return '$value cap./día';
  }

  @override
  String get adjustPaceStretchTitle => 'Darle más tiempo';

  @override
  String adjustPaceStretchBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'los $count días de lectura atrasados pasan adelante',
      one: 'el día de lectura atrasado pasa adelante',
    );
    return 'Quítate la presión: $_temp0 y el final se aplaza.';
  }

  @override
  String get adjustPaceKeepFinishTitle => 'Mantener el final';

  @override
  String get adjustPaceKeepFinishBody =>
      'Ponte al día leyendo un poco más cada día de lectura hasta la fecha final.';

  @override
  String get adjustPaceChaptersTitle => 'Fijar capítulos al día';

  @override
  String get adjustPaceChaptersBody =>
      'Lee un número fijo de capítulos cada día de lectura hasta terminar el plan.';

  @override
  String get adjustPaceBeginAgainTitle => 'Empezar de nuevo';

  @override
  String get adjustPaceBeginAgainBody =>
      'Vuelve a empezar hoy con las mismas lecturas.';

  @override
  String get adjustPaceTitle => 'Ajustar ritmo';

  @override
  String adjustPaceIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: 'un día',
    );
    return 'Llevas $_temp0 de atraso. Elige cómo ajustar el plan; ninguna opción borra lo que ya leíste.';
  }

  @override
  String get adjustPaceSharedNote =>
      'Este es un plan compartido: tu cambio actualiza el calendario de todo el grupo.';

  @override
  String get adjustPacePreviewChanges => 'Ver cambios';

  @override
  String get adjustPaceDecrease => 'Menos capítulos por día';

  @override
  String get adjustPaceIncrease => 'Más capítulos por día';

  @override
  String adjustPaceChaptersPerDayValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capítulos / día',
      one: '1 capítulo / día',
    );
    return '$_temp0';
  }

  @override
  String get adjustPaceReviewTitle => 'Revisar ajuste';

  @override
  String get adjustPaceRecordKeptReset =>
      'Registro de constancia guardado · El calendario se reinicia';

  @override
  String adjustPaceReadingsKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lecturas completadas se conservan',
      one: '1 lectura completada se conserva',
    );
    return '$_temp0';
  }

  @override
  String get adjustPaceSchedulePreview => 'Vista previa del calendario';

  @override
  String get adjustPaceBack => 'Atrás';

  @override
  String get adjustPaceConfirm => 'Confirmar y aplicar';

  @override
  String get adjustPaceComparisonTitle => 'Comparación de fechas y ritmo';

  @override
  String get adjustPacePreviousPace => 'Ritmo anterior';

  @override
  String get adjustPaceNewPace => 'Nuevo ritmo';

  @override
  String get adjustPacePreviousFinish => 'Final anterior';

  @override
  String get adjustPaceNewFinish => 'Nuevo final';

  @override
  String adjustPaceAppliedPersonal(String title) {
    return 'Ritmo ajustado para \"$title\"';
  }

  @override
  String get adjustPaceFailed =>
      'No se pudo ajustar el ritmo. Inténtalo de nuevo.';

  @override
  String get adjustPaceRescheduledGroup => 'Plan del grupo reprogramado';

  @override
  String adjustPaceRescheduledGroupNamed(String name) {
    return 'Plan del grupo \"$name\" reprogramado';
  }

  @override
  String get readLogViewRemoveAmenFailed =>
      'No se pudo quitar tu Amén. Inténtalo de nuevo.';

  @override
  String get readLogViewAmenSent => 'Amén enviado';

  @override
  String get readLogViewSendAmenFailed =>
      'No se pudo enviar tu Amén. Inténtalo de nuevo.';

  @override
  String get readLogViewLoadError =>
      'No se pudo cargar quién leyó hoy.\nRevisa tu conexión.';

  @override
  String get readLogViewSignInTitle => 'Inicia sesión para ver quién lee hoy';

  @override
  String get readLogViewSignInBody => 'Únete a un grupo y anima a otros.';

  @override
  String get readLogViewEmptyTitle => 'Sé la primera luz de hoy';

  @override
  String get readLogViewEmptyBody => 'Lee tu pasaje y anima a los demás.';

  @override
  String get communityReadingPlanDefault => 'Plan de lectura bíblica';

  @override
  String communityReadingBook(String book) {
    return 'Leyendo $book';
  }

  @override
  String communityReadingBookMore(String book, int count) {
    return 'Leyendo $book y $count más';
  }

  @override
  String get communityEyebrow => 'Juntos';

  @override
  String get communityTitle => 'Círculo';

  @override
  String get communityInviteAction => 'Invitar';

  @override
  String get communityFilterEveryone => 'Todos';

  @override
  String get communityAmenRemoveError =>
      'No se pudo quitar tu Amén. Inténtalo de nuevo.';

  @override
  String get communityAmenSendError =>
      'No se pudo enviar tu Amén. Inténtalo de nuevo.';

  @override
  String get communityReaderFallback => 'Lector';

  @override
  String get communityYou => 'Tú';

  @override
  String communityStatusShownUp(String name) {
    return '$name, ya leyó hoy';
  }

  @override
  String communityStatusNotYet(String name) {
    return '$name, todavía no hoy';
  }

  @override
  String communityStatusNotYetNudge(String name) {
    return '$name, todavía no hoy. Animar';
  }

  @override
  String get communityFeedToday => 'HOY';

  @override
  String get communityFeedYesterday => 'AYER';

  @override
  String get communityFeedDayFormat => 'EEEE d \'de\' MMMM';

  @override
  String get communityFeedEmptyTitle => 'Todavía no hay novedades hoy';

  @override
  String get communityFeedEmptyBody =>
      'Cuando alguien de tu Círculo lea, aparecerá aquí.';

  @override
  String get communityFeedEnd => 'Eso es todo de esta semana';

  @override
  String communityFeedFinishedOldTestament(String name) {
    return '$name terminó el Antiguo Testamento';
  }

  @override
  String communityFeedFinishedNewTestament(String name) {
    return '$name terminó el Nuevo Testamento';
  }

  @override
  String communityFeedFinishedWholeBible(String name) {
    return '$name terminó toda la Biblia';
  }

  @override
  String communityFeedRead(String name, String reading) {
    return '$name leyó $reading';
  }

  @override
  String communityFeedShowedUp(String name) {
    return '$name registró su lectura';
  }

  @override
  String get communityFeedYouLower => 'tú';

  @override
  String communityFeedNamesTwo(String first, String second) {
    return '$first y $second';
  }

  @override
  String communityFeedNamesThree(String first, String second, String third) {
    return '$first, $second y $third';
  }

  @override
  String communityFeedNamesMany(String first, String second, int count) {
    return '$first, $second y $count más';
  }

  @override
  String communityFeedGroupedRead(String who) {
    return '$who leyeron';
  }

  @override
  String communityFeedGroupedReadToday(String who) {
    return '$who leyeron hoy';
  }

  @override
  String get communityMilestoneLabel => 'LOGRO';

  @override
  String get communityAmen => 'Amén';

  @override
  String communityAmenWithCount(int count) {
    return 'Amén, $count';
  }

  @override
  String get communityShareWhichCode =>
      '¿De qué grupo quieres compartir el código?';

  @override
  String get communityBringPeopleIn => 'Invita a más personas';

  @override
  String get communityShareCode => 'Compartir un código';

  @override
  String get communityHaveCode => '¿Tienes un código?';

  @override
  String get communityFindGroup => 'Buscar un grupo';

  @override
  String get communityCreateGroup => 'Crear un grupo';

  @override
  String get communityYourGroups => 'TUS GRUPOS';

  @override
  String communityMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count miembros',
      one: '1 miembro',
    );
    return '$_temp0';
  }

  @override
  String get groupMembersTitle => 'Miembros';

  @override
  String get groupMembersInvitePeople => 'Invitar personas';

  @override
  String get groupMembersLoadFailed => 'No se pudieron cargar los miembros';

  @override
  String groupMembersHeaderCount(int count) {
    return 'Miembros · $count';
  }

  @override
  String groupMembersReadTodayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count leyeron hoy',
      one: '1 leyó hoy',
    );
    return '$_temp0';
  }

  @override
  String get groupMembersYou => 'Tú';

  @override
  String get groupMembersMemberFallback => 'Miembro';

  @override
  String get groupMembersMemberLower => 'miembro';

  @override
  String get groupMembersReadToday => 'Leyó hoy';

  @override
  String get groupMembersNotYetToday => 'Todavía no hoy';

  @override
  String groupMembersManageTooltip(String name) {
    return 'Gestionar a $name';
  }

  @override
  String groupMembersPendingCount(int count) {
    return 'Pendientes · $count';
  }

  @override
  String get groupMembersCancel => 'Cancelar';

  @override
  String get groupMembersReaderFallback => 'Lector';

  @override
  String get groupMembersCancelInviteError =>
      'No se pudo cancelar la invitación';

  @override
  String get groupMembersSendNudge => 'Enviar ánimo';

  @override
  String get groupMembersMakeAdmin => 'Hacer administrador';

  @override
  String get groupMembersRemoveAdmin => 'Quitar rol de administrador';

  @override
  String get groupMembersTransferOwnership => 'Transferir la propiedad';

  @override
  String get groupMembersRemoveFromGroup => 'Quitar del grupo';

  @override
  String get groupMembersTransferTitle => '¿Transferir la propiedad?';

  @override
  String groupMembersTransferBody(String name) {
    return '$name será el nuevo dueño del grupo y tú pasarás a ser administrador. No podrás deshacerlo por tu cuenta.';
  }

  @override
  String get groupMembersThisMember => 'Este miembro';

  @override
  String get groupMembersTransferConfirm => 'Transferir';

  @override
  String get groupMembersRemoveTitle => '¿Quitar al miembro?';

  @override
  String groupMembersRemoveBody(String name) {
    return 'Se quitará a $name del grupo.';
  }

  @override
  String get groupMembersRemoveConfirm => 'Quitar';

  @override
  String get groupMembersRemoveChangeCode => 'Cambiar también el código';

  @override
  String get groupMembersRemoveChangeCodeDetail =>
      'Los códigos y enlaces que ya compartiste dejarán de funcionar.';

  @override
  String get groupMembersRemoveCodeFailed =>
      'Se quitó al miembro, pero no se pudo cambiar el código. Inténtalo de nuevo desde «Invitar personas».';

  @override
  String get groupMembersGenericError => 'Algo salió mal. Inténtalo de nuevo.';

  @override
  String get groupMembersRoleOwner => 'Dueño';

  @override
  String get groupMembersRoleAdmin => 'Administrador';

  @override
  String get groupMembersShareLinkOrCode => 'Comparte un enlace o un código';

  @override
  String get groupMembersGroupSettings => 'Ajustes del grupo';

  @override
  String get groupMembersGroupSettingsDetail =>
      'Nombre, visibilidad, reprogramar';

  @override
  String get groupMembersBadgeOwner => 'DUEÑO';

  @override
  String get groupMembersBadgeAdmin => 'ADMIN';

  @override
  String get groupMembersNudge => 'Animar';

  @override
  String get editGroupLoadFailed =>
      'No se pudieron cargar los ajustes del grupo';

  @override
  String get editGroupNameRequired => 'Ponle un nombre a tu grupo.';

  @override
  String get editGroupSaved => 'Ajustes del grupo guardados';

  @override
  String get editGroupSaveFailed =>
      'No se pudieron guardar los ajustes del grupo';

  @override
  String get editGroupDeleteGroup => 'Eliminar grupo';

  @override
  String get editGroupDeleteBody =>
      'El grupo termina para todos los miembros y se elimina. Los capítulos ya leídos se quedan en el historial de lectura de cada uno.';

  @override
  String get editGroupCancel => 'Cancelar';

  @override
  String get editGroupDeleteConfirm => 'Eliminar';

  @override
  String get editGroupDeleted => 'Grupo eliminado';

  @override
  String get editGroupDeleteFailed => 'No se pudo eliminar el grupo';

  @override
  String get editGroupLeaveGroup => 'Salir del grupo';

  @override
  String get editGroupLeaveBody =>
      'Saldrás de este grupo. El grupo sigue igual para los demás miembros y se borra tu registro de lectura en él.';

  @override
  String get editGroupLeaveConfirm => 'Salir';

  @override
  String get editGroupLeft => 'Saliste del grupo';

  @override
  String get editGroupLeaveFailed => 'No se pudo salir del grupo';

  @override
  String get editGroupTitle => 'Ajustes del grupo';

  @override
  String get editGroupSectionSettings => 'Ajustes del grupo';

  @override
  String get editGroupNameLabel => 'Nombre del grupo';

  @override
  String get editGroupSectionSchedule => 'Calendario';

  @override
  String get editGroupSectionManage => 'Gestionar grupo';

  @override
  String get editGroupPublicTitle => 'Grupo público';

  @override
  String get editGroupPublicDetail =>
      'Aparece en los resultados de búsqueda de grupos';

  @override
  String get editGroupReschedule => 'Reprogramar';

  @override
  String get editGroupRescheduleDetail =>
      'Mueve las fechas para todos los miembros';

  @override
  String get editGroupSaving => 'Guardando...';

  @override
  String get editGroupSaveChanges => 'Guardar cambios';

  @override
  String get shareCodeLoadError =>
      'No se pudo cargar el código. Revisa tu conexión.';

  @override
  String get shareCodeCopied => 'Código copiado';

  @override
  String shareCodeShareText(String groupName, String link) {
    return 'Únete a mi grupo \"$groupName\" en Bible Reading Challenge: $link';
  }

  @override
  String get shareCodeRegenerateTitle => '¿Generar un código nuevo?';

  @override
  String get shareCodeRegenerateBody =>
      'El código actual dejará de funcionar. Quien lo tenga ya no podrá usarlo para unirse.';

  @override
  String get shareCodeCancel => 'Cancelar';

  @override
  String get shareCodeRegenerateConfirm => 'Generar nuevo';

  @override
  String get shareCodeRegenerated =>
      'Nuevo código generado: el anterior ya no funciona';

  @override
  String get shareCodeRegenerateFailed =>
      'No se pudo generar un código nuevo. Inténtalo de nuevo.';

  @override
  String get shareCodeTitle => 'Compartir código';

  @override
  String get shareCodeTryAgain => 'Reintentar';

  @override
  String get shareCodeLabel => 'CÓDIGO PARA UNIRSE AL GRUPO';

  @override
  String shareCodeHint(String groupName) {
    return 'Otras personas pueden ingresar este código para unirse a $groupName.';
  }

  @override
  String get shareCodeShareLink => 'Compartir enlace de invitación';

  @override
  String get shareCodeCopy => 'Copiar código';

  @override
  String get shareCodeRegenerate => 'Generar código nuevo';

  @override
  String get shareCodeOldStops => 'El código anterior deja de funcionar.';

  @override
  String get shareCodeDone => 'Listo';

  @override
  String get joinByCodeTitle => 'Ingresa un código';

  @override
  String get joinByCodeEmpty => 'Ingresa el código que te compartieron.';

  @override
  String get joinByCodeLength => 'Los códigos de grupo tienen 6 caracteres.';

  @override
  String get joinByCodeNotFound =>
      'No encontramos ningún grupo con ese código. Revísalo e inténtalo de nuevo.';

  @override
  String get joinByCodeError => 'Algo salió mal. Inténtalo de nuevo.';

  @override
  String joinByCodeJoined(String groupName) {
    return 'Te uniste a $groupName';
  }

  @override
  String get joinByCodeFieldLabel => 'Código';

  @override
  String get joinByCodeFieldHint => 'Código de grupo de 6 caracteres';

  @override
  String get joinByCodeFind => 'Buscar';

  @override
  String get joinByCodeAlreadyMember => 'Ya estás en este grupo';

  @override
  String get joinByCodeJoin => 'Unirse al grupo';

  @override
  String get emptyGroupTitle => 'Todavía no hay nadie aquí';

  @override
  String get emptyGroupBody =>
      'Tu Círculo son todas las personas con las que compartes un grupo.';

  @override
  String get emptyGroupFindSubtitle =>
      'Únete a un grupo abierto para leer juntos.';

  @override
  String get emptyGroupNoPublic =>
      'No hay grupos públicos disponibles por ahora.';

  @override
  String get groupCardNoReading => 'Sin lectura hoy';

  @override
  String groupCardReading(String chapters) {
    return 'Lectura: $chapters';
  }

  @override
  String get groupCardNoDailyGoal => 'Sin meta diaria';

  @override
  String groupCardDailyGoal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capítulos',
      one: '1 capítulo',
    );
    return 'Meta diaria: leer $_temp0';
  }

  @override
  String groupCardSemantics(String name, String reading, int percent) {
    return 'Grupo $name, $reading, $percent% completado';
  }

  @override
  String get groupCardGroupGoal => 'Meta del grupo';

  @override
  String get groupCardViewSchedule => 'Ver calendario';

  @override
  String groupMembersListCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count miembros',
      one: '1 miembro',
    );
    return '$_temp0';
  }

  @override
  String get groupMembersListNoMembers => 'Sin miembros';

  @override
  String get groupMembersListNotYet => 'Todavía no';

  @override
  String get groupMembersListCompletedTooltip => 'Completó la lectura de hoy';

  @override
  String get groupMembersListNotReadTooltip => 'Todavía no ha leído hoy';

  @override
  String feedCardLikesMore(String names, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas más',
      one: '1 persona más',
    );
    return '$names y $_temp0';
  }

  @override
  String get profileSummaryReaderFallback => 'Lector';

  @override
  String get profileSummaryViewProfile => 'Ver perfil';

  @override
  String get appCheckErrorMessage =>
      'No se pudo verificar Bible Read, así que esto no se completó. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get menuButtonTooltip => 'Menú';

  @override
  String get subHeaderBackTooltip => 'Atrás';

  @override
  String get sunMarkDoneLabel => 'Ya leíste hoy — abrir tu registro';

  @override
  String get sunMarkOpenLabel => 'Registrar la lectura de hoy';

  @override
  String get appHeaderOpenMenu => 'Abrir menú';

  @override
  String get appMenuSettings => 'Ajustes';

  @override
  String get appMenuDefaultName => 'Lector';

  @override
  String appMenuStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return 'Racha de $_temp0';
  }

  @override
  String get appMenuKeepShowingUp => 'Sigue adelante.';

  @override
  String get accountEmailLabel => 'Correo electrónico';

  @override
  String get accountPasswordLabel => 'Contraseña';

  @override
  String get accountHidePassword => 'Ocultar contraseña';

  @override
  String get accountShowPassword => 'Mostrar contraseña';

  @override
  String get loginFormFailed => 'No se pudo iniciar sesión. Revisa tus datos.';

  @override
  String get loginFormSignIn => 'Iniciar sesión';

  @override
  String get signupFormFailed =>
      'No se pudo crear la cuenta. Inténtalo de nuevo.';

  @override
  String get signupFormPasswordsMismatch => 'Las contraseñas no coinciden';

  @override
  String get signupFormConfirmPassword => 'Confirmar contraseña';

  @override
  String get signupFormSignUp => 'Crear cuenta';

  @override
  String get accountSignInFailed =>
      'No se pudo iniciar sesión. Inténtalo de nuevo.';

  @override
  String get accountContinueWithGoogle => 'Continuar con Google';

  @override
  String get guestSheetTitle => 'Lee junto a otros';

  @override
  String get guestSheetBody =>
      'Inicia sesión para unirte a grupos, mantener tu racha y leer junto a otros.';

  @override
  String get guestSheetSignInWithEmail => 'Iniciar sesión con correo';

  @override
  String get guestSheetCreateWithEmail => 'Crear una cuenta con correo';

  @override
  String get guestSheetPreserved =>
      'Se conservarán tu historial de lectura y tu racha.';

  @override
  String get welcomeTitleLine1 => 'Lean juntos,\n';

  @override
  String get welcomeTitleLine2 => 'Crezcan juntos';

  @override
  String get welcomeDescription =>
      'Sigue un plan bíblico con amigos y anímense unos a otros cada día.';

  @override
  String get welcomeStartReading => 'Empezar a leer';

  @override
  String get welcomeHaveAccount => 'Ya tengo una cuenta';

  @override
  String get welcomeCreateAccount => 'Crear una cuenta';

  @override
  String get authSelectionCancelled =>
      'No se completó el inicio de sesión. Inténtalo de nuevo.';

  @override
  String get accountSomethingWentWrong => 'Algo salió mal';

  @override
  String get authSelectionTitle => 'Únete al círculo';

  @override
  String get authSelectionBody =>
      'Crea una cuenta para seguir tu progreso y conectar con tu grupo de lectura.';

  @override
  String get authSelectionSignUpWithEmail => 'Crear cuenta con correo';

  @override
  String get authSelectionHaveAccount => '¿Ya tienes una cuenta? ';

  @override
  String get authSelectionLogIn => 'Inicia sesión';

  @override
  String get loginFillAllFields => 'Completa todos los campos';

  @override
  String get accountInvalidEmail => 'Ingresa un correo electrónico válido';

  @override
  String get loginResetSent =>
      'Te enviamos un correo para restablecer tu contraseña';

  @override
  String get loginResetFailed =>
      'No se pudo enviar el correo. Inténtalo de nuevo.';

  @override
  String get loginWelcomeBack => 'Bienvenido de nuevo';

  @override
  String get loginSubtitle =>
      'Únete a tu círculo en la lectura diaria de las Escrituras';

  @override
  String get loginClear => 'Borrar';

  @override
  String get loginForgotPasswordLabel => 'Olvidé mi contraseña';

  @override
  String get loginForgotPassword => '¿Olvidaste tu contraseña?';

  @override
  String get loginOr => 'O';

  @override
  String get loginNoAccount => '¿No tienes una cuenta? ';

  @override
  String get loginSignUp => 'Crear cuenta';

  @override
  String get loginResetTitle => 'Restablecer contraseña';

  @override
  String get loginResetBody =>
      'Ingresa tu correo y te enviaremos un enlace para restablecer tu contraseña.';

  @override
  String get loginClearEmail => 'Borrar correo';

  @override
  String get accountCancel => 'Cancelar';

  @override
  String get loginSendLink => 'Enviar enlace';

  @override
  String get signupPasswordTooShort =>
      'La contraseña debe tener al menos 6 caracteres';

  @override
  String get signupTitle => 'Crea tu cuenta';

  @override
  String get signupSubtitle => 'Únete a un grupo para empezar a leer juntos.';

  @override
  String get signupFullName => 'Nombre completo';

  @override
  String get signupClearName => 'Borrar nombre';

  @override
  String get signupTermsPrefix =>
      'Al continuar, confirmas que tienes 13 años o más y aceptas nuestros ';

  @override
  String get signupTermsOfService => 'Términos del servicio';

  @override
  String get signupTermsAnd => ' y ';

  @override
  String get signupPrivacyPolicy => 'Política de privacidad';

  @override
  String get signupTermsSuffix => '.';

  @override
  String get signupCreateAccount => 'Crear cuenta';

  @override
  String get signupOrContinueWith => 'O continúa con';

  @override
  String get signupSignInWithGoogle => 'Iniciar sesión con Google';

  @override
  String get shellNavigation => 'Principal';

  @override
  String get shellAccount => 'Tu cuenta y ajustes';

  @override
  String get mainNavToday => 'Hoy';

  @override
  String get mainNavCircle => 'Círculo';

  @override
  String get mainNavPath => 'Camino';

  @override
  String get mainNotificationChannelName => 'Notificaciones';

  @override
  String get settingsUpdatePreferenceFailed =>
      'No se pudo actualizar la preferencia';

  @override
  String get settingsUpdatePreferencesFailed =>
      'No se pudieron actualizar las preferencias';

  @override
  String get settingsAccountDeleted => 'Cuenta eliminada';

  @override
  String get settingsDeleteFailed => 'No se pudo eliminar la cuenta';

  @override
  String get settingsDeleteDialogTitle => '¿Eliminar cuenta?';

  @override
  String get settingsDeleteDialogBody =>
      'Esta acción es permanente. Se eliminarán todos tus datos de lectura, reflexiones y rachas, y saldrás de todos tus grupos de lectura. No se puede deshacer.';

  @override
  String get settingsDelete => 'Eliminar';

  @override
  String get settingsDeleteRequiresRecentLogin =>
      'Por seguridad, cierra sesión y vuelve a iniciarla antes de eliminar tu cuenta.';

  @override
  String get settingsEmailSignIn => 'Iniciar sesión con correo';

  @override
  String get settingsEmailSignUp => 'Crear cuenta con correo';

  @override
  String get settingsGuestReader => 'Lector invitado';

  @override
  String get settingsNoName => 'Sin nombre';

  @override
  String get settingsBackUpTitle => 'Guarda tu lectura';

  @override
  String get settingsGuestSession => 'Sesión de invitado';

  @override
  String get settingsBackUpBody =>
      'Conecta una cuenta para conservar tu racha en todos tus dispositivos y leer junto a tus amigos.';

  @override
  String get settingsLinkAccount => 'Iniciar sesión / Vincular cuenta';

  @override
  String get settingsSignOut => 'Cerrar sesión';

  @override
  String get settingsAppSection => 'Ajustes de la app';

  @override
  String get settingsAutoMarkTitle => 'La lectura cuenta como estar presente';

  @override
  String get settingsAutoMarkBody =>
      'Cuando terminas una lectura de un plan, también cuenta como estar presente ese día. Marcar \"Leí hoy\" por sí solo nunca avanza un plan.';

  @override
  String get settingsUsageMeasurementTitle => 'Compartir totales de uso';

  @override
  String get settingsUsageMeasurementBody =>
      'Envía un recuento diario de aperturas de la app para medir si los cambios de retención ayudan. Solo totales: nunca tus lecturas, reflexiones ni nombres de grupos.';

  @override
  String get settingsNotificationsSection => 'Notificaciones';

  @override
  String get settingsDailyReminder => 'Recordatorio diario';

  @override
  String settingsReminderAt(String time) {
    return 'Un recordatorio amable a las $time';
  }

  @override
  String get settingsReminderOff =>
      'Recibe un recordatorio amable para leer cada día';

  @override
  String get settingsTime => 'Hora';

  @override
  String get settingsAmens => 'Amenes';

  @override
  String get settingsNudges => 'Ánimos';

  @override
  String get settingsCallerReminders => 'Recordatorios de llamada';

  @override
  String get editGroupCallSchedule => 'Recordatorios de llamada';

  @override
  String get editGroupCallScheduleDetail =>
      'Un responsable y una hora para cada día';

  @override
  String get callScheduleTitle => 'Recordatorios de llamada';

  @override
  String get callScheduleIntro =>
      'Elige quién dirige la llamada y la hora para cada día de la semana. Esa persona recibe un recordatorio por la mañana y un mensaje listo para compartir el día que le toca.';

  @override
  String get callScheduleWeekdayMonday => 'Lunes';

  @override
  String get callScheduleWeekdayTuesday => 'Martes';

  @override
  String get callScheduleWeekdayWednesday => 'Miércoles';

  @override
  String get callScheduleWeekdayThursday => 'Jueves';

  @override
  String get callScheduleWeekdayFriday => 'Viernes';

  @override
  String get callScheduleWeekdaySaturday => 'Sábado';

  @override
  String get callScheduleWeekdaySunday => 'Domingo';

  @override
  String get callScheduleCallerLabel => 'Responsable';

  @override
  String get callScheduleNoCaller => 'Sin responsable';

  @override
  String get callScheduleTimeLabel => 'Hora de la llamada';

  @override
  String get callScheduleSave => 'Guardar horario';

  @override
  String get callScheduleSaved => 'Horario de llamada guardado';

  @override
  String get callScheduleSaveFailed =>
      'No se pudo guardar el horario de llamada';

  @override
  String get callScheduleMembersLoadFailed =>
      'No se pudieron cargar los miembros';

  @override
  String get callerCardTitle => 'Hoy te toca a ti';

  @override
  String callerCardSubtitle(String group, String time) {
    return '$group · $time';
  }

  @override
  String get callerCardMessageLabel => 'Mensaje para compartir';

  @override
  String get callerNoReadingToday => 'Hoy no hay lectura programada';

  @override
  String callerShareMessage(
      String group, String reading, String time, String link) {
    return 'Hoy $group lee $reading. Nuestra llamada es a las $time. Abre Bible Read: $link';
  }

  @override
  String callerShareMessageNoReading(String group, String time, String link) {
    return 'La llamada de $group es a las $time. Abre Bible Read: $link';
  }

  @override
  String get callerCardCopy => 'Copiar texto';

  @override
  String get callerCardShare => 'Compartir';

  @override
  String get callerCardCalendar => 'Añadir al calendario';

  @override
  String get callerCardCopied => 'Texto copiado';

  @override
  String get callerCardShareFailed => 'No se pudo abrir para compartir';

  @override
  String get callerCardCalendarFailed => 'No se pudo abrir el calendario';

  @override
  String callerCalendarTitle(String group) {
    return 'Llamada de lectura de $group';
  }

  @override
  String callerCalendarDetails(String reading) {
    return 'Lectura: $reading';
  }

  @override
  String get callerCheckInTitle => '¿Quién estuvo en la llamada?';

  @override
  String get callerCheckInSubtitle =>
      'Marca la lectura de hoy para quienes aceptaron el registro por el responsable. Pueden deshacerlo.';

  @override
  String get callerCheckInMarked => 'Ya marcada';

  @override
  String get callerCheckInAction => 'Marcar lectura';

  @override
  String callerCheckInSubmit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Marcar lectura para $count personas',
      one: 'Marcar lectura para 1 persona',
    );
    return '$_temp0';
  }

  @override
  String callerCheckInDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Lectura marcada para $count personas',
      one: 'Lectura marcada para 1 persona',
    );
    return '$_temp0';
  }

  @override
  String get callerCheckInFailed =>
      'No se pudo marcar la lectura de hoy. Inténtalo de nuevo.';

  @override
  String get groupMembersCallerCheckInTitle => 'Registro por el responsable';

  @override
  String get groupMembersCallerCheckInSubtitle =>
      'Deja que el responsable de tu grupo marque la lectura de hoy por ti después de la llamada. Puedes deshacerlo cuando quieras.';

  @override
  String get groupMembersCallerCheckInFailed =>
      'No se pudo actualizar el registro por el responsable. Inténtalo de nuevo.';

  @override
  String get settingsCatchUpReminders => 'Recordatorios para ponerse al día';

  @override
  String get settingsPrivacySection => 'Privacidad y ayuda';

  @override
  String get settingsPrivacySubtitle =>
      'Cómo recopilamos, usamos y protegemos tus datos';

  @override
  String get settingsTermsSubtitle => 'Reglas para usar Bible Read';

  @override
  String get settingsPrivacyChoices => 'Tus opciones de privacidad';

  @override
  String get settingsPrivacyChoicesSubtitle =>
      'Consulta, corrige o elimina tus datos personales';

  @override
  String get settingsSupport => 'Ayuda';

  @override
  String get settingsSupportSubtitle => 'Preguntas frecuentes y contacto';

  @override
  String get settingsAccountSection => 'Cuenta';

  @override
  String get settingsDeleteAccount => 'Eliminar cuenta';

  @override
  String get settingsDeleteAccountSubtitle =>
      'Elimina para siempre tu cuenta y todos tus datos de lectura';

  @override
  String get readThroughModelScopeOldTestament => 'Antiguo Testamento';

  @override
  String get readThroughModelScopeNewTestament => 'Nuevo Testamento';

  @override
  String get readThroughModelScopeWholeBible => 'Biblia completa';

  @override
  String readThroughModelMonthName(String month) {
    String _temp0 = intl.Intl.selectLogic(
      month,
      {
        'm1': 'enero',
        'm2': 'febrero',
        'm3': 'marzo',
        'm4': 'abril',
        'm5': 'mayo',
        'm6': 'junio',
        'm7': 'julio',
        'm8': 'agosto',
        'm9': 'septiembre',
        'm10': 'octubre',
        'm11': 'noviembre',
        'm12': 'diciembre',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String readThroughModelDateMonth(String month, String year) {
    return '$month de $year';
  }

  @override
  String readThroughModelDateDay(String day, String month, String year) {
    return '$day de $month de $year';
  }

  @override
  String readThroughModelOrdinal(String suffix, int n) {
    String _temp0 = intl.Intl.selectLogic(
      suffix,
      {
        'other': '$n.ª',
      },
    );
    return '$_temp0';
  }

  @override
  String readThroughModelOrdinalTime(String ordinal) {
    return '$ordinal vez';
  }

  @override
  String milestoneAnnouncerHeadline(String scope) {
    String _temp0 = intl.Intl.selectLogic(
      scope,
      {
        'ot': 'Antiguo Testamento terminado',
        'nt': 'Nuevo Testamento terminado',
        'other': 'Biblia completa terminada',
      },
    );
    return '$_temp0';
  }

  @override
  String milestoneAnnouncerTimesThrough(String ordinal) {
    return '$ordinal vez';
  }

  @override
  String milestoneAnnouncerDetailWithBible(String times, String ordinal) {
    return '$times · y su $ordinal Biblia completa';
  }

  @override
  String get reminderServiceNotificationTitle => 'Recordatorio diario';

  @override
  String get reminderServiceNotificationBody => '¡Es hora de leer tu Biblia!';

  @override
  String get reminderServiceChannelName => 'Recordatorio diario';

  @override
  String get reminderServiceChannelDescription =>
      'Recordatorio diario para leer la Biblia';

  @override
  String get habitLifecycleSaveChoiceFailed =>
      'No pudimos guardar tu elección. Te preguntaremos de nuevo la próxima vez.';

  @override
  String get habitLifecycleShowUpFailed =>
      'Guardamos tu lectura, pero no pudimos registrar tu día de hoy.';

  @override
  String get feedServiceYou => 'Tú';

  @override
  String get feedServiceSomeone => 'Alguien';

  @override
  String communityFeedReadMe(String reading) {
    return 'Leíste $reading';
  }

  @override
  String get communityFeedShowedUpMe => 'Registraste tu lectura';

  @override
  String get communityFeedFinishedOldTestamentMe =>
      'Terminaste el Antiguo Testamento';

  @override
  String get communityFeedFinishedNewTestamentMe =>
      'Terminaste el Nuevo Testamento';

  @override
  String get communityFeedFinishedWholeBibleMe => 'Terminaste toda la Biblia';

  @override
  String get groupStreakLabel => 'Racha del grupo';

  @override
  String groupStreakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días juntos',
      one: '1 día juntos',
    );
    return '$_temp0';
  }

  @override
  String get groupStreakStart => 'Regístrense juntos para empezar una racha';

  @override
  String get noticeAtCollectionTitle =>
      'Aviso en el momento de la recopilación: ';

  @override
  String get noticeAtCollectionBody =>
      'Recopilamos tu actividad de lectura y datos de diagnóstico para que la app funcione. Si inicias sesión con Google, Apple o correo electrónico, también recibimos tu nombre, tu correo y tu foto de perfil. No vendemos tu información personal. ';

  @override
  String get noticeAtCollectionBriefBody =>
      'Recopilamos tu actividad de lectura y datos de diagnóstico para que la app funcione, además de tu nombre, correo y foto si inicias sesión. No vendemos tu información personal. ';

  @override
  String get createPlanDescriptionSequential =>
      'Lee la Biblia en orden, de Génesis a Apocalipsis.';

  @override
  String get createPlanDescriptionPortions =>
      'Lee cada día porciones del Antiguo y del Nuevo Testamento.';

  @override
  String get createPlanDescriptionThreeOldOneNew =>
      'Un calendario equilibrado: 3 capítulos del AT (6 días por semana) y 1 capítulo del NT (5 días por semana).';

  @override
  String get createPlanDescriptionOldTestament =>
      'Completa el Antiguo Testamento.';

  @override
  String get createPlanDescriptionNewTestament =>
      'Completa el Nuevo Testamento.';

  @override
  String get webPhotoLabel =>
      'Una Biblia abierta sobre un alféizar de madera con luz de la mañana';

  @override
  String get webLandingSectionTitle => 'Algo pequeño, cada día, con otros';

  @override
  String get webLandingReadTitle => 'Cuenta que leíste hoy';

  @override
  String get webLandingReadBody =>
      'Un toque. Tus días presente solo suman, incluso después de una semana sin leer.';

  @override
  String get webLandingGroupTitle => 'Leer con tu grupo';

  @override
  String get webLandingGroupBody =>
      'Mira quién ha leído y responde con un Amén.';

  @override
  String get webLandingNameElias => 'Elías';

  @override
  String get webLandingNameNaomi => 'Noemí';

  @override
  String get webLandingNameRuth => 'Rut';

  @override
  String get webLandingBehindTitle => 'Atrásate y vuelve';

  @override
  String get webLandingBehindBody =>
      'Ponte al día cuando puedas o ajusta el ritmo de tu plan.';

  @override
  String get webLandingPlanName => 'La Biblia en un año';

  @override
  String get webLandingProgress => '211 de 260 lecturas';

  @override
  String get webLandingStartTitle => 'Empieza hoy';

  @override
  String get webLandingCodeBody =>
      '¿Te dieron un código de grupo? Primero crea una cuenta y luego ingrésalo en Círculo.';

  @override
  String get webContinueWithApple => 'Continuar con Apple';

  @override
  String get webOrUseEmail => 'o usa tu correo';

  @override
  String get webPasswordHint => 'Al menos 6 caracteres';

  @override
  String get webShow => 'Mostrar';

  @override
  String get webHide => 'Ocultar';

  @override
  String get webStartWithoutAccount => 'Empezar sin cuenta';

  @override
  String get webLanguage => 'Idioma';

  @override
  String get webLanguageBrowser => 'Del navegador';

  @override
  String get webLanguageEnglish => 'English';

  @override
  String get webLanguageSpanish => 'Español';

  @override
  String get webAmensBody => 'Cuando alguien dice Amén a tu lectura';

  @override
  String get webNudgesBody => 'Cuando alguien de tu círculo te saluda';

  @override
  String get webCallerBody => 'Las mañanas en que diriges la llamada del grupo';

  @override
  String get webDeleteReading => 'Eliminar datos de lectura';

  @override
  String get webDeleteReadingSubtitle =>
      'Elimina para siempre tu lectura en este navegador';

  @override
  String get webDeleteReadingTitle => '¿Eliminar tu lectura?';

  @override
  String get webDeleteReadingBody =>
      'Esto elimina para siempre la lectura y la racha de esta sesión de invitado. No se puede deshacer.';

  @override
  String get webDeleteReadingConfirm => 'Eliminar lectura';

  @override
  String get webStartTitle => 'Buenos puntos de partida';

  @override
  String get webStartWholeBible => 'Toda la Biblia';

  @override
  String get webStartWholeBibleDetail => '1189 capítulos, cerca de un año';

  @override
  String get webStartNewTestamentDetail => '260 capítulos, cerca de 3 meses';

  @override
  String get webStartGospels => 'Los Evangelios';

  @override
  String get webStartGospelsDetail => '89 capítulos, cerca de un mes';

  @override
  String get webStartPsalms => 'Salmos';

  @override
  String get webStartPsalmsDetail => '150 salmos, cerca de 2 meses';

  @override
  String get webOpenLibrary => 'Abrir la Biblioteca';

  @override
  String get webBookRead => 'Leído';

  @override
  String get webBookReading => 'Leyendo';

  @override
  String get webBookNotYet => 'Todavía no';

  @override
  String get webClose => 'Cerrar';

  @override
  String get webViewSchedule => 'Ver calendario';

  @override
  String webLibraryFirstTime(int done) {
    return 'Llevas $done de 66 libros.';
  }

  @override
  String webLibraryProgress(int times, int done) {
    String _temp0 = intl.Intl.pluralLogic(
      times,
      locale: localeName,
      other: '$times veces',
      one: 'una vez',
    );
    return 'Ya la leíste completa $_temp0. En esta vuelta llevas $done de 66 libros.';
  }

  @override
  String get webLibraryReadThisTime => 'Leído en esta vuelta';

  @override
  String get webLibraryReadingNow => 'Leyendo ahora';

  @override
  String get webLibraryReadBefore => 'Leído antes';

  @override
  String webCountOf(int done, int total) {
    return '$done de $total';
  }

  @override
  String get webLibraryEpistles => 'Epístolas y Apocalipsis';

  @override
  String get webPlanYours => 'Tu plan';

  @override
  String get webPlanYourGroup => 'Tu grupo';

  @override
  String get webPlanShowMoreDays => 'Mostrar más días';

  @override
  String get webPlanChooseBook => 'Elige al menos un libro para ver tus días.';

  @override
  String get webPaceWhatChanges => 'Qué cambia';

  @override
  String get webPaceNow => 'Ahora';

  @override
  String get webPaceNew => 'Nuevo';

  @override
  String get webPaceLastDay => 'Último día';

  @override
  String get webPaceReadingsBehind => 'Lecturas atrasadas';

  @override
  String webPaceUpTo(int count) {
    return 'Hasta $count';
  }

  @override
  String webPaceEnds(String date) {
    return 'Termina el $date';
  }

  @override
  String webPaceKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Las $count lecturas que ya terminaste siguen leídas.',
      one: 'La lectura que ya terminaste sigue leída.',
    );
    return '$_temp0';
  }

  @override
  String get webPaceNextDays => 'Tus próximos días';

  @override
  String get webPaceUse => 'Usar este ritmo';

  @override
  String get webScheduleBehindHint => 'En cualquier orden, sin prisa.';

  @override
  String get webScheduleMarkRead => 'Marcar leída';

  @override
  String get webScheduleEarlierMonth => 'Mes anterior';

  @override
  String get webScheduleLaterMonth => 'Mes siguiente';

  @override
  String get webScheduleToRevisit => 'Pendiente';

  @override
  String get webScheduleTodayRead => 'Hoy, leída';

  @override
  String webScheduleDates(String start, String end) {
    return '$start – $end';
  }

  @override
  String webGroupPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String webGroupTodayDate(String date) {
    return '$date · Hoy';
  }

  @override
  String get webGroupCodeLabel => 'Código de grupo';

  @override
  String get webGroupCodeNote =>
      'Seis letras y números. También puedes pegar el enlace completo.';

  @override
  String get webJoinSeenBy =>
      'Los miembros de este grupo verán tu nombre y los días que lees.';

  @override
  String get webGoToCircle => 'Ir a Círculo';

  @override
  String get webNoCode => '¿No tienes código?';

  @override
  String get webFindGroupDetail => 'Explora los grupos abiertos a todos';

  @override
  String get webCreateGroupDetail => 'Empieza un plan para leer juntos';

  @override
  String get webEnterCodeDetail => 'Alguien te compartió uno';

  @override
  String get webLookingForGroup => '¿Buscas un grupo?';

  @override
  String get webInviteAnyone => 'Cualquiera con este código puede unirse.';

  @override
  String get webCopyInviteLink => 'Copiar enlace de invitación';

  @override
  String get webInviteLinkCopied => 'Enlace copiado';

  @override
  String get webNewCode => 'Obtener un código nuevo';

  @override
  String webCodeSemantics(String code) {
    return 'Código: $code';
  }

  @override
  String get webFindGroupIntro =>
      'Únete a un grupo abierto para leer juntos. Sus miembros verán tu nombre y los días que lees.';

  @override
  String get webHaveCodeInstead => '¿Tienes un código?';

  @override
  String get webEmptyCircleBody =>
      'Tu Círculo son todas las personas con las que compartes un grupo. Únete a uno, o crea el tuyo e invita a otros.';

  @override
  String get webEmptyCodeDetail =>
      'Ingresa el código o el enlace que te enviaron.';

  @override
  String get webEmptyCreateDetail =>
      'Elige una lectura y luego invita a otros.';

  @override
  String get webCircleToday => 'Tu círculo hoy';

  @override
  String get webGroupLeaveDetail => 'El grupo sigue para los demás';

  @override
  String get webGroupDeleteDetail => 'Termina el grupo para todos los miembros';

  @override
  String get webInviteTitle => 'Te invitaron a leer juntos';

  @override
  String get webInviteBody =>
      'Crea una cuenta y te llevaremos directo al grupo.';

  @override
  String get webInviteYourCode => 'Tu código de grupo';

  @override
  String get webInviteOpenApp => 'Abrir en la app';

  @override
  String webCallerSemantics(String day) {
    return '$day, responsable';
  }

  @override
  String webCallTimeSemantics(String day) {
    return '$day, hora de la llamada';
  }

  @override
  String get webFindGroupSearch => 'Buscar grupos';

  @override
  String get webFindGroupNoMatch =>
      'Ningún grupo coincide. Prueba con otro nombre o crea el tuyo.';

  @override
  String get webNudgeSent => 'Ánimo enviado';

  @override
  String get webTodayBehindSubtitle => 'En cualquier orden, sin prisa';

  @override
  String get webTodayShownUp => 'Hoy estuviste presente';

  @override
  String get webTodayRead => 'Leída';

  @override
  String get webTodayThisWeek => 'Esta semana';

  @override
  String get webTodayNothingThisWeek => 'No hay nada previsto esta semana';

  @override
  String webTodayReaders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count leyeron hoy',
      one: '1 leyó hoy',
      zero: 'Nadie ha leído todavía hoy',
    );
    return '$_temp0';
  }

  @override
  String webTodayReadersMore(String names, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$names y $count más',
      one: '$names y 1 más',
    );
    return '$_temp0';
  }

  @override
  String webTodayTwoReaders(String first, String second) {
    return '$first y $second';
  }

  @override
  String get webTodayYou => 'Tú';

  @override
  String get webTodayRestDay => 'Hoy no hay nada previsto.';

  @override
  String webTodayRestNextTomorrow(String reading) {
    return 'Hoy no hay nada previsto. Sigue $reading, mañana.';
  }

  @override
  String webTodayRestNextOn(String reading, String date) {
    return 'Hoy no hay nada previsto. Sigue $reading, $date.';
  }

  @override
  String webTodayNextTomorrow(String reading) {
    return 'Sigue $reading, mañana';
  }

  @override
  String webTodayNextOn(String reading, String date) {
    return 'Sigue $reading, $date';
  }

  @override
  String get webTodayShowUp => 'Registra tu día';

  @override
  String get webTodayFinishAtYourPace => 'Termínalo a tu ritmo';

  @override
  String webTodayEndedBody(int remaining, int total, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other:
          'Quedan $remaining lecturas de $total. El plazo terminó el $date, pero se queda aquí hasta que acabes, sin prisa.',
      one:
          'Queda 1 lectura de $total. El plazo terminó el $date, pero se queda aquí hasta que acabes, sin prisa.',
    );
    return '$_temp0';
  }

  @override
  String get webTodayReadingsLeft => 'Lecturas pendientes';

  @override
  String webTodayFromDate(String date) {
    return 'Del $date';
  }

  @override
  String get webTodayNextPlan => 'Empieza tu próximo plan';

  @override
  String get webTodayNextPlanSubtitle => 'Sigue adelante cuando termines este';

  @override
  String get webTodayYourReading => 'Tu lectura';

  @override
  String get webTodayFirstPlan => 'Tu primer plan';

  @override
  String get webTodayFirstPlanBody =>
      'Opcional: un ritmo tranquilo para leer, por tu cuenta o en grupo.';

  @override
  String get webTodayChooseReading => 'Elige qué leer';

  @override
  String get webTodayGoodPlaces => 'Buenos puntos de partida';

  @override
  String get webTodayWholeBible => 'Toda la Biblia';

  @override
  String get webTodayWholeBibleSubtitle => '1189 capítulos, cerca de un año';

  @override
  String get webTodayNewTestamentSubtitle => '260 capítulos, cerca de 3 meses';

  @override
  String get webTodayGospels => 'Los Evangelios';

  @override
  String get webTodayGospelsSubtitle => '89 capítulos, cerca de un mes';

  @override
  String get webTodayPsalmsSubtitle => '150 salmos, cerca de 2 meses';

  @override
  String get webTodayShowUpSubtitle =>
      'Cualquier lectura cuenta, con plan o sin él';

  @override
  String get webTodayFindGroupSubtitle =>
      'Únete a un grupo abierto para leer juntos';

  @override
  String get webTodayHaveCodeSubtitle => 'Ingresa el que te enviaron';

  @override
  String get webSyncBody =>
      'Cuando termines una lectura de un plan, ¿también debe contar como que estuviste presente ese día? Tu hábito diario puede ir por su cuenta; esto solo te ahorra el segundo toque.';

  @override
  String get webSyncSettingsHint =>
      'Puedes cambiarlo cuando quieras en Ajustes.';

  @override
  String get webCheckInTearHint => 'Arranca la hoja de hoy.';

  @override
  String get webCheckInTearLabel => 'Leí hoy';

  @override
  String get webCheckInIRead => 'Leí';

  @override
  String webCheckInReaders(int others, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: 'Tú y $words más leyeron hoy.',
      one: 'Tú y uno más leyeron hoy.',
      zero: 'Leíste hoy.',
    );
    return '$_temp0';
  }

  @override
  String webCheckInCount(String key, int count) {
    String _temp0 = intl.Intl.selectLogic(
      key,
      {
        'n2': 'dos',
        'n3': 'tres',
        'n4': 'cuatro',
        'n5': 'cinco',
        'n6': 'seis',
        'n7': 'siete',
        'n8': 'ocho',
        'n9': 'nueve',
        'n10': 'diez',
        'other': '$count',
      },
    );
    return '$_temp0';
  }

  @override
  String get webCheckInNotYet => 'Todavía no';

  @override
  String webCheckInDayShownUp(String date) {
    return '$date, presente';
  }

  @override
  String webCheckInDayToday(String date) {
    return '$date, hoy';
  }

  @override
  String webFinishedLap(String scope, int lap) {
    return '$scope, vuelta $lap';
  }

  @override
  String webFinishedOn(String date) {
    return 'Terminado el $date.';
  }

  @override
  String webFinishedBooks(String testament) {
    String _temp0 = intl.Intl.selectLogic(
      testament,
      {
        'old': 'Los 39 libros del Antiguo Testamento, leídos',
        'other': 'Los 27 libros del Nuevo Testamento, leídos',
      },
    );
    return '$_temp0';
  }
}
