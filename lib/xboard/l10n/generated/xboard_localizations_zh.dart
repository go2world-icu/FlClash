// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'xboard_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class XBoardLocalizationsZh extends XBoardLocalizations {
  XBoardLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get routeMode => '路由模式';

  @override
  String get ruleMode => '规则模式';

  @override
  String get globalMode => '全局模式';

  @override
  String get directMode => '直连模式';

  @override
  String get excludedDomains => '排除域名';

  @override
  String get excludedDomainsDesc => '排除域名仅绕过系统 HTTP 代理；虚拟网卡流量仍按规则分流。';

  @override
  String get adblockRules => '国内应用广告拦截';

  @override
  String get profileResources => '配置资源';

  @override
  String get resourcesBasic => '基础';

  @override
  String get resourcesAdvanced => '进阶';

  @override
  String get certificate => '证书';

  @override
  String get mitmTrustNotGenerated => '未生成';

  @override
  String get mitmNoCertificateTip => '解密 HTTPS 需要 ToWorld 在本机生成的根证书。';

  @override
  String get generate => '生成';

  @override
  String vpnAddress(Object family) {
    return '$family 地址（CIDR）';
  }

  @override
  String get tailnetInboundPorts => '入站端口';

  @override
  String get unsupportedVersion => '当前版本暂不支持';

  @override
  String get ruleManager => '规则管理';

  @override
  String get manualRules => '手动规则';

  @override
  String get remoteRuleSources => '远程规则源';

  @override
  String get importRuleSource => '从 URL 导入';

  @override
  String get moveRuleUp => '上移';

  @override
  String get moveRuleDown => '下移';

  @override
  String get deleteRuleConfirm => '确定删除这条规则或规则源吗？';

  @override
  String get ruleActionFailed => '规则操作失败';

  @override
  String get ruleManagerDesc =>
      '规则从上到下匹配，仅对使用标准扩展的配置生效。走代理请选择当前配置中实际存在的代理组；只有存在名为 PROXY 的组时，PROXY 才可用。';

  @override
  String get ruleSourceName => '名称（可选）';

  @override
  String get ruleSourceUrl => 'HTTPS 地址';

  @override
  String get ruleSourceHttpsOnly => '请输入有效的 HTTPS 地址';

  @override
  String get remoteRuleFormat =>
      '支持 DOMAIN-SUFFIX,example.com,REJECT 等 Clash 规则。仅在点击更新时重新下载。';

  @override
  String get ruleMatchType => '匹配类型';

  @override
  String get ruleMatchValue => '域名或 IP';

  @override
  String get rulePolicy => '处理方式或代理组';

  @override
  String get invalidMemberRule => '请检查匹配内容和处理方式';

  @override
  String get proxyGroupTip => '可选 DIRECT、REJECT、GLOBAL 或当前配置中的代理组。';

  @override
  String get adblockRulesDesc =>
      '拦截国内应用的广告与统计域名，可能影响抖音直播和加密 DNS。仅对使用标准扩展的配置生效。';

  @override
  String get adblockRuleSource => '规则来源';

  @override
  String get adblockRuleFailed => '广告拦截规则更新失败';

  @override
  String get updateAdblockRules => '更新规则';

  @override
  String get activeTunStack => '当前运行栈';

  @override
  String get followProfile => '跟随配置';

  @override
  String get directUseSystemDns => '直连使用系统 DNS';

  @override
  String get proxyMatchDomains => '系统代理匹配域名';

  @override
  String get proxyMatchDomainsDesc => '系统代理仅用于匹配的域名。留空时匹配所有域名。';

  @override
  String get alreadyHaveAccount => '已有账号？';

  @override
  String get appDesc => '处理应用相关设置';

  @override
  String get application => '应用程序';

  @override
  String get availableCommission => '可用佣金';

  @override
  String get backToLogin => '返回登录';

  @override
  String get checkNetwork => '请检查网络连接后重试';

  @override
  String get checking => '检测中...';

  @override
  String get commissionHistory => '佣金历史';

  @override
  String get commissionRate => '佣金比例';

  @override
  String get commissionSettled => '佣金将在好友订阅成功后结算到账户';

  @override
  String get complete => '完成';

  @override
  String get confirmLogout => '确认登出';

  @override
  String get confirmNewPassword => '确认新密码';

  @override
  String get confirmTransfer => '确认划转';

  @override
  String get copiedToClipboard => '已复制到剪贴板';

  @override
  String get copyInviteLink => '复制邀请链接';

  @override
  String get createAccount => '创建账号';

  @override
  String get createProfile => '创建配置';

  @override
  String currentCommissionRate(Object rate) {
    return '当前综合佣金返利比例：$rate%';
  }

  @override
  String get days => '天';

  @override
  String get defaultNameserver => '默认域名服务器';

  @override
  String get emailAddress => '邮箱地址';

  @override
  String get emailVerificationCode => '邮箱验证码';

  @override
  String get enterEmailForReset => '请输入您的邮箱地址，我们会发送验证码到您的邮箱';

  @override
  String get enterTransferAmount => '请输入划转金额';

  @override
  String get enterTransferAmountError => '请输入划转金额';

  @override
  String get fallback => 'Fallback';

  @override
  String get fillInfoToRegister => '请填写以下信息完成注册';

  @override
  String get filterSystemApp => '过滤系统应用';

  @override
  String get forgotPassword => '忘记密码';

  @override
  String get friendInviteReward => '好友邀请的人成功消费，您也能赚取佣金';

  @override
  String get generatingInviteCode => '正在生成邀请码...';

  @override
  String get geoipCode => 'Geoip代码';

  @override
  String get hotkeyConflict => '快捷键冲突';

  @override
  String get iUnderstand => '我知道了';

  @override
  String get invalidTransferAmount => '请输入有效的划转金额';

  @override
  String get invite => '邀请';

  @override
  String get inviteCode => '邀请码';

  @override
  String get inviteCodeGenFailed => '邀请码生成失败';

  @override
  String get inviteCodeIncorrect => '邀请码可能不正确，请检查后重新输入';

  @override
  String get inviteCodeOptional => '邀请码（可选）';

  @override
  String get inviteCodeRequired => '需要邀请码';

  @override
  String get inviteCodeRequiredMessage => '注册需要邀请码，请联系已注册用户获取邀请码后再进行注册。';

  @override
  String get inviteRegisterReward => '邀请好友注册并成功订阅，即可获得佣金奖励';

  @override
  String get inviteRules => '邀请规则';

  @override
  String get inviteStats => '邀请统计';

  @override
  String get ipcidr => 'IP/掩码';

  @override
  String get iosChannel => '通道';

  @override
  String get iosCore => '核心';

  @override
  String get iosTunnel => '隧道';

  @override
  String get notReady => '未就绪';

  @override
  String get ready => '就绪';

  @override
  String get just => '刚刚';

  @override
  String get loadMore => '加载更多';

  @override
  String get loggedOutSuccess => '已成功登出';

  @override
  String get loginNow => '立即登录';

  @override
  String get logout => '登出';

  @override
  String get logoutConfirmMsg => '确定要登出当前账户吗？登出后需要重新登录。';

  @override
  String logoutFailed(Object error) {
    return '登出失败：$error';
  }

  @override
  String maxTransferable(Object amount) {
    return '最大可划转: ¥$amount';
  }

  @override
  String get minutes => '分钟';

  @override
  String get months => '月';

  @override
  String get myInviteQr => '我的邀请二维码';

  @override
  String get nameserver => '域名服务器';

  @override
  String get nameserverPolicy => '域名服务器策略';

  @override
  String get networkDetection => '网络检测';

  @override
  String get newPassword => '新密码';

  @override
  String get noCommissionRecord => '暂无佣金记录';

  @override
  String get noInvitationData => '暂无邀请数据';

  @override
  String get noProxy => '暂无代理';

  @override
  String orderAmount(Object amount) {
    return '订单金额: $amount';
  }

  @override
  String orderNumber(Object orderNo) {
    return '订单: $orderNo';
  }

  @override
  String pageNumber(Object page) {
    return '第 $page 页';
  }

  @override
  String get passwordMin8Chars => '密码至少需要8位字符';

  @override
  String get passwordMax64Chars => '密码最多 64 个字符';

  @override
  String get passwordMinLength => '密码长度至少6位';

  @override
  String get passwordMismatch => '两次输入的密码不一致';

  @override
  String get passwordResetFailed => '密码重置失败';

  @override
  String get passwordResetSuccessful => '密码重置成功！请使用新密码登录';

  @override
  String get passwordsDoNotMatch => '两次输入的密码不一致';

  @override
  String get pendingCommission => '待确认佣金';

  @override
  String get pleaseConfirmNewPassword => '请再次输入新密码';

  @override
  String get pleaseConfirmPassword => '请确认密码';

  @override
  String get pleaseEnterAtLeast8CharsPassword => '请输入至少8位密码';

  @override
  String get pleaseEnterEmail => '请输入邮箱地址';

  @override
  String get pleaseEnterEmailAddress => '请先输入邮箱地址';

  @override
  String get pleaseEnterEmailVerificationCode => '请输入邮箱验证码';

  @override
  String get pleaseEnterInviteCode => '请输入邀请码';

  @override
  String get pleaseEnterNewPassword => '请输入新密码';

  @override
  String get pleaseEnterPassword => '请输入密码';

  @override
  String get pleaseEnterValidEmail => '请输入有效的邮箱地址';

  @override
  String get pleaseEnterValidEmailAddress => '请输入有效的邮箱地址';

  @override
  String get pleaseEnterValidVerificationCode => '请输入有效的验证码';

  @override
  String get pleaseEnterVerificationCode => '请输入邮箱验证码';

  @override
  String get pleaseEnterYourEmailAddress => '请输入您的邮箱地址';

  @override
  String get pleaseReEnterPassword => '请再次输入密码';

  @override
  String get recovery => '恢复';

  @override
  String get refresh => '刷新';

  @override
  String get registerAccount => '注册账号';

  @override
  String get rememberPassword => '记起密码了？';

  @override
  String get rename => '重命名';

  @override
  String get resendVerificationCode => '重新发送验证码';

  @override
  String get resetPassword => '重置密码';

  @override
  String get saveQr => '保存二维码';

  @override
  String get saveQrCodeFeature => '保存二维码功能开发中，敬请期待';

  @override
  String get selectTheme => '选择主题';

  @override
  String get sendCodeFailed => '发送验证码失败';

  @override
  String get sendVerificationCode => '发送验证码';

  @override
  String sendVerificationCodeFailed(Object e) {
    return '发送验证码失败: $e';
  }

  @override
  String get setNewPassword => '设置新密码';

  @override
  String get subscriptionExpired => '订阅已过期';

  @override
  String subscriptionExpiredDetail(Object date) {
    return '套餐已于 $date 过期，请续费后继续使用';
  }

  @override
  String get subscriptionExpiresToday => '订阅今日过期';

  @override
  String get subscriptionExpiresTodayDetail => '套餐将在今日过期，请立即续费以免影响使用';

  @override
  String get subscriptionExpiringInDays => '订阅即将过期';

  @override
  String subscriptionExpiringInDaysDetail(Object days) {
    return '套餐将在 $days 天后过期，建议及时续费';
  }

  @override
  String get subscriptionNoSubscription => '无订阅套餐';

  @override
  String get subscriptionNoSubscriptionDetail => '当前账户暂无可用的订阅套餐，请购买套餐后使用';

  @override
  String get subscriptionNotLoggedIn => '未登录';

  @override
  String get subscriptionNotLoggedInDetail => '请先登录账户';

  @override
  String get subscriptionTrafficExhausted => '流量已用完';

  @override
  String get subscriptionTrafficExhaustedDetail => '套餐流量已用完，请购买更多流量或升级套餐';

  @override
  String get subscriptionValid => '订阅有效';

  @override
  String subscriptionValidDetail(Object days) {
    return '订阅将在 $days 天后过期';
  }

  @override
  String get switchTheme => '切换主题';

  @override
  String get totalCommission => '累计佣金';

  @override
  String get totalInvites => '总邀请数';

  @override
  String totalRecords(Object count) {
    return '共 $count 条记录';
  }

  @override
  String get transfer => '划转';

  @override
  String get transferAmount => '划转金额';

  @override
  String transferAmountExceeded(Object amount) {
    return '划转金额不能超过 ¥$amount';
  }

  @override
  String transferFailed(Object error) {
    return '划转失败：$error';
  }

  @override
  String get transferNote => '划转到钱包的余额可以抵扣app内消费';

  @override
  String get transferSuccess => '划转成功！';

  @override
  String transferSuccessMsg(Object amount) {
    return '划转成功！已划转 ¥$amount 到钱包';
  }

  @override
  String get transferToWallet => '划转到钱包';

  @override
  String get transferring => '正在划转...';

  @override
  String get userCenter => '个人中心';

  @override
  String get verificationCode => '验证码';

  @override
  String get verificationCode6Digits => '验证码应为6位数字';

  @override
  String get verificationCodeSent => '验证码已发送到您的邮箱，请查收';

  @override
  String get verificationCodeSentCheckEmail => '验证码已发送，请查收邮箱';

  @override
  String verificationCodeSentTo(Object email) {
    return '验证码已发送到 $email，请查收并输入验证码和新密码';
  }

  @override
  String get viewHistory => '查看历史记录';

  @override
  String get walletBalance => '钱包余额';

  @override
  String get walletDetails => '钱包详情';

  @override
  String get withdraw => '提现';

  @override
  String get withdrawCommission => '提现佣金';

  @override
  String get withdrawalAvailable => '可用佣金可申请提现';

  @override
  String get xboard => '我的';

  @override
  String get xboard24HourCustomerService => '24小时客服支持';

  @override
  String get xboardAfterPurchasingPlan => '购买套餐后您将享受：';

  @override
  String get xboardBuyMoreTrafficOrUpgrade => '请购买更多流量或升级套餐';

  @override
  String get xboardConfirm => '确定';

  @override
  String get xboardConfirmAction => '确定';

  @override
  String get xboardConnectGlobalQualityNodes => '连接全球优质节点';

  @override
  String get xboardDays => '天';

  @override
  String get xboardEmail => '邮箱';

  @override
  String get xboardEnjoyFastNetworkExperience => '享受极速网络体验';

  @override
  String get xboardExpiryTime => '过期时间';

  @override
  String get xboardForgotPassword => '忘记密码';

  @override
  String get xboardGlobalNodes => '全球节点';

  @override
  String get xboardHandleLater => '稍后再说';

  @override
  String get xboardHighSpeedNetwork => '高速网络';

  @override
  String get xboardHome => '首页';

  @override
  String get xboardInviteCode => '邀请码';

  @override
  String get xboardLogin => '登录';

  @override
  String get xboardLoginSuccess => '登录成功';

  @override
  String get xboardLoginToViewSubscription => '请登录后查看套餐使用情况';

  @override
  String get xboardNoAvailablePlan => '无可用套餐';

  @override
  String get xboardNoAvailableSubscription => '无可用套餐';

  @override
  String get xboardNoSubscriptionInfo => '暂无套餐信息';

  @override
  String get xboardPassword => '密码';

  @override
  String get xboardProfessionalSupport => '专业客服';

  @override
  String get xboardProtectNetworkPrivacy => '保护您的网络隐私';

  @override
  String get xboardPurchasePlan => '购买套餐';

  @override
  String get xboardPurchaseSubscription => '购买套餐';

  @override
  String get xboardPurchaseSubscriptionToUse => '请购买套餐后使用';

  @override
  String get xboardPurchaseTraffic => '购买流量';

  @override
  String get xboardRefresh => '刷新';

  @override
  String get xboardRefreshStatus => '刷新状态';

  @override
  String get xboardRegister => '注册';

  @override
  String get xboardRegisterSuccess => '注册成功！正在跳转到登录页面...';

  @override
  String get xboardRememberPassword => '记住密码';

  @override
  String get xboardRenewPlan => '续费套餐';

  @override
  String get xboardRenewToContinue => '请续费后继续使用';

  @override
  String xboardRunningTime(Object time) {
    return '运行时间: $time';
  }

  @override
  String get xboardSecureEncryption => '安全加密';

  @override
  String get xboardStartProxy => '启动代理';

  @override
  String get xboardStop => '停止';

  @override
  String get xboardStopProxy => '停止代理';

  @override
  String get xboardSubscription => '订阅';

  @override
  String get xboardSubscriptionExpired => '订阅已过期';

  @override
  String get xboardSubscriptionHasExpired => '订阅已过期';

  @override
  String get xboardSubscriptionStatus => '订阅状态';

  @override
  String get xboardSwitch => '切换';

  @override
  String get xboardTokenExpiredContent => '您的登录状态已过期，请重新登录以继续使用。';

  @override
  String get xboardTraffic => '流量';

  @override
  String get xboardTrafficExhausted => '流量已用完';

  @override
  String get xboardTrafficUsedUp => '流量已用完';

  @override
  String get xboardUpdateSubscription => '更新订阅';

  @override
  String get xboardUsed => '已用';

  @override
  String get xboardUsedTraffic => '已用';

  @override
  String get xboardValidityPeriod => '有效期';

  @override
  String get years => '年';
}
