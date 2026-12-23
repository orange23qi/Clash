# Clash

Stash、Shadowrocket 和 Android 的公开分流模板。订阅地址只填在本机副本里。配置中的策略组决定流量去向，具体节点来自你自己的订阅。

## 客户端入口

| 用途 | 配置 |
| --- | --- |
| Stash | [主配置](stash/config.yaml) · [订阅转换](stash/rule.ini) · [工作配置](stash/work_rule.ini) |
| Shadowrocket | [完整版](shadowrocket/rule.conf) · [简化版](shadowrocket/local_rule.conf) · [iTools](shadowrocket/itools.conf) |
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

小火箭简化版的未匹配流量默认直连。更新时请重新下载配置和规则集，单独刷新规则集无法更新兜底策略。运行 `ruby tests/routing.rb` 检查规则顺序、引用和直连范围。
