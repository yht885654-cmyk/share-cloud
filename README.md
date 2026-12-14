# Spring Cloud 小组协作工程（父工程 + Eureka 注册中心）

一个 Maven 父子工程，演示小组用 GitHub 进行协作开发、并用 Eureka 搭建服务注册中心。
本仓库当前包含 **父工程骨架** 与 **注册中心服务端**。

| 模块 | 端口 | 说明 |
|---|---|---|
| share-cloud-parent（父 pom） | — | 统一 Spring Boot / Spring Cloud 版本、统一 JDK 与插件配置，聚合子模块 |
| eureka-server | 8761 | Eureka 注册中心，提供服务的注册与发现 |

技术栈：Spring Boot 3.3.0、Spring Cloud 2023.0.3、Eureka、JDK 17、Maven 父子工程。

## 一、工程搭建

- 父 `pom.xml` 继承 `spring-boot-starter-parent`，在 `dependencyManagement` 里导入 `spring-cloud-dependencies`，
  子模块不再重复写版本号。
- 子模块继承父工程，只声明自己需要的 `spring-cloud-starter-netflix-eureka-server`。
- 每个子模块都配置 `spring-boot-maven-plugin`，`mvn package` 后可直接 `java -jar` 运行。

## 二、注册中心

`eureka-server/src/main/resources/application.yml`：

```yaml
server:
  port: 8761
eureka:
  client:
    # 单机注册中心：不向自己注册、不从其他节点拉取注册表
    register-with-eureka: false
    fetch-registry: false
    service-url:
      defaultZone: http://localhost:8761/eureka/
  server:
    enable-self-preservation: false
```

启动后访问 <http://localhost:8761/>，页面上 “Instances currently registered with Eureka” 列表即为注册到该中心的服务；
生产服务、消费服务把 `eureka.client.service-url.defaultZone` 指向 `http://localhost:8761/eureka/` 即可完成注册。

## 三、启动方式

方式一（脚本，推荐）：

```
双击 start-all.bat      # 会先检查 jar，没有就自动 mvn package，然后后台启动并等到 8761 就绪
双击 stop-all.bat       # 停止注册中心
```

方式二（IDEA / 命令行）：

```
mvn -DskipTests clean package
java -jar eureka-server/target/eureka-server-1.0.0.jar
```

## 四、协作流程（GitHub）

1. 从 `main` 拉功能分支：`git switch -c feature/<功能>`
2. 本地提交后推送：`git push -u origin feature/<功能>`
3. 在 GitHub 上发起 Pull Request，评审通过后合并到 `main`
4. 合并后回到 `main` 拉取最新代码，再开下一个分支

分支约定：

- `main`：可运行的主干
- `feature/eureka-server`：注册中心模块
- 其他成员按模块各开 `feature/producer-client`、`feature/consumer-client` 等分支

## 五、目录结构

```
share-cloud/
├── pom.xml                     父工程
├── eureka-server/              注册中心
│   ├── pom.xml
│   └── src/main/java/com/yht/eureka/EurekaServerApplication.java
│   └── src/main/resources/application.yml
├── docs/                       说明文档与运行截图
├── start-all.bat / stop-all.bat
└── README.md
```
