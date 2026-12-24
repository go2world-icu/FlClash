// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'xboard_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class XBoardLocalizationsEs extends XBoardLocalizations {
  XBoardLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get routeMode => 'Modo de enrutamiento';

  @override
  String get ruleMode => 'Modo de reglas';

  @override
  String get globalMode => 'Modo global';

  @override
  String get directMode => 'Modo directo';

  @override
  String get excludedDomains => 'Dominios excluidos';

  @override
  String get excludedDomainsDesc =>
      'Los dominios excluidos omiten el proxy HTTP del sistema; el tráfico TUN sigue las reglas.';

  @override
  String get adblockRules => 'Bloqueo de anuncios Home DNS';

  @override
  String get profileResources => 'Recursos de perfil';

  @override
  String get resourcesBasic => 'Básicos';

  @override
  String get resourcesAdvanced => 'Avanzados';

  @override
  String get certificate => 'Certificado';

  @override
  String get mitmTrustNotGenerated => 'No generado';

  @override
  String get mitmNoCertificateTip =>
      'Descifrar HTTPS requiere un certificado raíz que ToWorld genera en este dispositivo.';

  @override
  String get generate => 'Generar';

  @override
  String vpnAddress(Object family) {
    return 'CIDR de $family';
  }

  @override
  String get tailnetInboundPorts => 'Puertos de entrada';

  @override
  String get unsupportedVersion => 'No disponible en esta versión';

  @override
  String get ruleManager => 'Gestión de reglas';

  @override
  String get manualRules => 'Reglas manuales';

  @override
  String get remoteRuleSources => 'Fuentes de reglas remotas';

  @override
  String get importRuleSource => 'Importar desde URL';

  @override
  String get moveRuleUp => 'Subir';

  @override
  String get moveRuleDown => 'Bajar';

  @override
  String get deleteRuleConfirm => '¿Eliminar esta regla o fuente?';

  @override
  String get ruleActionFailed => 'Falló la operación de reglas';

  @override
  String get ruleManagerDesc =>
      'Las reglas se evalúan de arriba abajo y se aplican a perfiles con extensión estándar. Para usar un proxy, elige un grupo del perfil activo; PROXY solo es válido si existe un grupo con ese nombre.';

  @override
  String get ruleSourceName => 'Nombre (opcional)';

  @override
  String get ruleSourceUrl => 'URL HTTPS';

  @override
  String get ruleSourceHttpsOnly => 'Introduce una URL HTTPS válida';

  @override
  String get remoteRuleFormat =>
      'Admite reglas Clash como DOMAIN-SUFFIX,example.com,REJECT. La actualización es manual.';

  @override
  String get ruleMatchType => 'Tipo de coincidencia';

  @override
  String get ruleMatchValue => 'Dominio o IP';

  @override
  String get rulePolicy => 'Acción o grupo proxy';

  @override
  String get invalidMemberRule => 'Revisa el valor y la acción';

  @override
  String get proxyGroupTip =>
      'Elige DIRECT, REJECT, GLOBAL o un grupo del perfil activo.';

  @override
  String get adblockRulesDesc =>
      'Bloquea dominios de anuncios y seguimiento en aplicaciones chinas. Puede afectar a los directos de Douyin y al DNS cifrado. Se aplica a perfiles con extensión estándar.';

  @override
  String get adblockRuleSource => 'Fuente de reglas';

  @override
  String get adblockRuleFailed =>
      'No se pudieron actualizar las reglas de bloqueo';

  @override
  String get updateAdblockRules => 'Actualizar reglas';

  @override
  String get activeTunStack => 'Pila TUN activa';

  @override
  String get followProfile => 'Seguir perfil';

  @override
  String get directUseSystemDns =>
      'Usar el DNS del sistema para conexiones directas';

  @override
  String get proxyMatchDomains => 'Dominios del proxy del sistema';

  @override
  String get proxyMatchDomainsDesc =>
      'El proxy del sistema se aplica a estos dominios. Deja la lista vacía para incluir todos.';

  @override
  String get alreadyHaveAccount => 'Already have an account?';

  @override
  String get appDesc => 'Processing app related settings';

  @override
  String get application => 'Application';

  @override
  String get availableCommission => 'Available';

  @override
  String get backToLogin => 'Back to Login';

  @override
  String get checkNetwork => 'Please check network and retry';

  @override
  String get checking => 'Checking...';

  @override
  String get commissionHistory => 'Commission History';

  @override
  String get commissionRate => 'Rate';

  @override
  String get commissionSettled =>
      'Commission settled after friend subscription';

  @override
  String get complete => 'Complete';

  @override
  String get confirmLogout => 'Confirm Logout';

  @override
  String get confirmNewPassword => 'Confirm New Password';

  @override
  String get confirmTransfer => 'Confirm Transfer';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get copyInviteLink => 'Copy Link';

  @override
  String get createAccount => 'Create Account';

  @override
  String get createProfile => 'Create Profile';

  @override
  String currentCommissionRate(Object rate) {
    return 'Current commission rate: $rate%';
  }

  @override
  String get days => 'Days';

  @override
  String get defaultNameserver => 'Default nameserver';

  @override
  String get emailAddress => 'Email Address';

  @override
  String get emailVerificationCode => 'Email Verification Code';

  @override
  String get enterEmailForReset =>
      'Please enter your email address and we will send a verification code to your email';

  @override
  String get enterTransferAmount => 'Enter transfer amount';

  @override
  String get enterTransferAmountError => 'Please enter transfer amount';

  @override
  String get fallback => 'Fallback';

  @override
  String get fillInfoToRegister =>
      'Please fill in the following information to complete registration';

  @override
  String get filterSystemApp => 'Filter system app';

  @override
  String get forgotPassword => 'Forgot Password';

  @override
  String get friendInviteReward =>
      'Earn commission when your invited friends spend';

  @override
  String get generatingInviteCode => 'Generating invite code...';

  @override
  String get geoipCode => 'Geoip code';

  @override
  String get hotkeyConflict => 'Hotkey conflict';

  @override
  String get iUnderstand => 'I Understand';

  @override
  String get invalidTransferAmount => 'Please enter valid transfer amount';

  @override
  String get invite => 'Invite';

  @override
  String get inviteCode => 'Invite Code';

  @override
  String get inviteCodeGenFailed => 'Invite code generation failed';

  @override
  String get inviteCodeIncorrect =>
      'Invite code may be incorrect, please check and re-enter';

  @override
  String get inviteCodeOptional => 'Invite Code (optional)';

  @override
  String get inviteCodeRequired => 'Invite Code Required';

  @override
  String get inviteCodeRequiredMessage =>
      'Registration requires an invite code. Please contact a registered user to get an invite code before registering.';

  @override
  String get inviteRegisterReward =>
      'Invite friends to register and subscribe to earn commission';

  @override
  String get inviteRules => 'Invite Rules';

  @override
  String get inviteStats => 'Invite Stats';

  @override
  String get ipcidr => 'Ipcidr';

  @override
  String get iosChannel => 'Link';

  @override
  String get iosCore => 'Núcleo';

  @override
  String get iosTunnel => 'Tunnel';

  @override
  String get notReady => 'Not ready';

  @override
  String get ready => 'Ready';

  @override
  String get just => 'Just';

  @override
  String get loadMore => 'Load More';

  @override
  String get loggedOutSuccess => 'Logged out successfully';

  @override
  String get loginNow => 'Login Now';

  @override
  String get logout => 'Logout';

  @override
  String get logoutConfirmMsg =>
      'Are you sure to logout? You need to login again.';

  @override
  String logoutFailed(Object error) {
    return 'Logout failed: $error';
  }

  @override
  String maxTransferable(Object amount) {
    return 'Max transferable: ¥$amount';
  }

  @override
  String get minutes => 'Minutes';

  @override
  String get months => 'Months';

  @override
  String get myInviteQr => 'My Invite QR';

  @override
  String get nameserver => 'Nameserver';

  @override
  String get nameserverPolicy => 'Nameserver policy';

  @override
  String get networkDetection => 'Network detection';

  @override
  String get newPassword => 'New Password';

  @override
  String get noCommissionRecord => 'No commission records';

  @override
  String get noInvitationData => 'No invitation data';

  @override
  String get noProxy => 'No proxy';

  @override
  String orderAmount(Object amount) {
    return 'Order amount: $amount';
  }

  @override
  String orderNumber(Object orderNo) {
    return 'Order: $orderNo';
  }

  @override
  String pageNumber(Object page) {
    return 'Page $page';
  }

  @override
  String get passwordMin8Chars => 'Password must be at least 8 characters';

  @override
  String get passwordMax64Chars => 'Password must be at most 64 characters';

  @override
  String get passwordMinLength => 'Password must be at least 6 characters';

  @override
  String get passwordMismatch => 'Passwords do not match';

  @override
  String get passwordResetFailed => 'Password reset failed';

  @override
  String get passwordResetSuccessful =>
      'Password reset successful! Please login with your new password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get pendingCommission => 'Pending';

  @override
  String get pleaseConfirmNewPassword => 'Please re-enter new password';

  @override
  String get pleaseConfirmPassword => 'Please confirm password';

  @override
  String get pleaseEnterAtLeast8CharsPassword =>
      'Please enter at least 8 characters password';

  @override
  String get pleaseEnterEmail => 'Please enter email address';

  @override
  String get pleaseEnterEmailAddress => 'Please enter email address';

  @override
  String get pleaseEnterEmailVerificationCode =>
      'Please enter email verification code';

  @override
  String get pleaseEnterInviteCode => 'Please enter invite code';

  @override
  String get pleaseEnterNewPassword => 'Please enter new password';

  @override
  String get pleaseEnterPassword => 'Please enter password';

  @override
  String get pleaseEnterValidEmail => 'Please enter a valid email address';

  @override
  String get pleaseEnterValidEmailAddress =>
      'Please enter a valid email address';

  @override
  String get pleaseEnterValidVerificationCode =>
      'Please enter a valid verification code';

  @override
  String get pleaseEnterVerificationCode =>
      'Please enter email verification code';

  @override
  String get pleaseEnterYourEmailAddress => 'Please enter your email address';

  @override
  String get pleaseReEnterPassword => 'Please re-enter password';

  @override
  String get recovery => 'Recovery';

  @override
  String get refresh => 'Refresh';

  @override
  String get registerAccount => 'Register Account';

  @override
  String get rememberPassword => 'Remember your password?';

  @override
  String get rename => 'Rename';

  @override
  String get resendVerificationCode => 'Resend Verification Code';

  @override
  String get resetPassword => 'Reset Password';

  @override
  String get saveQr => 'Save QR';

  @override
  String get saveQrCodeFeature => 'Save QR feature coming soon';

  @override
  String get selectTheme => 'Select Theme';

  @override
  String get sendCodeFailed => 'Failed to send verification code';

  @override
  String get sendVerificationCode => 'Send Verification Code';

  @override
  String sendVerificationCodeFailed(Object e) {
    return 'Failed to send verification code: $e';
  }

  @override
  String get setNewPassword => 'Set New Password';

  @override
  String get subscriptionExpired => 'Subscription expired';

  @override
  String subscriptionExpiredDetail(Object date) {
    return 'Plan expired on $date, please renew to continue using';
  }

  @override
  String get subscriptionExpiresToday => 'Subscription expires today';

  @override
  String get subscriptionExpiresTodayDetail =>
      'Plan will expire today, please renew immediately to avoid service interruption';

  @override
  String get subscriptionExpiringInDays => 'Subscription expiring soon';

  @override
  String subscriptionExpiringInDaysDetail(Object days) {
    return 'Plan will expire in $days days, please renew in time';
  }

  @override
  String get subscriptionNoSubscription => 'No subscription';

  @override
  String get subscriptionNoSubscriptionDetail =>
      'No available subscription plan found, please purchase a plan to use';

  @override
  String get subscriptionNotLoggedIn => 'Not logged in';

  @override
  String get subscriptionNotLoggedInDetail => 'Please login first';

  @override
  String get subscriptionTrafficExhausted => 'Traffic exhausted';

  @override
  String get subscriptionTrafficExhaustedDetail =>
      'Plan traffic has been used up, please purchase more traffic or upgrade plan';

  @override
  String get subscriptionValid => 'Subscription valid';

  @override
  String subscriptionValidDetail(Object days) {
    return 'Subscription will expire in $days days';
  }

  @override
  String get switchTheme => 'Switch Theme';

  @override
  String get totalCommission => 'Earnings';

  @override
  String get totalInvites => 'Invites';

  @override
  String totalRecords(Object count) {
    return 'Total $count records';
  }

  @override
  String get transfer => 'Transfer';

  @override
  String get transferAmount => 'Transfer Amount';

  @override
  String transferAmountExceeded(Object amount) {
    return 'Transfer amount cannot exceed ¥$amount';
  }

  @override
  String transferFailed(Object error) {
    return 'Transfer failed: $error';
  }

  @override
  String get transferNote =>
      'Transferred balance can be used for in-app purchases';

  @override
  String get transferSuccess => 'Transfer Success!';

  @override
  String transferSuccessMsg(Object amount) {
    return 'Transfer success! Transferred ¥$amount to wallet';
  }

  @override
  String get transferToWallet => 'Transfer to Wallet';

  @override
  String get transferring => 'Transferring...';

  @override
  String get userCenter => 'User Center';

  @override
  String get verificationCode => 'Verification Code';

  @override
  String get verificationCode6Digits => 'Verification code should be 6 digits';

  @override
  String get verificationCodeSent =>
      'Verification code has been sent to your email, please check';

  @override
  String get verificationCodeSentCheckEmail =>
      'Verification code sent, please check your email';

  @override
  String verificationCodeSentTo(Object email) {
    return 'Verification code has been sent to $email, please check and enter the verification code and new password';
  }

  @override
  String get viewHistory => 'View History';

  @override
  String get walletBalance => 'Balance';

  @override
  String get walletDetails => 'Wallet Details';

  @override
  String get withdraw => 'Withdraw';

  @override
  String get withdrawCommission => 'Withdraw Commission';

  @override
  String get withdrawalAvailable => 'Available commission can be withdrawn';

  @override
  String get xboard => 'My';

  @override
  String get xboard24HourCustomerService => '24-hour customer service support';

  @override
  String get xboardAfterPurchasingPlan =>
      'After purchasing a plan, you will enjoy:';

  @override
  String get xboardBuyMoreTrafficOrUpgrade =>
      'Please buy more traffic or upgrade plan';

  @override
  String get xboardConfirm => 'Confirm';

  @override
  String get xboardConfirmAction => 'Confirm';

  @override
  String get xboardConnectGlobalQualityNodes =>
      'Connect to global quality nodes';

  @override
  String get xboardDays => 'days';

  @override
  String get xboardEmail => 'Email';

  @override
  String get xboardEnjoyFastNetworkExperience =>
      'Enjoy fast network experience';

  @override
  String get xboardExpiryTime => 'Expiry time';

  @override
  String get xboardForgotPassword => 'Forgot Password';

  @override
  String get xboardGlobalNodes => 'Global nodes';

  @override
  String get xboardHandleLater => 'Handle later';

  @override
  String get xboardHighSpeedNetwork => 'High-speed network';

  @override
  String get xboardHome => 'Home';

  @override
  String get xboardInviteCode => 'Invite Code';

  @override
  String get xboardLogin => 'Login';

  @override
  String get xboardLoginSuccess => 'Login successful';

  @override
  String get xboardLoginToViewSubscription =>
      'Please login to view subscription usage';

  @override
  String get xboardNoAvailablePlan => 'No available plan';

  @override
  String get xboardNoAvailableSubscription => 'No available subscription';

  @override
  String get xboardNoSubscriptionInfo => 'No subscription information';

  @override
  String get xboardPassword => 'Password';

  @override
  String get xboardProfessionalSupport => 'Professional support';

  @override
  String get xboardProtectNetworkPrivacy => 'Protect your network privacy';

  @override
  String get xboardPurchasePlan => 'Purchase plan';

  @override
  String get xboardPurchaseSubscription => 'Purchase subscription';

  @override
  String get xboardPurchaseSubscriptionToUse =>
      'Please purchase a subscription to use';

  @override
  String get xboardPurchaseTraffic => 'Purchase traffic';

  @override
  String get xboardRefresh => 'Refresh';

  @override
  String get xboardRefreshStatus => 'Refresh status';

  @override
  String get xboardRegister => 'Register';

  @override
  String get xboardRegisterSuccess =>
      'Registration successful! Redirecting to login page...';

  @override
  String get xboardRememberPassword => 'Remember Password';

  @override
  String get xboardRenewPlan => 'Renew plan';

  @override
  String get xboardRenewToContinue => 'Please renew to continue using';

  @override
  String xboardRunningTime(Object time) {
    return 'Running time: $time';
  }

  @override
  String get xboardSecureEncryption => 'Secure encryption';

  @override
  String get xboardStartProxy => 'Start Proxy';

  @override
  String get xboardStop => 'Stop';

  @override
  String get xboardStopProxy => 'Stop Proxy';

  @override
  String get xboardSubscription => 'Subscription';

  @override
  String get xboardSubscriptionExpired => 'Subscription expired';

  @override
  String get xboardSubscriptionHasExpired => 'Subscription has expired';

  @override
  String get xboardSubscriptionStatus => 'Subscription status';

  @override
  String get xboardSwitch => 'Switch';

  @override
  String get xboardTokenExpiredContent =>
      'Your login session has expired. Please login again to continue.';

  @override
  String get xboardTraffic => 'Traffic';

  @override
  String get xboardTrafficExhausted => 'Traffic exhausted';

  @override
  String get xboardTrafficUsedUp => 'Traffic used up';

  @override
  String get xboardUpdateSubscription => 'Update subscription';

  @override
  String get xboardUsed => 'Used';

  @override
  String get xboardUsedTraffic => 'Used';

  @override
  String get xboardValidityPeriod => 'Expires';

  @override
  String get years => 'Years';
}
