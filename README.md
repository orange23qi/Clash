# Clash

Stash、Shadowrocket 和 Android 的公开分流模板。订阅地址只填在本机副本里。配置中的策略组决定流量去向，具体节点来自你自己的订阅。

## 客户端入口

| 用途 | 配置 |
| --- | --- |
| Stash | [主配置](stash/config.yaml) · [订阅转换](stash/rule.ini) · [工作配置](stash/work_rule.ini) |
| Shadowrocket | [完整版](shadowrocket/rule.conf) · [最新版本号](shadowrocket/version.txt) · [iTools](shadowrocket/itools.conf) |
| Android Box for Magisk | [本机控制面板配置](box_for_magisk/config.yaml) |

这些路径和 [共享规则目录](ruleset/) 用于订阅更新，大小写也要保持一致。修改共享规则后，检查引用方的匹配顺序。客户端保存的手动选择可能覆盖模板首选项。

## 本机设置

- 个人配置和备份放在仓库外，或放到已忽略的 `.local/`。不要把真实订阅、节点、控制密钥或家庭网段写进公开模板。
- 家庭路由在 OpenClash 本地覆写中维护。`ruleset/Home.list` 仅保留旧路径，不再提供可匹配的网段。自建配置如果仍引用该文件，请先迁移到本地规则。
- Android 控制接口仅绑定回环地址。局域网代理监听沿用原设置。

## 维护与测试

- [流媒体标签说明](docs/substore-media-labels.md) 与 [部署脚本](scripts/substore-media-check.js)
- [回归测试](tests/substore-media-check.test.js) 与 [历史设计记录](docs/archive/googlevpn/)
- [提交前扫描](.githooks/pre-commit) 与 [GitHub 自动扫描](.github/workflows/gitleaks.yml)

在仓库根目录运行测试。

```sh
python3 tests/shadowrocket-version.py
ruby tests/routing.rb
node --check scripts/substore-media-check.js
node tests/substore-media-check.test.js
git diff --check
```

新克隆的仓库需要单独启用本地检查。安装 [Gitleaks](https://github.com/gitleaks/gitleaks) 8.30.1 后，确认没有自定义 hooksPath 和现有 pre-commit 钩子，再运行以下命令。已有钩子时将检查合并到原流程。

```sh
install -m 755 .githooks/pre-commit "$(git rev-parse --git-path hooks)/pre-commit"
git hook run pre-commit
```

本地钩子检查暂存内容。GitHub 工作流会在推送、拉取请求和手动触发时扫描提交历史和检出文件。扫描不能取代人工检查，尤其要留意个人域名和内网地址。

## 分流例外

[Direct.list](ruleset/Direct.list) 用于国内下载节点、国内站点和指定公共网页，排在广告过滤之后、服务分组之前。仅添加确定可直连的域名。不要把共享 CDN、Apple Intelligence 或游戏账号域名整体加入直连。Android 模板内联同一份规则。任天堂服务使用仓库维护的 [Nintendo.list](ruleset/Nintendo.list)，仅匹配域名。

### 小火箭如何核对版本

在首页下拉进入「代理分组」，查看「📌 配置版本」后的数字，与[最新版本号](https://raw.githubusercontent.com/orange23qi/Clash/refs/heads/main/shadowrocket/version.txt) 比对。也可以从「配置」进入当前配置的 ⓘ →「代理分组」。版本分组显示主配置和本仓库所引用规则的发布版本。它不参与分流，也不代表手机已刷新所有远程缓存。

版本不一致或没有版本分组时，打开「配置」，点击 `rule.conf`，选择「更新配置」，再确认正在使用它。首次导入请使用[完整版地址](https://raw.githubusercontent.com/orange23qi/Clash/refs/heads/main/shadowrocket/rule.conf)。更新远程配置会覆盖本地编辑。

### 小火箭自动版本号

启用本仓库的提交钩子后，修改 `shadowrocket/rule.conf` 或它直接引用的本仓库规则集时，提交前会同步更新首行、版本分组和 `shadowrocket/version.txt`。按北京时间编号，同一天每次提交加一，跨天从 1 开始。一次提交改多份规则只更新一次。只改 iTools、其他客户端、未引用的规则或文档时不更新。第三方规则源自行变化不触发本仓库发布。

直接在 GitHub 修改 main 时，工作流会为漏更新的推送补交版本号。已由本地钩子更新的版本不会再次增加。通过工具直接发布暂存区时，先运行 `git hook run pre-commit`，再读取暂存区和生成文件树，确保规则与版本同时上线。

[Amazon.list](ruleset/Amazon.list) 保留亚马逊站点、已知视频分发和登录服务。其他共享 AWS 域名及与代理兜底重叠的网段由 [AWSDirect.list](ruleset/AWSDirect.list) 在游戏、媒体、Apple 等规则之后处理。IP 规则使用 `no-resolve`，不会为匹配网段主动做 DNS 查询。此前命中的 WhatsApp 网段保持原策略。此调整不按端口识别 BT，也不保证所有 BT 或所有 AWS 地址直连。

为保持媒体与账号的原出口，保留了 Disney+ 在美东的 API Gateway 后缀、新加坡 S3 共用主机和已知媒体 CDN 等例外，访问这些共享端点的其他应用也可能走代理。Amazon 组中的 Cognito 与 GameLift 延续此前路由。Android 模板沿用 ProxyMedia 和 Global。iOS 共享列表仅用域名匹配，转换配置单独保留 Prime Video 的 Android 进程名。
