# iOS 应用侧

上游没有 iOS，这一层全是 fork 的。构建与发布见 [release-ios.md](release-ios.md)，合上游要重做的移植见
[merge-upstream.md](merge-upstream.md)；这里记的是**应用内**几个容易踩、且症状离成因很远的地方。

## Concord 服务通道

`ios/Runner/Channels/ServiceChannel.swift` 同时注册服务和核心通道。服务负责 VPN 生命周期，
`lib/core/api/channels/ios_channel.dart` 的 `IosFrameChannel` 在核心通道收发帧、轮询事件。
Swift 对核心调用返回 Flutter 二进制数据，Dart 按字节读取。若 VPN 已连接但线路为空，
分别检查服务应答、核心帧的返回类型与事件轮询。用 `test/lint/fork_invariants_test.dart` 核对通道注册。

## Dart 的 iOS 专属接入

`lib/plugins/ios_service.dart` 持有 iOS 专属方法、`IosCoreState` 和 `IosServiceListener`。
通用 `Service` 只注册一次入站处理器，把平台扩展消息转给 `dispatchIosServiceCall`；iOS 调用方显式导入
专属文件以使用 extension。不能在专属适配器再次注册同名通道的处理器，否则会覆盖 Core 事件接收。
隧道诊断继续由 NE 自答，Core 的回复仍遵守下文的字节约定。

## 共享配置与隧道

Runner 与 PacketTunnel 通过 App Group 共享配置及资源。目录解析见 `lib/common/data_dir.dart`。
检查路径时要包含品牌子目录。iOS 的配置切换交由隧道处理，避免在选择配置时重复启动核心。
健康检查应分别验证隧道状态和所选线路的出口。

## 面板导入订阅：隧道没开时不能问 core 要校验

面板（`lib/xboard/`）在**存配置之前**要 core 校验一遍。iOS 上 core 只活在 PacketTunnel 里，
隧道没开时 `ServiceChannel` 直接回 `nil`；上游 v0.9.1 起这个 `nil` 被抛成
`CoreMethodException('Core did not answer validateConfig')`，于是「登录后自动导入订阅」「手动加订阅」
全部失败。`login()` 不 await 这次导入、catch 里只写日志，用户看到的是**「无可用套餐」**——
离成因很远。（v0.8.96 看似正常，是因为当时 `nil` 被 `?? ''` 读成「配置没问题」，校验根本没做。）

修法在 `lib/xboard/utils/xboard_core_validation.dart`，只碰面板自己的调用点：

- 先用 `ping` + `getCoreState`（**扩展自答，不经过 core**）探 core 可达性；
- 可达 → 将校验输入暂存到 `appPath.homeDirPath/.validation/` 下每次独立的目录，再交给 core；
  Runner 的 `Library/Caches` 临时文件对 PacketTunnel 不可见，直接传路径会导致「代理关闭能导入、打开就失败」。
  文件和字符串校验都必须走此共享路径；完成或抛错均删除临时目录。age 解密成功后还要把结果复制回调用方的文件；
- 不可达 → 跳过 core 校验、**先把配置存下来**，用本地结构校验兜底（YAML 映射、有
  `proxies` 或 `proxy-providers`），把权威校验推迟到隧道起来时——连接时 `applyProfile`
  仍会把同一份配置交给 core，起不来会以 core 的错误呈现。
- 带 age 密钥时一律走 core：解密只有 core 做得了。

普通配置刷新（仪表盘配置卡、配置详情和自动更新）及文件导入仍由上游的
`ProfilesAction` / `Profile.saveFile` 调用 `validateProfile`。它们的 `appPath.tempFilePath`
通过 `lib/common/data_dir.dart` 的 `forkTempDir` 在 iOS 解析到 App Group 的
`Library/Caches/<appName>`，以便 PacketTunnel 读取临时文件；其他平台继续使用系统临时目录。
不能只为 XBoard 导入暂存共享副本，否则普通配置刷新仍会把 Runner 缓存路径传给扩展并报
`operation not permitted`。没有 App Group 的未签名环境保留系统临时目录回退。
普通上游路径在隧道没开时仍要求 core 校验；本地结构校验降级只属于面板导入。

普通配置刷新通过 `Request.getFileResponseForUrl` 的 `downloadXBoardProfile` 接缝识别 iOS 面板订阅：
当前账户缓存的 `subscribeUrl` 要精确匹配；配置订阅源按 scheme/host/port 匹配。不能只认配置源域名，
账户返回的原始订阅 URL 可能属于另一个域名。匹配后复用 `SubscriptionDownloader.fetchSubscription` 的
原 URL + 配置 SOCKS5 代理竞速，不改写路径或 token，不创建 Profile、不更新 provider 状态。
响应原字节和订阅头仍交给上游保存流程；其他下载沿用原逻辑。普通刷新保留 20 秒总预算，
面板导入保留 30 秒及竞速内的配置校验，取消和超时均关闭客户端。

## 隧道断开与平台方法

配置重载无回复时，先核对同一轮 VPN 状态、扩展日志与设备终止报告，再区分服务不可用、调用失败与配置错误。诊断记录不得包含订阅或凭据。
共享 Dart 新增平台方法时，核对 `ios/Runner/Channels/AppChannel.swift` 对不适用的 Android 能力是否返回了合理的默认值。

## 远程配置请求与账户初始化

SDK 配置源自行创建 Dio / HttpClient，不读取面板 API 的 HttpConfig。初始化先通过
`XBoardTransport.ensureDirectRoute` 解析配置源域名并登记 iOS 排除路由，随后交给 SDK 按原 URL、
配置的 TypeA / TypeD 鉴权和正常 HTTPS 流程请求。不要通过 HttpOverrides 强制配置请求连接物理 DNS
返回的首个 IP：该结果可能来自其他可用接口，也会绕过系统地址选择与失败回退。
初始化检查合并并发调用，失败即结束当次操作；刷新等待已有操作完成，后续显式重试才启动新操作。
账户页继续等待 SDK 就绪，失败时显示原因与重试入口。相关回归在 `test/xboard/providers/`、
`test/xboard/config/` 和 `test/xboard/infrastructure/board_transport_test.dart`。
