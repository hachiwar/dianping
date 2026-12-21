# 部署与运维

## 本机启动

项目由 Nginx、两个 Spring Boot 实例、MySQL、Redis 和 RabbitMQ 组成。Docker Compose 使用健康检查控制启动顺序，后端实例通过 Redis 共享 Session。

```powershell
Copy-Item .env.example .env
# 将 .env 中的密码和 OPERATIONS_TOKEN 替换为独立随机值
docker compose config --quiet
docker compose up --build -d --wait --wait-timeout 300
Invoke-RestMethod http://localhost:8080/actuator/health
```

浏览器访问 `http://localhost:8080`。按照注册、登录、领取优惠券、选择套餐、下单、查看券码和通知、发表评论的顺序验收。演示数据包含 3 家商家和 4 个套餐，由 `DEMO_DATA_ENABLED` 控制初始化。

## 公网访问

在已经配置 `.env` 的 Windows 主机运行以下脚本。

```powershell
.\scripts\start-public-demo.ps1
```

脚本构建镜像、启动组件，创建 Cloudflare HTTPS 入口，自动写入公网来源、逐个更新后端并验证公网健康。当前地址保存于 `evidence/public-url.txt`。注册、登录、优惠券、订单、券码和通知使用实际业务数据链路。Session 与 CSRF Cookie 启用 Secure 属性，本机入口绑定回环地址。

脚本同时启动隐藏的 PowerShell 地址同步进程，每 15 秒检查当前 tunnel 启动日志与地址。tunnel 自动重启并分配新地址时，该进程更新后端来源配置和地址文件。进程号保存在 `evidence/public-watch.pid`，异常日志位于 `evidence/public-watch.log`。主机重启后重新执行启动脚本即可恢复地址同步进程。

服务运行依赖这台主机的网络、Docker 和 tunnel 容器持续工作。Quick Tunnel 地址在连接进程重新启动后可能变化。需要长期固定地址时使用下节的域名部署方式。公网连接镜像以 digest 固定，便于重复构建。

2026 年 12 月 19 日已通过公网 HTTPS 完成注册、Session 更新、领券、幂等下单、16 位券码、通知、退出及重新登录验收。价格由后端计算，128 元套餐使用 38 元新人券后订单金额为 90 元。

## HTTPS 部署

使用 Linux 主机、Docker Engine 和 Docker Compose 2.24.4 或更高版本。将域名 A/AAAA 记录指向主机，开放 TCP 80、TCP 443 和 UDP 443。仓库克隆到部署目录，在该目录配置 `.env`，并将权限设置为部署用户可读。

```bash
cp .env.example .env
chmod 600 .env
# 编辑 .env，填写随机密码、PUBLIC_DOMAIN、ACME_EMAIL
bash scripts/deploy.sh "$(git rev-parse HEAD)"
```

默认发布模式使用 `docker-compose.production.yml`。Caddy 自动申请与续期证书，并持久化证书数据。Nginx 位于内部网络，后端使用 Secure Cookie，CORS 来源由 `PUBLIC_DOMAIN` 配置。MySQL、Redis 和 AMQP 端口留在容器网络，RabbitMQ 管理端口仅绑定主机回环地址。

发布脚本核对 HEAD、目标提交及工作区状态后构建镜像，再依次等待共享依赖、backend-1、backend-2、Nginx 与 Caddy 健康。脚本逐个核对后端的 `APP_REVISION`，最后验证域名 HTTPS 健康地址。同一目录使用文件锁防止并行发布。

本机发布脚本可使用 `bash scripts/deploy.sh "$(git rev-parse HEAD)" local`。该参数使用基础 Compose 的 HTTP 入口。

## 数据库迁移

应用启动时由 Flyway 执行 `backend/src/main/resources/db/migration` 下的版本化 SQL，Hibernate 使用 `validate` 检查实体与表结构。V1 初始化 12 张业务表，Flyway 自身维护迁移历史表。backend-2 等待 backend-1 健康后启动，后续迁移由 Flyway 的数据库锁协调。

空库保持 `FLYWAY_BASELINE_ON_MIGRATE=false`。已有课程项目数据库接入前先备份并核对 V1 表结构，将此配置临时改为 `true`，完成首次启动和实体校验后改回 `false`。已有缺失字段或约束须编写明确的迁移 SQL。

后续结构变更增加新的 `V2__...sql`、`V3__...sql`，保留已执行文件。双实例发布时让结构变更兼容上一个应用版本，字段删除和重命名采用分阶段发布。回退前检查数据库兼容性。

## GitHub Actions

`Build and test` 执行 Java 21 测试、前端构建、依赖审计、基础与两种公网 Compose 校验与部署脚本语法检查。

手动运行 `Deploy demo server` 前，在仓库 `demo` 环境配置 `DEPLOY_HOST`、`DEPLOY_USER`、`DEPLOY_SSH_KEY`、`DEPLOY_KNOWN_HOSTS` 和 `DEPLOY_PATH`。目标目录须已有仓库与服务器 `.env`。主机公钥使用核验后的值，SSH 用户须能够执行 Docker。

工作流按选择的 Git 提交更新目标目录，并执行部署脚本。失败时保留诊断日志。需要回退时选择兼容数据库的前一提交重新发布。

## 备份与恢复

在仓库根目录运行以下 PowerShell 命令。密码可从本机 `.env` 安全加载到进程环境。

```powershell
$env:MYSQL_ROOT_PASSWORD = "<数据库 root 密码>"
.\scripts\backup-db.ps1
.\scripts\restore-db.ps1 -BackupFile .\backups\dianping-YYYYMMDD-HHMMSS.sql -Database dianping_restore_YYYYMMDDHHMMSS
```

恢复目标必须为一个全新的数据库。脚本拒绝当前业务库、已存在目标和包含数据库切换语句的备份，直接复制 SQL 字节后导入，校验订单、优惠券、Outbox、消费记录、孤立引用和负数库存。失败时保留隔离目标供检查，当前业务继续使用原数据库。

正式切换恢复库时，先进入维护窗口，停止两个后端以暂停请求写入与消息消费者，保留 Broker 数据。在 `.env` 修改 `MYSQL_DATABASE` 前，为应用数据库账号授予目标库权限，更新目标库和当前旧库的差异记录。使用全新 Redis 缓存与 Session 命名空间，核对恢复点之后的队列消息、Outbox 和幂等记录，再重建后端并完成订单、券码与通知对账。确认一致后恢复流量。备份应另外保存到主机外存储。

## 交易与消息运行说明

订单、库存、优惠券数量与 Outbox 由 MySQL 本地事务统一提交。应用在提交回调中首次发布消息并等待确认，失败事件由每 5 秒扫描最多 100 条的任务继续投递。发布确认且消息未被退回后清理 Outbox。

券码、邀请奖励、站内通知和消费记录在同一消费事务处理，提交成功后手动 ACK。单次投递最多执行 3 次，两次等待分别为 100 ms 和 200 ms，持续失败转入死信。重放保留原消息 ID，目标确认且未退回后 ACK 原死信，失败时重新入队。

下单提交后删除套餐详情缓存，Redis 异常回源由单实例 50 个许可控制。恢复与对账时同时核对订单、库存、优惠券、Outbox、消费记录及奖励记录。

## 故障演练

```powershell
.\scripts\incident-drill.ps1 -Scenario backend-failover
.\scripts\incident-drill-rabbitmq.ps1 -ObservationSeconds 15
```

脚本保存时间、请求结果和恢复状态到 `evidence/drills/`。RabbitMQ 固定节点身份，已有部署在 `.env` 中保留原 `RABBITMQ_HOSTNAME`。Nginx 使用 Docker DNS 定期刷新后端 IP。

运维死信接口同时校验已登录 Session、CSRF 和 `X-Operations-Token`。发布者确认且消息成功路由后才删除 Outbox，死信重放在目标确认后 ACK 原消息，失败时重新入队。重复投递由消费幂等记录处理。

## 验收记录

2026 年 12 月 19 日已完成业务链路验收、空库迁移、已有库基线接入、RabbitMQ 消息跨重建保留、代理客户端身份、隔离恢复和后端重建检查。演练脚本将运行结果写入本地 `evidence/`，便于对照请求、业务状态和恢复结果。

发布脚本在 Linux 隔离容器中验证构建失败、首实例失败、首实例版本错误、成功发布、目标提交错误及未提交源码六条路径。失败会阻止后续实例发布。

当前持久层依赖在单主机运行。发布与恢复需要保留可追溯提交、构建输出、迁移记录、健康结果与脱敏日志。

公网连接重启验收在约 79 秒内完成地址和后端来源自动更新。浏览器首次登录、订单列表和二维码页面已验收，前端构建保留约 1.14 MB 主 JS chunk 的体积提示。固定域名 Caddy 与 SSH 发布路径已完成配置检查。
