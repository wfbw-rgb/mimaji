# 密码集 · 从 GitHub 发布到个人 NAS

GitHub Actions 在云端构建 Linux AMD64 镜像，启动临时空库并检查健康状态，通过后推送到 GitHub Container Registry（GHCR）。NAS 只需出站拉取镜像，更新由你在 NAS 上启动。不需要给 GitHub 提供 NAS 地址、SSH 密钥、设备访问码或主密码。

## 1　准备私有仓库

**已有密码集仓库**　把配置包解压到本地仓库根目录，合并其中的 `.gitignore`，确认没有覆盖自己的修改。提交并推送到默认分支。配置包不修改应用代码。

**第一次上传**　打开 [新建仓库](https://github.com/new)，名称填 `mimaji`，选择 Private。上传完整源码包中 `mimaji` 文件夹的内容。仓库首页应直接显示 `Dockerfile`、`VERSION` 和 `public`。避免多套一层目录。不要把整个工作目录、旧版离线网页、访问码、备份或数据卷拖到网页上。

**核对工作流路径**　仓库默认分支应存在 `.github/workflows/publish.yml`。若网页上传遗漏了隐藏目录，在仓库点 **Add file → Create new file**，文件名填 `.github/workflows/publish.yml`，粘贴同名文件的完整内容并提交。也要检查根目录的 `.gitignore` 与 `.dockerignore`。Git 忽略规则不拦截网页手动上传。

## 2　首次构建

1. 在仓库打开 **Actions → 发布密码集到 GHCR → Run workflow**。选择默认分支，再点 **Run workflow**。未看到按钮时先确认上一步的路径和分支，以及仓库 **Settings → Actions → General** 是否允许运行 GitHub Actions 和官方 checkout 操作。
2. 工作流已声明 `contents: read` 和 `packages: write`，使用自动提供的 `GITHUB_TOKEN`。无需添加个人令牌到仓库 Secrets，也无需把默认工作流权限改为全局读写。
3. 等全部步骤变绿，打开这次运行的 **Summary**，复制以 `MIMAJI_IMAGE=` 开头的一整行。它优先使用镜像摘要，确保下次拉取同一份内容。到 GitHub 个人主页 **Packages** 打开对应的包，确认可见性为 **Private**。
4. 发生 `permission_denied: write_package` 时检查仓库的 Actions 权限。如果此前曾单独推送同名镜像，到对应包的 **Package settings → Manage Actions access** 给当前仓库写入权限。

## 3　让 NAS 读取私有镜像

登录能读取这个包的 GitHub 账号，进入 [Tokens (classic)](https://github.com/settings/tokens)，选择 **Generate new token (classic)**，设置用途和有效期，只勾选 `read:packages`。令牌过期时重新生成并登录。

在 NAS 终端执行以下命令，将 YOUR_USERNAME 换为自己的 GitHub 用户名。出现 Password 提示时粘贴刚生成的令牌。输入时通常不回显。不要把令牌写入命令行、Compose、项目 .env、聊天或 Git 仓库。

```sh
docker login ghcr.io -u YOUR_USERNAME
```

登录和后面的 Compose 命令要用同一个 NAS 系统账号。若需要 sudo，前后一致。Docker 可能将登录信息保存在该账号的配置目录中，请限制访问。NAS 图形管理器可能使用自己的注册表凭据，可在其中单独添加 ghcr.io。

## 4　按部署情况选择一种方式

### 已经运行本地 TAR 镜像

1. 先下载加密备份并单独备份原数据卷，保留原 Compose 文件和旧镜像。以下命令在**原项目目录**中执行。确认容器、数据卷和端口，尤其是 `/data` 的来源。

```sh
docker inspect mimaji --format '{{range .Mounts}}{{println .Source "->" .Destination}}{{end}}'
```

2. 把 Summary 中的 `MIMAJI_IMAGE=...` 加入原项目的 `.env`，已有同名变量则替换那一行。保留其他变量。原 Compose 文件中只把 mimaji 服务的 image 行改为下方写法，并移除该服务的 `pull_policy: never`。保留数据挂载、端口、反向代理和自定义环境配置。不要同时启动另一套项目。

```yaml
    image: "${MIMAJI_IMAGE:?请填写镜像地址}"
```

3. 核对镜像地址后拉取，成功后再重建服务。若原项目使用非默认 Compose 文件名，以下命令需带原有的 `-f 文件名`。

```sh
docker compose config --images
docker compose pull mimaji && docker compose up -d mimaji
docker compose ps
```

### 首次部署

在 NAS 新建独立目录，把 `compose.ghcr.yaml` 复制进去并重命名为 `compose.yaml`。在同目录创建名为 `.env` 的纯文本文件，粘贴 Summary 中的整行 `MIMAJI_IMAGE=...`。不要给文件加 .txt 后缀。在该目录执行上面第 3 步的三行命令。

默认仅绑定 NAS 本机的 `127.0.0.1:17890`。在 NAS 终端运行 `curl -fsS http://127.0.0.1:17890/healthz`，应返回 `ok`。手机访问需按 [部署说明](README.md) 第 2、3 节配置 HTTPS 并读取初始设备访问码。已有实例使用原访问码和主密码。如果旧库意外显示为新建库，请先停止操作并核对数据挂载。

## 5　下一次发布和回退

在本地仓库根目录执行一次 `python version.py --next`，检查并提交版本和代码改动，再推送到默认分支。使用 Python 3.10 或以上版本。可重复第 2 步手动发布，也可推送与 VERSION 一致的标签自动发布。两种触发方式选一个。普通代码提交不会触发镜像发布。

例如 VERSION 为 1.0.4 时，已提交修改后执行以下命令。

```sh
git tag v1.0.4
git push origin v1.0.4
```

在 NAS 更新前保存旧镜像地址并备份数据。替换 .env 中的镜像地址，再执行第 4 节的拉取和启动命令。此流程不自动重启 NAS 上的服务。需要回退时恢复之前的镜像地址并重新拉取、启动。退回离线版时恢复原 Compose 和本地镜像，直接执行 `docker compose up -d`。若涉及数据格式变更，先确认兼容性。不要删除数据卷或执行 `docker compose down -v`。

参考 [GitHub 容器仓库认证](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry)、[手动运行工作流](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow) 和 [Docker 登录说明](https://docs.docker.com/reference/cli/docker/login/)。
