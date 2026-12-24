// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'xboard_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class XBoardLocalizationsJa extends XBoardLocalizations {
  XBoardLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get routeMode => 'ルーティングモード';

  @override
  String get ruleMode => 'ルールモード';

  @override
  String get globalMode => 'グローバルモード';

  @override
  String get directMode => 'ダイレクトモード';

  @override
  String get excludedDomains => '除外ドメイン';

  @override
  String get excludedDomainsDesc =>
      '除外ドメインはシステム HTTP プロキシを迂回します。TUN の通信には引き続きルールが適用されます。';

  @override
  String get adblockRules => 'Home DNS 広告ブロック';

  @override
  String get profileResources => 'プロファイルリソース';

  @override
  String get resourcesBasic => '基本';

  @override
  String get resourcesAdvanced => '詳細';

  @override
  String get certificate => '証明書';

  @override
  String get mitmTrustNotGenerated => '未生成';

  @override
  String get mitmNoCertificateTip =>
      'HTTPS の復号には、ToWorld がこの端末で生成するルート証明書が必要です。';

  @override
  String get generate => '生成';

  @override
  String vpnAddress(Object family) {
    return '$family アドレス（CIDR）';
  }

  @override
  String get tailnetInboundPorts => '着信ポート';

  @override
  String get unsupportedVersion => 'このバージョンでは利用できません';

  @override
  String get ruleManager => 'ルール管理';

  @override
  String get manualRules => '手動ルール';

  @override
  String get remoteRuleSources => 'リモートルールソース';

  @override
  String get importRuleSource => 'URL からインポート';

  @override
  String get moveRuleUp => '上へ移動';

  @override
  String get moveRuleDown => '下へ移動';

  @override
  String get deleteRuleConfirm => 'このルールまたはソースを削除しますか？';

  @override
  String get ruleActionFailed => 'ルール操作に失敗しました';

  @override
  String get ruleManagerDesc =>
      'ルールは上から順に照合され、標準拡張のプロファイルに適用されます。プロキシには現在のプロファイルに存在するグループを選択してください。PROXY は同名のグループがある場合のみ有効です。';

  @override
  String get ruleSourceName => '名前（任意）';

  @override
  String get ruleSourceUrl => 'HTTPS URL';

  @override
  String get ruleSourceHttpsOnly => '有効な HTTPS URL を入力してください';

  @override
  String get remoteRuleFormat =>
      'DOMAIN-SUFFIX,example.com,REJECT などの Clash ルールに対応します。更新は手動です。';

  @override
  String get ruleMatchType => '照合タイプ';

  @override
  String get ruleMatchValue => 'ドメインまたは IP';

  @override
  String get rulePolicy => '処理またはプロキシグループ';

  @override
  String get invalidMemberRule => '照合値と処理方法を確認してください';

  @override
  String get proxyGroupTip =>
      'DIRECT、REJECT、GLOBAL、または現在のプロファイルのグループを選択してください。';

  @override
  String get adblockRulesDesc =>
      '中国のアプリの広告・追跡ドメインを遮断します。Douyin のライブ配信や暗号化 DNS に影響する場合があります。標準拡張のプロファイルに適用されます。';

  @override
  String get adblockRuleSource => 'ルールの提供元';

  @override
  String get adblockRuleFailed => '広告ブロックルールを更新できませんでした';

  @override
  String get updateAdblockRules => 'ルールを更新';

  @override
  String get activeTunStack => '稼働中の TUN スタック';

  @override
  String get followProfile => 'プロファイルに従う';

  @override
  String get directUseSystemDns => '直接接続にシステム DNS を使用';

  @override
  String get proxyMatchDomains => 'システムプロキシの対象ドメイン';

  @override
  String get proxyMatchDomainsDesc =>
      'システムプロキシを使用するドメインです。空欄の場合はすべてのドメインが対象になります。';

  @override
  String get alreadyHaveAccount => 'アカウントをお持ちですか？';

  @override
  String get appDesc => 'アプリ関連設定の処理';

  @override
  String get application => 'アプリケーション';

  @override
  String get availableCommission => '利用可能';

  @override
  String get backToLogin => 'ログインに戻る';

  @override
  String get checkNetwork => 'ネットワークを確認して再試行してください';

  @override
  String get checking => '確認中...';

  @override
  String get commissionHistory => '報酬履歴';

  @override
  String get commissionRate => '手数料率';

  @override
  String get commissionSettled => '友人の購読後に報酬が確定します';

  @override
  String get complete => '完了';

  @override
  String get confirmLogout => 'ログアウトを確認';

  @override
  String get confirmNewPassword => '新しいパスワードを確認';

  @override
  String get confirmTransfer => '送金を確認';

  @override
  String get copiedToClipboard => 'クリップボードにコピーしました';

  @override
  String get copyInviteLink => 'リンクをコピー';

  @override
  String get createAccount => 'アカウント作成';

  @override
  String get createProfile => 'Create Profile';

  @override
  String currentCommissionRate(Object rate) {
    return '現在の報酬率: $rate%';
  }

  @override
  String get days => '日';

  @override
  String get defaultNameserver => 'デフォルトネームサーバー';

  @override
  String get emailAddress => 'メールアドレス';

  @override
  String get emailVerificationCode => 'メール認証コード';

  @override
  String get enterEmailForReset => 'メールアドレスを入力してください。認証コードをメールに送信します';

  @override
  String get enterTransferAmount => '送金額を入力してください';

  @override
  String get enterTransferAmountError => '送金額を入力してください';

  @override
  String get fallback => 'フォールバック';

  @override
  String get fillInfoToRegister => '登録を完了するには以下の情報を入力してください';

  @override
  String get filterSystemApp => 'システムアプリを除外';

  @override
  String get forgotPassword => 'パスワードを忘れた場合';

  @override
  String get friendInviteReward => '招待した友人の利用に応じて報酬が得られます';

  @override
  String get generatingInviteCode => '招待コードを生成中...';

  @override
  String get geoipCode => 'GeoIPコード';

  @override
  String get hotkeyConflict => 'ホットキー競合';

  @override
  String get iUnderstand => '理解しました';

  @override
  String get invalidTransferAmount => '有効な送金額を入力してください';

  @override
  String get invite => '招待';

  @override
  String get inviteCode => '招待コード';

  @override
  String get inviteCodeGenFailed => '招待コードの生成に失敗しました';

  @override
  String get inviteCodeIncorrect => '招待コードが正しくない可能性があります。確認して再入力してください';

  @override
  String get inviteCodeOptional => '招待コード（任意）';

  @override
  String get inviteCodeRequired => '招待コードが必要です';

  @override
  String get inviteCodeRequiredMessage =>
      '登録には招待コードが必要です。登録前に登録済みユーザーに連絡して招待コードを入手してください。';

  @override
  String get inviteRegisterReward => '友達を招待して登録・購読してもらうと報酬が得られます';

  @override
  String get inviteRules => '招待ルール';

  @override
  String get inviteStats => '招待統計';

  @override
  String get ipcidr => 'IPCIDR';

  @override
  String get iosChannel => '接続';

  @override
  String get iosCore => 'コア';

  @override
  String get iosTunnel => 'トンネル';

  @override
  String get notReady => '未準備';

  @override
  String get ready => '準備完了';

  @override
  String get just => 'たった今';

  @override
  String get loadMore => 'もっと読み込む';

  @override
  String get loggedOutSuccess => 'ログアウトしました';

  @override
  String get loginNow => '今すぐログイン';

  @override
  String get logout => 'ログアウト';

  @override
  String get logoutConfirmMsg => 'ログアウトしますか？再度ログインが必要です。';

  @override
  String logoutFailed(Object error) {
    return 'ログアウトに失敗しました: $error';
  }

  @override
  String maxTransferable(Object amount) {
    return '最大送金額: ¥$amount';
  }

  @override
  String get minutes => '分';

  @override
  String get months => '月';

  @override
  String get myInviteQr => 'マイ招待QR';

  @override
  String get nameserver => 'ネームサーバー';

  @override
  String get nameserverPolicy => 'ネームサーバーポリシー';

  @override
  String get networkDetection => 'ネットワーク検出';

  @override
  String get newPassword => '新しいパスワード';

  @override
  String get noCommissionRecord => '報酬記録がありません';

  @override
  String get noInvitationData => '招待データがありません';

  @override
  String get noProxy => 'プロキシなし';

  @override
  String orderAmount(Object amount) {
    return '注文金額: $amount';
  }

  @override
  String orderNumber(Object orderNo) {
    return '注文番号: $orderNo';
  }

  @override
  String pageNumber(Object page) {
    return 'ページ $page';
  }

  @override
  String get passwordMin8Chars => 'パスワードは8文字以上である必要があります';

  @override
  String get passwordMax64Chars => 'パスワードは64文字以内で入力してください';

  @override
  String get passwordMinLength => 'パスワードは6文字以上である必要があります';

  @override
  String get passwordMismatch => 'パスワードが一致しません';

  @override
  String get passwordResetFailed => 'パスワードのリセットに失敗しました';

  @override
  String get passwordResetSuccessful => 'パスワードのリセットが完了しました。新しいパスワードでログインしてください';

  @override
  String get passwordsDoNotMatch => 'パスワードが一致しません';

  @override
  String get pendingCommission => '保留中';

  @override
  String get pleaseConfirmNewPassword => '新しいパスワードをもう一度入力してください';

  @override
  String get pleaseConfirmPassword => 'パスワードを確認してください';

  @override
  String get pleaseEnterAtLeast8CharsPassword => '8文字以上のパスワードを入力してください';

  @override
  String get pleaseEnterEmail => 'メールアドレスを入力してください';

  @override
  String get pleaseEnterEmailAddress => 'メールアドレスを入力してください';

  @override
  String get pleaseEnterEmailVerificationCode => 'メール認証コードを入力してください';

  @override
  String get pleaseEnterInviteCode => '招待コードを入力してください';

  @override
  String get pleaseEnterNewPassword => '新しいパスワードを入力してください';

  @override
  String get pleaseEnterPassword => 'パスワードを入力してください';

  @override
  String get pleaseEnterValidEmail => '有効なメールアドレスを入力してください';

  @override
  String get pleaseEnterValidEmailAddress => '有効なメールアドレスを入力してください';

  @override
  String get pleaseEnterValidVerificationCode => '有効な認証コードを入力してください';

  @override
  String get pleaseEnterVerificationCode => 'メール認証コードを入力してください';

  @override
  String get pleaseEnterYourEmailAddress => 'メールアドレスを入力してください';

  @override
  String get pleaseReEnterPassword => 'パスワードをもう一度入力してください';

  @override
  String get recovery => '復元';

  @override
  String get refresh => '更新';

  @override
  String get registerAccount => 'アカウント登録';

  @override
  String get rememberPassword => 'パスワードを記憶しますか？';

  @override
  String get rename => 'リネーム';

  @override
  String get resendVerificationCode => '認証コードを再送信';

  @override
  String get resetPassword => 'パスワードをリセット';

  @override
  String get saveQr => 'QRを保存';

  @override
  String get saveQrCodeFeature => 'QR保存機能は近日公開予定です';

  @override
  String get selectTheme => 'テーマを選択';

  @override
  String get sendCodeFailed => '認証コードの送信に失敗しました';

  @override
  String get sendVerificationCode => '認証コードを送信';

  @override
  String sendVerificationCodeFailed(Object e) {
    return '認証コードの送信に失敗しました: $e';
  }

  @override
  String get setNewPassword => '新しいパスワードを設定';

  @override
  String get subscriptionExpired => 'サブスクリプションが期限切れです';

  @override
  String subscriptionExpiredDetail(Object date) {
    return 'プランは$dateに期限切れになりました。継続利用には更新してください';
  }

  @override
  String get subscriptionExpiresToday => 'サブスクリプションが本日期限切れ';

  @override
  String get subscriptionExpiresTodayDetail =>
      'プランが本日期限切れになります。サービス中断を避けるため即座に更新してください';

  @override
  String get subscriptionExpiringInDays => 'サブスクリプションがまもなく期限切れ';

  @override
  String subscriptionExpiringInDaysDetail(Object days) {
    return 'プランは$days日後に期限切れになります。タイムリーに更新してください';
  }

  @override
  String get subscriptionNoSubscription => 'サブスクリプションがありません';

  @override
  String get subscriptionNoSubscriptionDetail =>
      '利用可能なサブスクリプションプランが見つかりません。ご利用にはプランをご購入ください';

  @override
  String get subscriptionNotLoggedIn => '未ログイン';

  @override
  String get subscriptionNotLoggedInDetail => 'まずログインしてください';

  @override
  String get subscriptionTrafficExhausted => 'トラフィックを使い切りました';

  @override
  String get subscriptionTrafficExhaustedDetail =>
      'プランのトラフィックを使い切りました。より多くのトラフィックを購入するかプランをアップグレードしてください';

  @override
  String get subscriptionValid => 'サブスクリプション有効';

  @override
  String subscriptionValidDetail(Object days) {
    return 'サブスクリプションは$days日後に期限切れになります';
  }

  @override
  String get switchTheme => 'テーマを切り替え';

  @override
  String get totalCommission => '収益';

  @override
  String get totalInvites => '招待数';

  @override
  String totalRecords(Object count) {
    return '合計 $count 件';
  }

  @override
  String get transfer => '送金';

  @override
  String get transferAmount => '送金額';

  @override
  String transferAmountExceeded(Object amount) {
    return '送金額は ¥$amount を超えることはできません';
  }

  @override
  String transferFailed(Object error) {
    return '送金に失敗しました: $error';
  }

  @override
  String get transferNote => '送金した残高はアプリ内購入に利用できます';

  @override
  String get transferSuccess => '送金が完了しました！';

  @override
  String transferSuccessMsg(Object amount) {
    return '送金が完了しました！ウォレットに ¥$amount 送金しました';
  }

  @override
  String get transferToWallet => 'ウォレットへ送金';

  @override
  String get transferring => '送金中...';

  @override
  String get userCenter => 'ユーザーセンター';

  @override
  String get verificationCode => '認証コード';

  @override
  String get verificationCode6Digits => '認証コードは6桁である必要があります';

  @override
  String get verificationCodeSent => '認証コードをメールに送信しました。ご確認ください';

  @override
  String get verificationCodeSentCheckEmail => '認証コードを送信しました。メールをご確認ください';

  @override
  String verificationCodeSentTo(Object email) {
    return '認証コードを $email に送信しました。認証コードと新しいパスワードを入力してください';
  }

  @override
  String get viewHistory => '履歴を見る';

  @override
  String get walletBalance => '残高';

  @override
  String get walletDetails => 'ウォレット詳細';

  @override
  String get withdraw => '出金';

  @override
  String get withdrawCommission => '報酬を出金';

  @override
  String get withdrawalAvailable => '利用可能な報酬は出金できます';

  @override
  String get xboard => 'マイ';

  @override
  String get xboard24HourCustomerService => '24時間カスタマーサービスサポート';

  @override
  String get xboardAfterPurchasingPlan => 'プラン購入後、あなたは以下を享受できます：';

  @override
  String get xboardBuyMoreTrafficOrUpgrade =>
      'より多くのトラフィックを購入するかプランをアップグレードしてください';

  @override
  String get xboardConfirm => '確認';

  @override
  String get xboardConfirmAction => '確認';

  @override
  String get xboardConnectGlobalQualityNodes => 'グローバル品質ノードに接続';

  @override
  String get xboardDays => '日';

  @override
  String get xboardEmail => 'メール';

  @override
  String get xboardEnjoyFastNetworkExperience => '高速ネットワーク体験をお楽しみください';

  @override
  String get xboardExpiryTime => '有効期限';

  @override
  String get xboardForgotPassword => 'パスワードを忘れた';

  @override
  String get xboardGlobalNodes => 'グローバルノード';

  @override
  String get xboardHandleLater => '後で処理';

  @override
  String get xboardHighSpeedNetwork => '高速ネットワーク';

  @override
  String get xboardHome => 'ホーム';

  @override
  String get xboardInviteCode => '招待コード';

  @override
  String get xboardLogin => 'ログイン';

  @override
  String get xboardLoginSuccess => 'ログイン成功';

  @override
  String get xboardLoginToViewSubscription => 'サブスクリプション使用状況を確認するにはログインしてください';

  @override
  String get xboardNoAvailablePlan => '利用可能なプランがありません';

  @override
  String get xboardNoAvailableSubscription => '利用可能なサブスクリプションがありません';

  @override
  String get xboardNoSubscriptionInfo => 'サブスクリプション情報がありません';

  @override
  String get xboardPassword => 'パスワード';

  @override
  String get xboardProfessionalSupport => 'プロフェッショナルサポート';

  @override
  String get xboardProtectNetworkPrivacy => 'ネットワークプライバシーを保護';

  @override
  String get xboardPurchasePlan => 'プランを購入';

  @override
  String get xboardPurchaseSubscription => 'サブスクリプション購入';

  @override
  String get xboardPurchaseSubscriptionToUse => '使用するにはサブスクリプションを購入してください';

  @override
  String get xboardPurchaseTraffic => 'トラフィックを購入';

  @override
  String get xboardRefresh => '更新';

  @override
  String get xboardRefreshStatus => 'ステータスを更新';

  @override
  String get xboardRegister => '登録';

  @override
  String get xboardRegisterSuccess => '登録成功！ログインページにリダイレクトしています...';

  @override
  String get xboardRememberPassword => 'パスワードを記憶';

  @override
  String get xboardRenewPlan => 'プランを更新';

  @override
  String get xboardRenewToContinue => '引き続き使用するには更新してください';

  @override
  String xboardRunningTime(Object time) {
    return '実行時間: $time';
  }

  @override
  String get xboardSecureEncryption => 'セキュア暗号化';

  @override
  String get xboardStartProxy => 'プロキシ開始';

  @override
  String get xboardStop => '停止';

  @override
  String get xboardStopProxy => 'プロキシ停止';

  @override
  String get xboardSubscription => 'サブスクリプション';

  @override
  String get xboardSubscriptionExpired => 'サブスクリプションが期限切れです';

  @override
  String get xboardSubscriptionHasExpired => 'サブスクリプションが期限切れです';

  @override
  String get xboardSubscriptionStatus => 'サブスクリプションステータス';

  @override
  String get xboardSwitch => '切り替え';

  @override
  String get xboardTokenExpiredContent =>
      'ログインセッションが期限切れです。続行するには再度ログインしてください。';

  @override
  String get xboardTraffic => 'トラフィック';

  @override
  String get xboardTrafficExhausted => 'トラフィックを使い切りました';

  @override
  String get xboardTrafficUsedUp => 'トラフィックを使い切りました';

  @override
  String get xboardUpdateSubscription => 'サブスク更新';

  @override
  String get xboardUsed => '使用済み';

  @override
  String get xboardUsedTraffic => '使用済み';

  @override
  String get xboardValidityPeriod => '有効期間';

  @override
  String get years => '年';
}
