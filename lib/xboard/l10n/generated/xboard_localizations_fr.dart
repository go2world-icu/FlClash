// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'xboard_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class XBoardLocalizationsFr extends XBoardLocalizations {
  XBoardLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get routeMode => 'Mode de routage';

  @override
  String get ruleMode => 'Mode règles';

  @override
  String get globalMode => 'Mode global';

  @override
  String get directMode => 'Mode direct';

  @override
  String get excludedDomains => 'Domaines exclus';

  @override
  String get excludedDomainsDesc =>
      'Les domaines exclus contournent le proxy HTTP système ; le trafic TUN suit toujours les règles.';

  @override
  String get adblockRules => 'Blocage des pubs Home DNS';

  @override
  String get profileResources => 'Ressources de profil';

  @override
  String get resourcesBasic => 'De base';

  @override
  String get resourcesAdvanced => 'Avancées';

  @override
  String get certificate => 'Certificat';

  @override
  String get mitmTrustNotGenerated => 'Non généré';

  @override
  String get mitmNoCertificateTip =>
      'Le déchiffrement HTTPS nécessite un certificat racine que ToWorld génère sur cet appareil.';

  @override
  String get generate => 'Générer';

  @override
  String vpnAddress(Object family) {
    return 'CIDR $family';
  }

  @override
  String get tailnetInboundPorts => 'Ports entrants';

  @override
  String get unsupportedVersion => 'Indisponible dans cette version';

  @override
  String get ruleManager => 'Gestion des règles';

  @override
  String get manualRules => 'Règles manuelles';

  @override
  String get remoteRuleSources => 'Sources de règles distantes';

  @override
  String get importRuleSource => 'Importer depuis une URL';

  @override
  String get moveRuleUp => 'Monter';

  @override
  String get moveRuleDown => 'Descendre';

  @override
  String get deleteRuleConfirm => 'Supprimer cette règle ou cette source ?';

  @override
  String get ruleActionFailed => 'Échec de l\'opération sur les règles';

  @override
  String get ruleManagerDesc =>
      'Les règles sont évaluées de haut en bas et s\'appliquent aux profils avec extension standard. Pour utiliser un proxy, choisissez un groupe du profil actif ; PROXY n\'est valide que si un groupe porte ce nom.';

  @override
  String get ruleSourceName => 'Nom (facultatif)';

  @override
  String get ruleSourceUrl => 'URL HTTPS';

  @override
  String get ruleSourceHttpsOnly => 'Saisissez une URL HTTPS valide';

  @override
  String get remoteRuleFormat =>
      'Accepte les règles Clash telles que DOMAIN-SUFFIX,example.com,REJECT. La mise à jour est manuelle.';

  @override
  String get ruleMatchType => 'Type de correspondance';

  @override
  String get ruleMatchValue => 'Domaine ou IP';

  @override
  String get rulePolicy => 'Action ou groupe de proxys';

  @override
  String get invalidMemberRule => 'Vérifiez la valeur et l\'action';

  @override
  String get proxyGroupTip =>
      'Choisissez DIRECT, REJECT, GLOBAL ou un groupe du profil actif.';

  @override
  String get adblockRulesDesc =>
      'Bloque les domaines publicitaires et de suivi des apps chinoises. Peut affecter les directs Douyin et le DNS chiffré. S\'applique aux profils avec extension standard.';

  @override
  String get adblockRuleSource => 'Source des règles';

  @override
  String get adblockRuleFailed =>
      'Impossible de mettre à jour les règles de blocage';

  @override
  String get updateAdblockRules => 'Mettre à jour les règles';

  @override
  String get activeTunStack => 'Pile TUN active';

  @override
  String get followProfile => 'Suivre le profil';

  @override
  String get directUseSystemDns =>
      'Utiliser le DNS système pour les connexions directes';

  @override
  String get proxyMatchDomains => 'Domaines du proxy système';

  @override
  String get proxyMatchDomainsDesc =>
      'Le proxy système s’applique à ces domaines. Laissez la liste vide pour inclure tous les domaines.';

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
  String get iosCore => 'Cœur';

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
