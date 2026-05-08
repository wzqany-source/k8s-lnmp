k8s-lnmp
将 Docker-LNMP 架构迁移至 Kubernetes 集群的最小可行实践。
问题
Docker-Compose 解决了单机环境一致性问题，但面临三个瓶颈：
无自愈能力：容器异常退出后需手动 docker-compose up 恢复；
无服务发现：容器 IP 随重启变化，硬编码 IP 导致配置脆弱；
无声明式管理：扩缩容、更新需手动操作，无法版本化追踪。
目标：在不引入 Helm、Ingress、HPA 等复杂组件的前提下，验证传统 LNMP 在 K8s 上的最小可行部署。
方案架构
plain
复制
┌─────────────────────────────────────────────┐
│              Minikube 单节点集群               │
│  ┌─────────────┐      ┌─────────────────┐   │
│  │  nginx-pod  │──────│  nginx-service  │   │
│  │  (NodePort) │      │  31987 → 80     │───┼──→ 外部访问
│  └─────────────┘      └─────────────────┘   │
│         │                                     │
│         │ ClusterIP:3306                      │
│         ▼                                     │
│  ┌─────────────┐      ┌─────────────────┐   │
│  │  mysql-pod  │──────│  mysql-service  │   │
│  │  + PVC 5Gi  │      │  ClusterIP:3306 │   │
│  └─────────────┘      └─────────────────┘   │
└─────────────────────────────────────────────┘
核心资源对象
表格
文件	资源	职责
mysql-pvc.yaml	PersistentVolumeClaim	申请 5Gi 存储，保障 MySQL 数据不因 Pod 重建而丢失
mysql-deployment.yaml	Deployment + Pod	运行 MySQL 8.0，副本数 1，挂载 PVC
mysql-service.yaml	Service (ClusterIP)	暴露 MySQL 3306，仅供集群内部访问
nginx-deployment.yaml	Deployment + Pod	运行 Nginx，处理静态资源与反向代理
nginx-service.yaml	Service (NodePort)	将容器 80 端口映射到宿主机 31987，供外部访问
deploy.sh	一键部署脚本	kubectl apply -f . 一键拉起全栈
设计决策
数据库副本数 = 1：MySQL 有状态，单副本避免 K8s 原生多副本带来的数据一致性复杂度；
NodePort 而非 Ingress：最小可行方案，不引入 Ingress Controller 依赖；
none 驱动：复用宿主机 Docker，降低 VM 内嵌套虚拟化开销。
快速开始
bash
复制
# 1. 克隆仓库
git clone https://github.com/wzqany-source/k8s-lnmp.git
cd k8s-lnmp

# 2. 一键部署
chmod +x deploy.sh
./deploy.sh

# 3. 验证状态
kubectl get pods -A
kubectl get svc

# 4. 访问 Nginx
curl http://<节点IP>:31987
验证记录
部署耗时
从执行 ./deploy.sh 到全部 Pod Running：≤ 30 秒
服务可达性
Nginx 欢迎页：curl http://192.168.49.2:31987 → Welcome to nginx! ✅
MySQL 集群内连接：从临时 Pod 可正常连接 mysql-service:3306 ✅
故障恢复
VM 关机重启后，重新执行 ./deploy.sh，5 分钟内恢复全栈服务。
踩坑记录
详见 docs/pitfalls.md，核心 4 条：
ImagePullBackOff：VM 重启后 none 驱动状态丢失，需重新 kubectl apply；
PVC Pending：初次部署需确认 StorageClass 可用；
Service 类型混淆：ClusterIP 仅供集群内，外部访问必须用 NodePort；
deploy.sh 路径问题：脚本需与 YAML 同目录执行，或内部加 cd 逻辑。
效果
表格
指标	数值
一键部署时间	≤ 30 秒
VM 重启恢复时间	≤ 5 分钟
掌握 K8s 核心资源	Pod / Deployment / Service / PVC / NodePort
引入复杂度	0（无 Helm / Ingress / HPA）
演进路线
当前：单节点 Minikube，验证核心资源对象；
下一步：引入 ConfigMap / Secret 外置配置，尝试多节点部署；
长期：Helm 打包，对接云厂商托管 K8s（ACK / TKE）。
环境信息
K8s 版本：v1.35.1（Minikube v1.35.1，none 驱动）
MySQL 镜像：mysql:8.0
Nginx 镜像：nginx:latest
节点：单节点（db-srv / 192.168.229.136）
相关项目
docker-lnmp —— 容器化初版，为本次迁移提供镜像与编排经验
lnmp-dual-server —— 传统双机高可用架构
