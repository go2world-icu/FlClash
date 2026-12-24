import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'xboard_localizations_en.dart';
import 'xboard_localizations_es.dart';
import 'xboard_localizations_fr.dart';
import 'xboard_localizations_ja.dart';
import 'xboard_localizations_ko.dart';
import 'xboard_localizations_ru.dart';
import 'xboard_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of XBoardLocalizations
/// returned by `XBoardLocalizations.of(context)`.
///
/// Applications need to include `XBoardLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/xboard_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: XBoardLocalizations.localizationsDelegates,
///   supportedLocales: XBoardLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the XBoardLocalizations.supportedLocales
/// property.
abstract class XBoardLocalizations {
  XBoardLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static XBoardLocalizations? of(BuildContext context) {
    return Localizations.of<XBoardLocalizations>(context, XBoardLocalizations);
  }

  static const LocalizationsDelegate<XBoardLocalizations> delegate =
      _XBoardLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('ja'),
    Locale('ko'),
    Locale('ru'),
    Locale('zh'),
  ];

  /// No description provided for @routeMode.
  ///
  /// In en, this message translates to:
  /// **'Route mode'**
  String get routeMode;

  /// No description provided for @ruleMode.
  ///
  /// In en, this message translates to:
  /// **'Rule mode'**
  String get ruleMode;

  /// No description provided for @globalMode.
  ///
  /// In en, this message translates to:
  /// **'Global mode'**
  String get globalMode;

  /// No description provided for @directMode.
  ///
  /// In en, this message translates to:
  /// **'Direct mode'**
  String get directMode;

  /// No description provided for @excludedDomains.
  ///
  /// In en, this message translates to:
  /// **'Excluded domains'**
  String get excludedDomains;

  /// No description provided for @excludedDomainsDesc.
  ///
  /// In en, this message translates to:
  /// **'Excluded domains bypass the system HTTP proxy; TUN routing still follows the rules.'**
  String get excludedDomainsDesc;

  /// No description provided for @adblockRules.
  ///
  /// In en, this message translates to:
  /// **'Home DNS Adblock'**
  String get adblockRules;

  /// No description provided for @profileResources.
  ///
  /// In en, this message translates to:
  /// **'Profile resources'**
  String get profileResources;

  /// No description provided for @resourcesBasic.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get resourcesBasic;

  /// No description provided for @resourcesAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get resourcesAdvanced;

  /// No description provided for @certificate.
  ///
  /// In en, this message translates to:
  /// **'Certificate'**
  String get certificate;

  /// No description provided for @mitmTrustNotGenerated.
  ///
  /// In en, this message translates to:
  /// **'Not generated'**
  String get mitmTrustNotGenerated;

  /// No description provided for @mitmNoCertificateTip.
  ///
  /// In en, this message translates to:
  /// **'Decrypting HTTPS needs a root certificate that ToWorld generates on this device.'**
  String get mitmNoCertificateTip;

  /// No description provided for @generate.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get generate;

  /// No description provided for @vpnAddress.
  ///
  /// In en, this message translates to:
  /// **'{family} CIDR'**
  String vpnAddress(Object family);

  /// No description provided for @tailnetInboundPorts.
  ///
  /// In en, this message translates to:
  /// **'Inbound ports'**
  String get tailnetInboundPorts;

  /// No description provided for @unsupportedVersion.
  ///
  /// In en, this message translates to:
  /// **'Unavailable in this version'**
  String get unsupportedVersion;

  /// No description provided for @ruleManager.
  ///
  /// In en, this message translates to:
  /// **'Rule management'**
  String get ruleManager;

  /// No description provided for @manualRules.
  ///
  /// In en, this message translates to:
  /// **'Manual rules'**
  String get manualRules;

  /// No description provided for @remoteRuleSources.
  ///
  /// In en, this message translates to:
  /// **'Remote rule sources'**
  String get remoteRuleSources;

  /// No description provided for @importRuleSource.
  ///
  /// In en, this message translates to:
  /// **'Import from URL'**
  String get importRuleSource;

  /// No description provided for @moveRuleUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveRuleUp;

  /// No description provided for @moveRuleDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveRuleDown;

  /// No description provided for @deleteRuleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this rule or source?'**
  String get deleteRuleConfirm;

  /// No description provided for @ruleActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Rule operation failed'**
  String get ruleActionFailed;

  /// No description provided for @ruleManagerDesc.
  ///
  /// In en, this message translates to:
  /// **'Rules match from top to bottom and apply to profiles using the standard extension. To proxy traffic, select a group that exists in the active profile; PROXY is only valid if it is a group name.'**
  String get ruleManagerDesc;

  /// No description provided for @ruleSourceName.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get ruleSourceName;

  /// No description provided for @ruleSourceUrl.
  ///
  /// In en, this message translates to:
  /// **'HTTPS URL'**
  String get ruleSourceUrl;

  /// No description provided for @ruleSourceHttpsOnly.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid HTTPS URL'**
  String get ruleSourceHttpsOnly;

  /// No description provided for @remoteRuleFormat.
  ///
  /// In en, this message translates to:
  /// **'Supports Clash rules such as DOMAIN-SUFFIX,example.com,REJECT. The source is updated only when you choose Update.'**
  String get remoteRuleFormat;

  /// No description provided for @ruleMatchType.
  ///
  /// In en, this message translates to:
  /// **'Match type'**
  String get ruleMatchType;

  /// No description provided for @ruleMatchValue.
  ///
  /// In en, this message translates to:
  /// **'Domain or IP'**
  String get ruleMatchValue;

  /// No description provided for @rulePolicy.
  ///
  /// In en, this message translates to:
  /// **'Action or proxy group'**
  String get rulePolicy;

  /// No description provided for @invalidMemberRule.
  ///
  /// In en, this message translates to:
  /// **'Check the match value and action'**
  String get invalidMemberRule;

  /// No description provided for @proxyGroupTip.
  ///
  /// In en, this message translates to:
  /// **'Choose DIRECT, REJECT, GLOBAL, or a proxy group in the active profile.'**
  String get proxyGroupTip;

  /// No description provided for @adblockRulesDesc.
  ///
  /// In en, this message translates to:
  /// **'Blocks ad and tracking domains in Chinese apps. May affect Douyin live streams and encrypted DNS. Applies to profiles using the standard extension.'**
  String get adblockRulesDesc;

  /// No description provided for @adblockRuleSource.
  ///
  /// In en, this message translates to:
  /// **'Rule source'**
  String get adblockRuleSource;

  /// No description provided for @adblockRuleFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update adblock rules'**
  String get adblockRuleFailed;

  /// No description provided for @updateAdblockRules.
  ///
  /// In en, this message translates to:
  /// **'Update rules'**
  String get updateAdblockRules;

  /// No description provided for @activeTunStack.
  ///
  /// In en, this message translates to:
  /// **'Active TUN stack'**
  String get activeTunStack;

  /// No description provided for @followProfile.
  ///
  /// In en, this message translates to:
  /// **'Follow profile'**
  String get followProfile;

  /// No description provided for @directUseSystemDns.
  ///
  /// In en, this message translates to:
  /// **'Use system DNS for direct connections'**
  String get directUseSystemDns;

  /// No description provided for @proxyMatchDomains.
  ///
  /// In en, this message translates to:
  /// **'System proxy domains'**
  String get proxyMatchDomains;

  /// No description provided for @proxyMatchDomainsDesc.
  ///
  /// In en, this message translates to:
  /// **'The system proxy applies to these domains. Leave empty to proxy all domains.'**
  String get proxyMatchDomainsDesc;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccount;

  /// No description provided for @appDesc.
  ///
  /// In en, this message translates to:
  /// **'Processing app related settings'**
  String get appDesc;

  /// No description provided for @application.
  ///
  /// In en, this message translates to:
  /// **'Application'**
  String get application;

  /// No description provided for @availableCommission.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get availableCommission;

  /// No description provided for @backToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to Login'**
  String get backToLogin;

  /// No description provided for @checkNetwork.
  ///
  /// In en, this message translates to:
  /// **'Please check network and retry'**
  String get checkNetwork;

  /// No description provided for @checking.
  ///
  /// In en, this message translates to:
  /// **'Checking...'**
  String get checking;

  /// No description provided for @commissionHistory.
  ///
  /// In en, this message translates to:
  /// **'Commission History'**
  String get commissionHistory;

  /// No description provided for @commissionRate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get commissionRate;

  /// No description provided for @commissionSettled.
  ///
  /// In en, this message translates to:
  /// **'Commission settled after friend subscription'**
  String get commissionSettled;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @confirmLogout.
  ///
  /// In en, this message translates to:
  /// **'Confirm Logout'**
  String get confirmLogout;

  /// No description provided for @confirmNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm New Password'**
  String get confirmNewPassword;

  /// No description provided for @confirmTransfer.
  ///
  /// In en, this message translates to:
  /// **'Confirm Transfer'**
  String get confirmTransfer;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedToClipboard;

  /// No description provided for @copyInviteLink.
  ///
  /// In en, this message translates to:
  /// **'Copy Link'**
  String get copyInviteLink;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @createProfile.
  ///
  /// In en, this message translates to:
  /// **'Create Profile'**
  String get createProfile;

  /// No description provided for @currentCommissionRate.
  ///
  /// In en, this message translates to:
  /// **'Current commission rate: {rate}%'**
  String currentCommissionRate(Object rate);

  /// No description provided for @days.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get days;

  /// No description provided for @defaultNameserver.
  ///
  /// In en, this message translates to:
  /// **'Default nameserver'**
  String get defaultNameserver;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get emailAddress;

  /// No description provided for @emailVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Email Verification Code'**
  String get emailVerificationCode;

  /// No description provided for @enterEmailForReset.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email address and we will send a verification code to your email'**
  String get enterEmailForReset;

  /// No description provided for @enterTransferAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter transfer amount'**
  String get enterTransferAmount;

  /// No description provided for @enterTransferAmountError.
  ///
  /// In en, this message translates to:
  /// **'Please enter transfer amount'**
  String get enterTransferAmountError;

  /// No description provided for @fallback.
  ///
  /// In en, this message translates to:
  /// **'Fallback'**
  String get fallback;

  /// No description provided for @fillInfoToRegister.
  ///
  /// In en, this message translates to:
  /// **'Please fill in the following information to complete registration'**
  String get fillInfoToRegister;

  /// No description provided for @filterSystemApp.
  ///
  /// In en, this message translates to:
  /// **'Filter system app'**
  String get filterSystemApp;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password'**
  String get forgotPassword;

  /// No description provided for @friendInviteReward.
  ///
  /// In en, this message translates to:
  /// **'Earn commission when your invited friends spend'**
  String get friendInviteReward;

  /// No description provided for @generatingInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Generating invite code...'**
  String get generatingInviteCode;

  /// No description provided for @geoipCode.
  ///
  /// In en, this message translates to:
  /// **'Geoip code'**
  String get geoipCode;

  /// No description provided for @hotkeyConflict.
  ///
  /// In en, this message translates to:
  /// **'Hotkey conflict'**
  String get hotkeyConflict;

  /// No description provided for @iUnderstand.
  ///
  /// In en, this message translates to:
  /// **'I Understand'**
  String get iUnderstand;

  /// No description provided for @invalidTransferAmount.
  ///
  /// In en, this message translates to:
  /// **'Please enter valid transfer amount'**
  String get invalidTransferAmount;

  /// No description provided for @invite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get invite;

  /// No description provided for @inviteCode.
  ///
  /// In en, this message translates to:
  /// **'Invite Code'**
  String get inviteCode;

  /// No description provided for @inviteCodeGenFailed.
  ///
  /// In en, this message translates to:
  /// **'Invite code generation failed'**
  String get inviteCodeGenFailed;

  /// No description provided for @inviteCodeIncorrect.
  ///
  /// In en, this message translates to:
  /// **'Invite code may be incorrect, please check and re-enter'**
  String get inviteCodeIncorrect;

  /// No description provided for @inviteCodeOptional.
  ///
  /// In en, this message translates to:
  /// **'Invite Code (optional)'**
  String get inviteCodeOptional;

  /// No description provided for @inviteCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Invite Code Required'**
  String get inviteCodeRequired;

  /// No description provided for @inviteCodeRequiredMessage.
  ///
  /// In en, this message translates to:
  /// **'Registration requires an invite code. Please contact a registered user to get an invite code before registering.'**
  String get inviteCodeRequiredMessage;

  /// No description provided for @inviteRegisterReward.
  ///
  /// In en, this message translates to:
  /// **'Invite friends to register and subscribe to earn commission'**
  String get inviteRegisterReward;

  /// No description provided for @inviteRules.
  ///
  /// In en, this message translates to:
  /// **'Invite Rules'**
  String get inviteRules;

  /// No description provided for @inviteStats.
  ///
  /// In en, this message translates to:
  /// **'Invite Stats'**
  String get inviteStats;

  /// No description provided for @ipcidr.
  ///
  /// In en, this message translates to:
  /// **'Ipcidr'**
  String get ipcidr;

  /// No description provided for @iosChannel.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get iosChannel;

  /// No description provided for @iosCore.
  ///
  /// In en, this message translates to:
  /// **'Core'**
  String get iosCore;

  /// No description provided for @iosTunnel.
  ///
  /// In en, this message translates to:
  /// **'Tunnel'**
  String get iosTunnel;

  /// No description provided for @notReady.
  ///
  /// In en, this message translates to:
  /// **'Not ready'**
  String get notReady;

  /// No description provided for @ready.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get ready;

  /// No description provided for @just.
  ///
  /// In en, this message translates to:
  /// **'Just'**
  String get just;

  /// No description provided for @loadMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get loadMore;

  /// No description provided for @loggedOutSuccess.
  ///
  /// In en, this message translates to:
  /// **'Logged out successfully'**
  String get loggedOutSuccess;

  /// No description provided for @loginNow.
  ///
  /// In en, this message translates to:
  /// **'Login Now'**
  String get loginNow;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @logoutConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'Are you sure to logout? You need to login again.'**
  String get logoutConfirmMsg;

  /// No description provided for @logoutFailed.
  ///
  /// In en, this message translates to:
  /// **'Logout failed: {error}'**
  String logoutFailed(Object error);

  /// No description provided for @maxTransferable.
  ///
  /// In en, this message translates to:
  /// **'Max transferable: ¥{amount}'**
  String maxTransferable(Object amount);

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get minutes;

  /// No description provided for @months.
  ///
  /// In en, this message translates to:
  /// **'Months'**
  String get months;

  /// No description provided for @myInviteQr.
  ///
  /// In en, this message translates to:
  /// **'My Invite QR'**
  String get myInviteQr;

  /// No description provided for @nameserver.
  ///
  /// In en, this message translates to:
  /// **'Nameserver'**
  String get nameserver;

  /// No description provided for @nameserverPolicy.
  ///
  /// In en, this message translates to:
  /// **'Nameserver policy'**
  String get nameserverPolicy;

  /// No description provided for @networkDetection.
  ///
  /// In en, this message translates to:
  /// **'Network detection'**
  String get networkDetection;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get newPassword;

  /// No description provided for @noCommissionRecord.
  ///
  /// In en, this message translates to:
  /// **'No commission records'**
  String get noCommissionRecord;

  /// No description provided for @noInvitationData.
  ///
  /// In en, this message translates to:
  /// **'No invitation data'**
  String get noInvitationData;

  /// No description provided for @noProxy.
  ///
  /// In en, this message translates to:
  /// **'No proxy'**
  String get noProxy;

  /// No description provided for @orderAmount.
  ///
  /// In en, this message translates to:
  /// **'Order amount: {amount}'**
  String orderAmount(Object amount);

  /// No description provided for @orderNumber.
  ///
  /// In en, this message translates to:
  /// **'Order: {orderNo}'**
  String orderNumber(Object orderNo);

  /// No description provided for @pageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String pageNumber(Object page);

  /// No description provided for @passwordMin8Chars.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get passwordMin8Chars;

  /// No description provided for @passwordMax64Chars.
  ///
  /// In en, this message translates to:
  /// **'Password must be at most 64 characters'**
  String get passwordMax64Chars;

  /// No description provided for @passwordMinLength.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get passwordMinLength;

  /// No description provided for @passwordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordMismatch;

  /// No description provided for @passwordResetFailed.
  ///
  /// In en, this message translates to:
  /// **'Password reset failed'**
  String get passwordResetFailed;

  /// No description provided for @passwordResetSuccessful.
  ///
  /// In en, this message translates to:
  /// **'Password reset successful! Please login with your new password'**
  String get passwordResetSuccessful;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @pendingCommission.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pendingCommission;

  /// No description provided for @pleaseConfirmNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Please re-enter new password'**
  String get pleaseConfirmNewPassword;

  /// No description provided for @pleaseConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Please confirm password'**
  String get pleaseConfirmPassword;

  /// No description provided for @pleaseEnterAtLeast8CharsPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter at least 8 characters password'**
  String get pleaseEnterAtLeast8CharsPassword;

  /// No description provided for @pleaseEnterEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter email address'**
  String get pleaseEnterEmail;

  /// No description provided for @pleaseEnterEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Please enter email address'**
  String get pleaseEnterEmailAddress;

  /// No description provided for @pleaseEnterEmailVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Please enter email verification code'**
  String get pleaseEnterEmailVerificationCode;

  /// No description provided for @pleaseEnterInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Please enter invite code'**
  String get pleaseEnterInviteCode;

  /// No description provided for @pleaseEnterNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter new password'**
  String get pleaseEnterNewPassword;

  /// No description provided for @pleaseEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter password'**
  String get pleaseEnterPassword;

  /// No description provided for @pleaseEnterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address'**
  String get pleaseEnterValidEmail;

  /// No description provided for @pleaseEnterValidEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address'**
  String get pleaseEnterValidEmailAddress;

  /// No description provided for @pleaseEnterValidVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid verification code'**
  String get pleaseEnterValidVerificationCode;

  /// No description provided for @pleaseEnterVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Please enter email verification code'**
  String get pleaseEnterVerificationCode;

  /// No description provided for @pleaseEnterYourEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email address'**
  String get pleaseEnterYourEmailAddress;

  /// No description provided for @pleaseReEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please re-enter password'**
  String get pleaseReEnterPassword;

  /// No description provided for @recovery.
  ///
  /// In en, this message translates to:
  /// **'Recovery'**
  String get recovery;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @registerAccount.
  ///
  /// In en, this message translates to:
  /// **'Register Account'**
  String get registerAccount;

  /// No description provided for @rememberPassword.
  ///
  /// In en, this message translates to:
  /// **'Remember your password?'**
  String get rememberPassword;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @resendVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Resend Verification Code'**
  String get resendVerificationCode;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// No description provided for @saveQr.
  ///
  /// In en, this message translates to:
  /// **'Save QR'**
  String get saveQr;

  /// No description provided for @saveQrCodeFeature.
  ///
  /// In en, this message translates to:
  /// **'Save QR feature coming soon'**
  String get saveQrCodeFeature;

  /// No description provided for @selectTheme.
  ///
  /// In en, this message translates to:
  /// **'Select Theme'**
  String get selectTheme;

  /// No description provided for @sendCodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to send verification code'**
  String get sendCodeFailed;

  /// No description provided for @sendVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Send Verification Code'**
  String get sendVerificationCode;

  /// No description provided for @sendVerificationCodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to send verification code: {e}'**
  String sendVerificationCodeFailed(Object e);

  /// No description provided for @setNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Set New Password'**
  String get setNewPassword;

  /// No description provided for @subscriptionExpired.
  ///
  /// In en, this message translates to:
  /// **'Subscription expired'**
  String get subscriptionExpired;

  /// No description provided for @subscriptionExpiredDetail.
  ///
  /// In en, this message translates to:
  /// **'Plan expired on {date}, please renew to continue using'**
  String subscriptionExpiredDetail(Object date);

  /// No description provided for @subscriptionExpiresToday.
  ///
  /// In en, this message translates to:
  /// **'Subscription expires today'**
  String get subscriptionExpiresToday;

  /// No description provided for @subscriptionExpiresTodayDetail.
  ///
  /// In en, this message translates to:
  /// **'Plan will expire today, please renew immediately to avoid service interruption'**
  String get subscriptionExpiresTodayDetail;

  /// No description provided for @subscriptionExpiringInDays.
  ///
  /// In en, this message translates to:
  /// **'Subscription expiring soon'**
  String get subscriptionExpiringInDays;

  /// No description provided for @subscriptionExpiringInDaysDetail.
  ///
  /// In en, this message translates to:
  /// **'Plan will expire in {days} days, please renew in time'**
  String subscriptionExpiringInDaysDetail(Object days);

  /// No description provided for @subscriptionNoSubscription.
  ///
  /// In en, this message translates to:
  /// **'No subscription'**
  String get subscriptionNoSubscription;

  /// No description provided for @subscriptionNoSubscriptionDetail.
  ///
  /// In en, this message translates to:
  /// **'No available subscription plan found, please purchase a plan to use'**
  String get subscriptionNoSubscriptionDetail;

  /// No description provided for @subscriptionNotLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'Not logged in'**
  String get subscriptionNotLoggedIn;

  /// No description provided for @subscriptionNotLoggedInDetail.
  ///
  /// In en, this message translates to:
  /// **'Please login first'**
  String get subscriptionNotLoggedInDetail;

  /// No description provided for @subscriptionTrafficExhausted.
  ///
  /// In en, this message translates to:
  /// **'Traffic exhausted'**
  String get subscriptionTrafficExhausted;

  /// No description provided for @subscriptionTrafficExhaustedDetail.
  ///
  /// In en, this message translates to:
  /// **'Plan traffic has been used up, please purchase more traffic or upgrade plan'**
  String get subscriptionTrafficExhaustedDetail;

  /// No description provided for @subscriptionValid.
  ///
  /// In en, this message translates to:
  /// **'Subscription valid'**
  String get subscriptionValid;

  /// No description provided for @subscriptionValidDetail.
  ///
  /// In en, this message translates to:
  /// **'Subscription will expire in {days} days'**
  String subscriptionValidDetail(Object days);

  /// No description provided for @switchTheme.
  ///
  /// In en, this message translates to:
  /// **'Switch Theme'**
  String get switchTheme;

  /// No description provided for @totalCommission.
  ///
  /// In en, this message translates to:
  /// **'Earnings'**
  String get totalCommission;

  /// No description provided for @totalInvites.
  ///
  /// In en, this message translates to:
  /// **'Invites'**
  String get totalInvites;

  /// No description provided for @totalRecords.
  ///
  /// In en, this message translates to:
  /// **'Total {count} records'**
  String totalRecords(Object count);

  /// No description provided for @transfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transfer;

  /// No description provided for @transferAmount.
  ///
  /// In en, this message translates to:
  /// **'Transfer Amount'**
  String get transferAmount;

  /// No description provided for @transferAmountExceeded.
  ///
  /// In en, this message translates to:
  /// **'Transfer amount cannot exceed ¥{amount}'**
  String transferAmountExceeded(Object amount);

  /// No description provided for @transferFailed.
  ///
  /// In en, this message translates to:
  /// **'Transfer failed: {error}'**
  String transferFailed(Object error);

  /// No description provided for @transferNote.
  ///
  /// In en, this message translates to:
  /// **'Transferred balance can be used for in-app purchases'**
  String get transferNote;

  /// No description provided for @transferSuccess.
  ///
  /// In en, this message translates to:
  /// **'Transfer Success!'**
  String get transferSuccess;

  /// No description provided for @transferSuccessMsg.
  ///
  /// In en, this message translates to:
  /// **'Transfer success! Transferred ¥{amount} to wallet'**
  String transferSuccessMsg(Object amount);

  /// No description provided for @transferToWallet.
  ///
  /// In en, this message translates to:
  /// **'Transfer to Wallet'**
  String get transferToWallet;

  /// No description provided for @transferring.
  ///
  /// In en, this message translates to:
  /// **'Transferring...'**
  String get transferring;

  /// No description provided for @userCenter.
  ///
  /// In en, this message translates to:
  /// **'User Center'**
  String get userCenter;

  /// No description provided for @verificationCode.
  ///
  /// In en, this message translates to:
  /// **'Verification Code'**
  String get verificationCode;

  /// No description provided for @verificationCode6Digits.
  ///
  /// In en, this message translates to:
  /// **'Verification code should be 6 digits'**
  String get verificationCode6Digits;

  /// No description provided for @verificationCodeSent.
  ///
  /// In en, this message translates to:
  /// **'Verification code has been sent to your email, please check'**
  String get verificationCodeSent;

  /// No description provided for @verificationCodeSentCheckEmail.
  ///
  /// In en, this message translates to:
  /// **'Verification code sent, please check your email'**
  String get verificationCodeSentCheckEmail;

  /// No description provided for @verificationCodeSentTo.
  ///
  /// In en, this message translates to:
  /// **'Verification code has been sent to {email}, please check and enter the verification code and new password'**
  String verificationCodeSentTo(Object email);

  /// No description provided for @viewHistory.
  ///
  /// In en, this message translates to:
  /// **'View History'**
  String get viewHistory;

  /// No description provided for @walletBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get walletBalance;

  /// No description provided for @walletDetails.
  ///
  /// In en, this message translates to:
  /// **'Wallet Details'**
  String get walletDetails;

  /// No description provided for @withdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdraw;

  /// No description provided for @withdrawCommission.
  ///
  /// In en, this message translates to:
  /// **'Withdraw Commission'**
  String get withdrawCommission;

  /// No description provided for @withdrawalAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available commission can be withdrawn'**
  String get withdrawalAvailable;

  /// No description provided for @xboard.
  ///
  /// In en, this message translates to:
  /// **'My'**
  String get xboard;

  /// No description provided for @xboard24HourCustomerService.
  ///
  /// In en, this message translates to:
  /// **'24-hour customer service support'**
  String get xboard24HourCustomerService;

  /// No description provided for @xboardAfterPurchasingPlan.
  ///
  /// In en, this message translates to:
  /// **'After purchasing a plan, you will enjoy:'**
  String get xboardAfterPurchasingPlan;

  /// No description provided for @xboardBuyMoreTrafficOrUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Please buy more traffic or upgrade plan'**
  String get xboardBuyMoreTrafficOrUpgrade;

  /// No description provided for @xboardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get xboardConfirm;

  /// No description provided for @xboardConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get xboardConfirmAction;

  /// No description provided for @xboardConnectGlobalQualityNodes.
  ///
  /// In en, this message translates to:
  /// **'Connect to global quality nodes'**
  String get xboardConnectGlobalQualityNodes;

  /// No description provided for @xboardDays.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get xboardDays;

  /// No description provided for @xboardEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get xboardEmail;

  /// No description provided for @xboardEnjoyFastNetworkExperience.
  ///
  /// In en, this message translates to:
  /// **'Enjoy fast network experience'**
  String get xboardEnjoyFastNetworkExperience;

  /// No description provided for @xboardExpiryTime.
  ///
  /// In en, this message translates to:
  /// **'Expiry time'**
  String get xboardExpiryTime;

  /// No description provided for @xboardForgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password'**
  String get xboardForgotPassword;

  /// No description provided for @xboardGlobalNodes.
  ///
  /// In en, this message translates to:
  /// **'Global nodes'**
  String get xboardGlobalNodes;

  /// No description provided for @xboardHandleLater.
  ///
  /// In en, this message translates to:
  /// **'Handle later'**
  String get xboardHandleLater;

  /// No description provided for @xboardHighSpeedNetwork.
  ///
  /// In en, this message translates to:
  /// **'High-speed network'**
  String get xboardHighSpeedNetwork;

  /// No description provided for @xboardHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get xboardHome;

  /// No description provided for @xboardInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Invite Code'**
  String get xboardInviteCode;

  /// No description provided for @xboardLogin.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get xboardLogin;

  /// No description provided for @xboardLoginSuccess.
  ///
  /// In en, this message translates to:
  /// **'Login successful'**
  String get xboardLoginSuccess;

  /// No description provided for @xboardLoginToViewSubscription.
  ///
  /// In en, this message translates to:
  /// **'Please login to view subscription usage'**
  String get xboardLoginToViewSubscription;

  /// No description provided for @xboardNoAvailablePlan.
  ///
  /// In en, this message translates to:
  /// **'No available plan'**
  String get xboardNoAvailablePlan;

  /// No description provided for @xboardNoAvailableSubscription.
  ///
  /// In en, this message translates to:
  /// **'No available subscription'**
  String get xboardNoAvailableSubscription;

  /// No description provided for @xboardNoSubscriptionInfo.
  ///
  /// In en, this message translates to:
  /// **'No subscription information'**
  String get xboardNoSubscriptionInfo;

  /// No description provided for @xboardPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get xboardPassword;

  /// No description provided for @xboardProfessionalSupport.
  ///
  /// In en, this message translates to:
  /// **'Professional support'**
  String get xboardProfessionalSupport;

  /// No description provided for @xboardProtectNetworkPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Protect your network privacy'**
  String get xboardProtectNetworkPrivacy;

  /// No description provided for @xboardPurchasePlan.
  ///
  /// In en, this message translates to:
  /// **'Purchase plan'**
  String get xboardPurchasePlan;

  /// No description provided for @xboardPurchaseSubscription.
  ///
  /// In en, this message translates to:
  /// **'Purchase subscription'**
  String get xboardPurchaseSubscription;

  /// No description provided for @xboardPurchaseSubscriptionToUse.
  ///
  /// In en, this message translates to:
  /// **'Please purchase a subscription to use'**
  String get xboardPurchaseSubscriptionToUse;

  /// No description provided for @xboardPurchaseTraffic.
  ///
  /// In en, this message translates to:
  /// **'Purchase traffic'**
  String get xboardPurchaseTraffic;

  /// No description provided for @xboardRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get xboardRefresh;

  /// No description provided for @xboardRefreshStatus.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get xboardRefreshStatus;

  /// No description provided for @xboardRegister.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get xboardRegister;

  /// No description provided for @xboardRegisterSuccess.
  ///
  /// In en, this message translates to:
  /// **'Registration successful! Redirecting to login page...'**
  String get xboardRegisterSuccess;

  /// No description provided for @xboardRememberPassword.
  ///
  /// In en, this message translates to:
  /// **'Remember Password'**
  String get xboardRememberPassword;

  /// No description provided for @xboardRenewPlan.
  ///
  /// In en, this message translates to:
  /// **'Renew plan'**
  String get xboardRenewPlan;

  /// No description provided for @xboardRenewToContinue.
  ///
  /// In en, this message translates to:
  /// **'Please renew to continue using'**
  String get xboardRenewToContinue;

  /// No description provided for @xboardRunningTime.
  ///
  /// In en, this message translates to:
  /// **'Running time: {time}'**
  String xboardRunningTime(Object time);

  /// No description provided for @xboardSecureEncryption.
  ///
  /// In en, this message translates to:
  /// **'Secure encryption'**
  String get xboardSecureEncryption;

  /// No description provided for @xboardStartProxy.
  ///
  /// In en, this message translates to:
  /// **'Start Proxy'**
  String get xboardStartProxy;

  /// No description provided for @xboardStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get xboardStop;

  /// No description provided for @xboardStopProxy.
  ///
  /// In en, this message translates to:
  /// **'Stop Proxy'**
  String get xboardStopProxy;

  /// No description provided for @xboardSubscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get xboardSubscription;

  /// No description provided for @xboardSubscriptionExpired.
  ///
  /// In en, this message translates to:
  /// **'Subscription expired'**
  String get xboardSubscriptionExpired;

  /// No description provided for @xboardSubscriptionHasExpired.
  ///
  /// In en, this message translates to:
  /// **'Subscription has expired'**
  String get xboardSubscriptionHasExpired;

  /// No description provided for @xboardSubscriptionStatus.
  ///
  /// In en, this message translates to:
  /// **'Subscription status'**
  String get xboardSubscriptionStatus;

  /// No description provided for @xboardSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get xboardSwitch;

  /// No description provided for @xboardTokenExpiredContent.
  ///
  /// In en, this message translates to:
  /// **'Your login session has expired. Please login again to continue.'**
  String get xboardTokenExpiredContent;

  /// No description provided for @xboardTraffic.
  ///
  /// In en, this message translates to:
  /// **'Traffic'**
  String get xboardTraffic;

  /// No description provided for @xboardTrafficExhausted.
  ///
  /// In en, this message translates to:
  /// **'Traffic exhausted'**
  String get xboardTrafficExhausted;

  /// No description provided for @xboardTrafficUsedUp.
  ///
  /// In en, this message translates to:
  /// **'Traffic used up'**
  String get xboardTrafficUsedUp;

  /// No description provided for @xboardUpdateSubscription.
  ///
  /// In en, this message translates to:
  /// **'Update subscription'**
  String get xboardUpdateSubscription;

  /// No description provided for @xboardUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get xboardUsed;

  /// No description provided for @xboardUsedTraffic.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get xboardUsedTraffic;

  /// No description provided for @xboardValidityPeriod.
  ///
  /// In en, this message translates to:
  /// **'Expires'**
  String get xboardValidityPeriod;

  /// No description provided for @years.
  ///
  /// In en, this message translates to:
  /// **'Years'**
  String get years;
}

class _XBoardLocalizationsDelegate
    extends LocalizationsDelegate<XBoardLocalizations> {
  const _XBoardLocalizationsDelegate();

  @override
  Future<XBoardLocalizations> load(Locale locale) {
    return SynchronousFuture<XBoardLocalizations>(
      lookupXBoardLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'en',
    'es',
    'fr',
    'ja',
    'ko',
    'ru',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_XBoardLocalizationsDelegate old) => false;
}

XBoardLocalizations lookupXBoardLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return XBoardLocalizationsEn();
    case 'es':
      return XBoardLocalizationsEs();
    case 'fr':
      return XBoardLocalizationsFr();
    case 'ja':
      return XBoardLocalizationsJa();
    case 'ko':
      return XBoardLocalizationsKo();
    case 'ru':
      return XBoardLocalizationsRu();
    case 'zh':
      return XBoardLocalizationsZh();
  }

  throw FlutterError(
    'XBoardLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
