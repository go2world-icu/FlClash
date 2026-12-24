// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'xboard_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class XBoardLocalizationsRu extends XBoardLocalizations {
  XBoardLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get routeMode => 'Режим маршрутизации';

  @override
  String get ruleMode => 'Режим правил';

  @override
  String get globalMode => 'Глобальный режим';

  @override
  String get directMode => 'Прямой режим';

  @override
  String get excludedDomains => 'Исключённые домены';

  @override
  String get excludedDomainsDesc =>
      'Исключённые домены обходят системный HTTP-прокси; трафик TUN по-прежнему следует правилам.';

  @override
  String get adblockRules => 'Блокировка рекламы Home DNS';

  @override
  String get profileResources => 'Ресурсы профилей';

  @override
  String get resourcesBasic => 'Основные';

  @override
  String get resourcesAdvanced => 'Расширенные';

  @override
  String get certificate => 'Сертификат';

  @override
  String get mitmTrustNotGenerated => 'Не создан';

  @override
  String get mitmNoCertificateTip =>
      'Для расшифровки HTTPS нужен корневой сертификат, который ToWorld создаёт на этом устройстве.';

  @override
  String get generate => 'Создать';

  @override
  String vpnAddress(Object family) {
    return 'CIDR $family';
  }

  @override
  String get tailnetInboundPorts => 'Входящие порты';

  @override
  String get unsupportedVersion => 'Недоступно в этой версии';

  @override
  String get ruleManager => 'Управление правилами';

  @override
  String get manualRules => 'Ручные правила';

  @override
  String get remoteRuleSources => 'Удалённые источники правил';

  @override
  String get importRuleSource => 'Импорт по URL';

  @override
  String get moveRuleUp => 'Переместить выше';

  @override
  String get moveRuleDown => 'Переместить ниже';

  @override
  String get deleteRuleConfirm => 'Удалить это правило или источник?';

  @override
  String get ruleActionFailed => 'Не удалось изменить правила';

  @override
  String get ruleManagerDesc =>
      'Правила проверяются сверху вниз и действуют для профилей со стандартным расширением. Для прокси выберите существующую группу активного профиля; PROXY допустим только при наличии группы с таким именем.';

  @override
  String get ruleSourceName => 'Имя (необязательно)';

  @override
  String get ruleSourceUrl => 'HTTPS URL';

  @override
  String get ruleSourceHttpsOnly => 'Введите корректный HTTPS URL';

  @override
  String get remoteRuleFormat =>
      'Поддерживаются правила Clash, например DOMAIN-SUFFIX,example.com,REJECT. Обновление выполняется вручную.';

  @override
  String get ruleMatchType => 'Тип совпадения';

  @override
  String get ruleMatchValue => 'Домен или IP';

  @override
  String get rulePolicy => 'Действие или группа прокси';

  @override
  String get invalidMemberRule => 'Проверьте значение и действие';

  @override
  String get proxyGroupTip =>
      'Выберите DIRECT, REJECT, GLOBAL или группу активного профиля.';

  @override
  String get adblockRulesDesc =>
      'Блокирует рекламные и отслеживающие домены китайских приложений. Может повлиять на трансляции Douyin и шифрованный DNS. Применяется к профилям со стандартным расширением.';

  @override
  String get adblockRuleSource => 'Источник правил';

  @override
  String get adblockRuleFailed => 'Не удалось обновить правила блокировки';

  @override
  String get updateAdblockRules => 'Обновить правила';

  @override
  String get activeTunStack => 'Активный стек TUN';

  @override
  String get followProfile => 'Как в профиле';

  @override
  String get directUseSystemDns => 'Системный DNS для прямых подключений';

  @override
  String get proxyMatchDomains => 'Домены системного прокси';

  @override
  String get proxyMatchDomainsDesc =>
      'Системный прокси применяется к этим доменам. Пустой список включает все домены.';

  @override
  String get alreadyHaveAccount => 'Уже есть аккаунт?';

  @override
  String get appDesc => 'Обработка настроек, связанных с приложением';

  @override
  String get application => 'Приложение';

  @override
  String get availableCommission => 'Доступно';

  @override
  String get backToLogin => 'Вернуться ко входу';

  @override
  String get checkNetwork => 'Проверьте сеть и повторите попытку';

  @override
  String get checking => 'Проверка...';

  @override
  String get commissionHistory => 'История комиссий';

  @override
  String get commissionRate => 'Ставка';

  @override
  String get commissionSettled => 'Комиссия начисляется после подписки друга';

  @override
  String get complete => 'Завершить';

  @override
  String get confirmLogout => 'Подтвердить выход';

  @override
  String get confirmNewPassword => 'Подтвердите новый пароль';

  @override
  String get confirmTransfer => 'Подтвердить перевод';

  @override
  String get copiedToClipboard => 'Скопировано в буфер обмена';

  @override
  String get copyInviteLink => 'Скопировать ссылку';

  @override
  String get createAccount => 'Создать аккаунт';

  @override
  String get createProfile => 'Create Profile';

  @override
  String currentCommissionRate(Object rate) {
    return 'Текущая ставка комиссии: $rate%';
  }

  @override
  String get days => 'Дней';

  @override
  String get defaultNameserver => 'Сервер имен по умолчанию';

  @override
  String get emailAddress => 'Адрес электронной почты';

  @override
  String get emailVerificationCode => 'Код подтверждения по email';

  @override
  String get enterEmailForReset =>
      'Введите адрес электронной почты, мы отправим код подтверждения на вашу почту';

  @override
  String get enterTransferAmount => 'Введите сумму перевода';

  @override
  String get enterTransferAmountError => 'Введите сумму перевода';

  @override
  String get fallback => 'Резервный';

  @override
  String get fillInfoToRegister =>
      'Заполните следующую информацию для завершения регистрации';

  @override
  String get filterSystemApp => 'Фильтровать системные приложения';

  @override
  String get forgotPassword => 'Забыли пароль?';

  @override
  String get friendInviteReward =>
      'Получайте комиссию, когда ваши приглашённые друзья тратят средства';

  @override
  String get generatingInviteCode => 'Генерация пригласительного кода...';

  @override
  String get geoipCode => 'Код Geoip';

  @override
  String get hotkeyConflict => 'Конфликт горячих клавиш';

  @override
  String get iUnderstand => 'Я понимаю';

  @override
  String get invalidTransferAmount => 'Введите корректную сумму перевода';

  @override
  String get invite => 'Пригласить';

  @override
  String get inviteCode => 'Пригласительный код';

  @override
  String get inviteCodeGenFailed =>
      'Не удалось сгенерировать пригласительный код';

  @override
  String get inviteCodeIncorrect =>
      'Пригласительный код может быть неверным, проверьте и введите заново';

  @override
  String get inviteCodeOptional => 'Пригласительный код (необязательно)';

  @override
  String get inviteCodeRequired => 'Требуется пригласительный код';

  @override
  String get inviteCodeRequiredMessage =>
      'Для регистрации требуется пригласительный код. Свяжитесь с зарегистрированным пользователем, чтобы получить его перед регистрацией.';

  @override
  String get inviteRegisterReward =>
      'Приглашайте друзей регистрироваться и подписываться, чтобы получать комиссию';

  @override
  String get inviteRules => 'Правила приглашения';

  @override
  String get inviteStats => 'Статистика приглашений';

  @override
  String get ipcidr => 'IPCIDR';

  @override
  String get iosChannel => 'Канал';

  @override
  String get iosCore => 'Ядро';

  @override
  String get iosTunnel => 'Туннель';

  @override
  String get notReady => 'Не готово';

  @override
  String get ready => 'Готово';

  @override
  String get just => 'Только что';

  @override
  String get loadMore => 'Загрузить ещё';

  @override
  String get loggedOutSuccess => 'Вы вышли из системы';

  @override
  String get loginNow => 'Войти сейчас';

  @override
  String get logout => 'Выйти';

  @override
  String get logoutConfirmMsg =>
      'Вы уверены, что хотите выйти? Потребуется повторный вход.';

  @override
  String logoutFailed(Object error) {
    return 'Не удалось выйти: $error';
  }

  @override
  String maxTransferable(Object amount) {
    return 'Максимальный перевод: ¥$amount';
  }

  @override
  String get minutes => 'Минут';

  @override
  String get months => 'Месяцев';

  @override
  String get myInviteQr => 'Мой QR-код приглашения';

  @override
  String get nameserver => 'Сервер имен';

  @override
  String get nameserverPolicy => 'Политика сервера имен';

  @override
  String get networkDetection => 'Проверка сети';

  @override
  String get newPassword => 'Новый пароль';

  @override
  String get noCommissionRecord => 'Нет записей о комиссиях';

  @override
  String get noInvitationData => 'Нет данных о приглашениях';

  @override
  String get noProxy => 'Нет прокси';

  @override
  String orderAmount(Object amount) {
    return 'Сумма заказа: $amount';
  }

  @override
  String orderNumber(Object orderNo) {
    return 'Заказ: $orderNo';
  }

  @override
  String pageNumber(Object page) {
    return 'Страница $page';
  }

  @override
  String get passwordMin8Chars => 'Пароль должен содержать не менее 8 символов';

  @override
  String get passwordMax64Chars =>
      'Пароль должен содержать не более 64 символов';

  @override
  String get passwordMinLength => 'Пароль должен содержать не менее 6 символов';

  @override
  String get passwordMismatch => 'Пароли не совпадают';

  @override
  String get passwordResetFailed => 'Не удалось сбросить пароль';

  @override
  String get passwordResetSuccessful =>
      'Пароль успешно сброшен! Войдите с новым паролем';

  @override
  String get passwordsDoNotMatch => 'Пароли не совпадают';

  @override
  String get pendingCommission => 'Ожидает';

  @override
  String get pleaseConfirmNewPassword => 'Повторите новый пароль';

  @override
  String get pleaseConfirmPassword => 'Подтвердите пароль';

  @override
  String get pleaseEnterAtLeast8CharsPassword =>
      'Введите пароль не менее 8 символов';

  @override
  String get pleaseEnterEmail => 'Введите адрес электронной почты';

  @override
  String get pleaseEnterEmailAddress => 'Введите адрес электронной почты';

  @override
  String get pleaseEnterEmailVerificationCode =>
      'Введите код подтверждения по email';

  @override
  String get pleaseEnterInviteCode => 'Введите пригласительный код';

  @override
  String get pleaseEnterNewPassword => 'Введите новый пароль';

  @override
  String get pleaseEnterPassword => 'Введите пароль';

  @override
  String get pleaseEnterValidEmail =>
      'Введите корректный адрес электронной почты';

  @override
  String get pleaseEnterValidEmailAddress =>
      'Введите корректный адрес электронной почты';

  @override
  String get pleaseEnterValidVerificationCode =>
      'Введите корректный код подтверждения';

  @override
  String get pleaseEnterVerificationCode =>
      'Введите код подтверждения по email';

  @override
  String get pleaseEnterYourEmailAddress =>
      'Введите ваш адрес электронной почты';

  @override
  String get pleaseReEnterPassword => 'Повторите пароль';

  @override
  String get recovery => 'Восстановление';

  @override
  String get refresh => 'Обновить';

  @override
  String get registerAccount => 'Зарегистрировать аккаунт';

  @override
  String get rememberPassword => 'Запомнить пароль?';

  @override
  String get rename => 'Переименовать';

  @override
  String get resendVerificationCode => 'Отправить код подтверждения повторно';

  @override
  String get resetPassword => 'Сбросить пароль';

  @override
  String get saveQr => 'Сохранить QR';

  @override
  String get saveQrCodeFeature => 'Функция сохранения QR скоро появится';

  @override
  String get selectTheme => 'Выбрать тему';

  @override
  String get sendCodeFailed => 'Не удалось отправить код подтверждения';

  @override
  String get sendVerificationCode => 'Отправить код подтверждения';

  @override
  String sendVerificationCodeFailed(Object e) {
    return 'Не удалось отправить код подтверждения: $e';
  }

  @override
  String get setNewPassword => 'Задать новый пароль';

  @override
  String get subscriptionExpired => 'Подписка истекла';

  @override
  String subscriptionExpiredDetail(Object date) {
    return 'План истёк $date, пожалуйста продлите для продолжения использования';
  }

  @override
  String get subscriptionExpiresToday => 'Подписка истекает сегодня';

  @override
  String get subscriptionExpiresTodayDetail =>
      'План истёк сегодня, пожалуйста немедленно продлите чтобы избежать прерывания сервиса';

  @override
  String get subscriptionExpiringInDays => 'Подписка скоро истекает';

  @override
  String subscriptionExpiringInDaysDetail(Object days) {
    return 'План истёк через $days дней, пожалуйста продлите вовремя';
  }

  @override
  String get subscriptionNoSubscription => 'Нет подписки';

  @override
  String get subscriptionNoSubscriptionDetail =>
      'Не найдено доступных планов подписок, пожалуйста купите план для использования';

  @override
  String get subscriptionNotLoggedIn => 'Не авторизован';

  @override
  String get subscriptionNotLoggedInDetail => 'Сначала войдите в систему';

  @override
  String get subscriptionTrafficExhausted => 'Трафик исчерпан';

  @override
  String get subscriptionTrafficExhaustedDetail =>
      'Трафик плана использован полностью, пожалуйста купите больше трафика или обновите план';

  @override
  String get subscriptionValid => 'Подписка действительна';

  @override
  String subscriptionValidDetail(Object days) {
    return 'Подписка истёк через $days дней';
  }

  @override
  String get switchTheme => 'Переключить тему';

  @override
  String get totalCommission => 'Заработок';

  @override
  String get totalInvites => 'Приглашения';

  @override
  String totalRecords(Object count) {
    return 'Всего $count записей';
  }

  @override
  String get transfer => 'Перевод';

  @override
  String get transferAmount => 'Сумма перевода';

  @override
  String transferAmountExceeded(Object amount) {
    return 'Сумма перевода не может превышать ¥$amount';
  }

  @override
  String transferFailed(Object error) {
    return 'Не удалось выполнить перевод: $error';
  }

  @override
  String get transferNote =>
      'Переведённый баланс можно использовать для покупок в приложении';

  @override
  String get transferSuccess => 'Перевод выполнен успешно!';

  @override
  String transferSuccessMsg(Object amount) {
    return 'Перевод успешен! Переведено ¥$amount в кошелёк';
  }

  @override
  String get transferToWallet => 'Перевести в кошелёк';

  @override
  String get transferring => 'Перевод...';

  @override
  String get userCenter => 'Личный кабинет';

  @override
  String get verificationCode => 'Код подтверждения';

  @override
  String get verificationCode6Digits =>
      'Код подтверждения должен содержать 6 цифр';

  @override
  String get verificationCodeSent =>
      'Код подтверждения отправлен на вашу почту, проверьте';

  @override
  String get verificationCodeSentCheckEmail =>
      'Код подтверждения отправлен, проверьте вашу почту';

  @override
  String verificationCodeSentTo(Object email) {
    return 'Код подтверждения отправлен на $email. Введите код и новый пароль';
  }

  @override
  String get viewHistory => 'Просмотреть историю';

  @override
  String get walletBalance => 'Баланс';

  @override
  String get walletDetails => 'Детали кошелька';

  @override
  String get withdraw => 'Вывести';

  @override
  String get withdrawCommission => 'Вывести комиссию';

  @override
  String get withdrawalAvailable => 'Доступную комиссию можно вывести';

  @override
  String get xboard => 'Мой';

  @override
  String get xboard24HourCustomerService => '24-часовая поддержка клиентов';

  @override
  String get xboardAfterPurchasingPlan => 'После покупки плана вы получите:';

  @override
  String get xboardBuyMoreTrafficOrUpgrade =>
      'Купите больше трафика или обновите план';

  @override
  String get xboardConfirm => 'Подтвердить';

  @override
  String get xboardConfirmAction => 'Подтвердить';

  @override
  String get xboardConnectGlobalQualityNodes =>
      'Подключитесь к глобальным качественным узлам';

  @override
  String get xboardDays => 'дней';

  @override
  String get xboardEmail => 'Электронная почта';

  @override
  String get xboardEnjoyFastNetworkExperience =>
      'Наслаждайтесь быстрым сетевым опытом';

  @override
  String get xboardExpiryTime => 'Время истечения';

  @override
  String get xboardForgotPassword => 'Забыли пароль';

  @override
  String get xboardGlobalNodes => 'Глобальные узлы';

  @override
  String get xboardHandleLater => 'Обработать позже';

  @override
  String get xboardHighSpeedNetwork => 'Высокоскоростная сеть';

  @override
  String get xboardHome => 'Главная';

  @override
  String get xboardInviteCode => 'Код приглашения';

  @override
  String get xboardLogin => 'Вход';

  @override
  String get xboardLoginSuccess => 'Успешный вход';

  @override
  String get xboardLoginToViewSubscription =>
      'Войдите в систему для просмотра использования подписки';

  @override
  String get xboardNoAvailablePlan => 'Нет доступных планов';

  @override
  String get xboardNoAvailableSubscription => 'Нет доступных подписок';

  @override
  String get xboardNoSubscriptionInfo => 'Нет информации о подписке';

  @override
  String get xboardPassword => 'Пароль';

  @override
  String get xboardProfessionalSupport => 'Профессиональная поддержка';

  @override
  String get xboardProtectNetworkPrivacy =>
      'Защитите вашу сетевую конфиденциальность';

  @override
  String get xboardPurchasePlan => 'Купить план';

  @override
  String get xboardPurchaseSubscription => 'Купить подписку';

  @override
  String get xboardPurchaseSubscriptionToUse =>
      'Купите подписку для использования';

  @override
  String get xboardPurchaseTraffic => 'Купить трафик';

  @override
  String get xboardRefresh => 'Обновить';

  @override
  String get xboardRefreshStatus => 'Обновить статус';

  @override
  String get xboardRegister => 'Регистрация';

  @override
  String get xboardRegisterSuccess =>
      'Регистрация успешна! Перенаправление на страницу входа...';

  @override
  String get xboardRememberPassword => 'Запомнить пароль';

  @override
  String get xboardRenewPlan => 'Продлить план';

  @override
  String get xboardRenewToContinue =>
      'Продлите подписку для продолжения использования';

  @override
  String xboardRunningTime(Object time) {
    return 'Время работы: $time';
  }

  @override
  String get xboardSecureEncryption => 'Безопасное шифрование';

  @override
  String get xboardStartProxy => 'Запустить прокси';

  @override
  String get xboardStop => 'Остановить';

  @override
  String get xboardStopProxy => 'Остановить прокси';

  @override
  String get xboardSubscription => 'Подписка';

  @override
  String get xboardSubscriptionExpired => 'Срок подписки истёк';

  @override
  String get xboardSubscriptionHasExpired => 'Подписка истекла';

  @override
  String get xboardSubscriptionStatus => 'Статус подписки';

  @override
  String get xboardSwitch => 'Переключить';

  @override
  String get xboardTokenExpiredContent =>
      'Срок вашей сессии истёк. Пожалуйста, войдите снова для продолжения.';

  @override
  String get xboardTraffic => 'Трафик';

  @override
  String get xboardTrafficExhausted => 'Трафик исчерпан';

  @override
  String get xboardTrafficUsedUp => 'Трафик исчерпан';

  @override
  String get xboardUpdateSubscription => 'Обновить подписку';

  @override
  String get xboardUsed => 'Использовано';

  @override
  String get xboardUsedTraffic => 'Использовано';

  @override
  String get xboardValidityPeriod => 'Период действия';

  @override
  String get years => 'Лет';
}
