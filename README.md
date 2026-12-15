# Spring Cloud 小组协作工程（父工程 + Eureka 注册中心 + Feign 服务调用）

一个 Maven 父子工程，演示小组用 GitHub 进行协作开发、用 Eureka 搭建服务注册中心，并用 OpenFeign 实现服务调用。
本仓库包含 **父工程骨架**、**注册中心服务端** 与 **Feign 调用演示**。

| 模块 | 端口 | 说明 |
|---|---|---|
| share-cloud-parent（父 pom） | — | 统一 Spring Boot / Spring Cloud 版本、统一 JDK 与插件配置，聚合子模块 |
| eureka-server | 8761 | Eureka 注册中心，提供服务的注册与发现 |
| feign-demo | 8080 | Feign 调用演示（消费者）：不依赖注册中心，用 url 直连生产服务 |

技术栈：Spring Boot 3.3.0、Spring Cloud 2023.0.3、Eureka、OpenFeign、JDK 17、Maven 父子工程。

> 分工：本仓库只实现第 1 项（GitHub 协作）、第 2 项（父工程 + 注册中心）、第 4 项（Feign 服务调用）；
> 第 3 项「生产服务 + 消费服务」由组员各自负责，不放在本仓库。feign-demo 是第 4 项的调用演示，
> 它调用的生产服务由组员提供（默认地址 `http://localhost:8081/producerget`）。

## 一、工程搭建

- 父 `pom.xml` 继承 `spring-boot-starter-parent`，在 `dependencyManagement` 里导入 `spring-cloud-dependencies`，
  子模块不再重复写版本号。
- 子模块继承父工程，只声明自己需要的依赖。
- 每个子模块都配置 `spring-boot-maven-plugin`，`mvn package` 后可直接 `java -jar` 运行。

## 二、注册中心（Eureka）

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

启动后访问 <http://localhost:8761/>，“Instances currently registered with Eureka” 列表即为已注册服务；
生产服务、消费服务把 `eureka.client.service-url.defaultZone` 指向 `http://localhost:8761/eureka/` 即可完成注册。

## 三、Feign 服务调用（第 4 项）

依赖（feign-demo 的 `pom.xml`）：

```xml
<dependency>
    <groupId>org.springframework.cloud</groupId>
    <artifactId>spring-cloud-starter-openfeign</artifactId>
</dependency>
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-web</artifactId>
</dependency>
```

启动类加注解，指定 Feign 接口所在包：

```java
@SpringBootApplication
@EnableFeignClients(basePackages = "com.yht.feign")
public class FeignDemoApplication { ... }
```

Feign 调用接口（`com.yht.feign.FeignProducerClient`）：

```java
// name 是请求接口服务的唯一标识，必须加上，但只有配置 eureka 的时候，这个属性才生效
// url 是请求的接口服务 IP + 端口，如果配置了 eureka，则该属性可以不配
@FeignClient(name = "producer", url = "http://localhost:8081")
public interface FeignProducerClient {

    // 抽象方法：要求与请求接口服务中的方法同名 / 同参 / 同返回值
    @GetMapping("/producerget")
    String prodcuerget();
}
```

消费者控制器（`com.yht.feign.ConsumerController`）：

```java
@RestController
public class ConsumerController {

    @Autowired
    private FeignProducerClient feignProducerClient;   // 注入 Feign 接口

    @GetMapping("/consumerget")
    public String consumerget() {
        return feignProducerClient.prodcuerget();      // 调用 Feign 接口里的抽象方法
    }
}
```

生产服务（组员负责）需提供对应接口：

```java
@RestController
public class ProducerController {
    @GetMapping("/producerget")
    public String prodcuerget() {
        return "producer controller!!!";
    }
}
```

实测：生产服务在 `8081`、feign-demo 在 `8080`，访问 <http://localhost:8080/consumerget> 返回
`producer controller!!!`（截图见 `docs/screenshots/feign-consumerget.png`）。

### 7.2 如果接入 Eureka

若生产服务已注册到 Eureka，Feign 接口去掉 `url`，由 Eureka 解析服务名对应的 IP + 端口：

```java
@FeignClient(name = "producer")   // 由 eureka 去解析该标识所对应的 ip+port
public interface FeignProducerClient { ... }
```

此时 feign-demo 需要额外加 `spring-cloud-starter-netflix-eureka-client` 依赖，并在 `application.yml` 里配置
`eureka.client.service-url.defaultZone: http://localhost:8761/eureka/`。

## 四、启动方式

方式一（脚本，推荐）：

```
双击 start-all.bat      # 检查 jar（缺则自动 mvn package）→ 启动 eureka-server(8761) + feign-demo(8080)
双击 stop-all.bat       # 停止这两个服务
```

方式二（IDEA / 命令行）：

```
mvn -DskipTests clean package
java -jar eureka-server/target/eureka-server-1.0.0.jar
java -jar feign-demo/target/feign-demo-1.0.0.jar
```

注意：`/consumerget` 能否返回内容取决于组员的生产服务（`localhost:8081`）是否已启动。

## 五、协作流程（GitHub）

0. **先给写权限**：仓库所有者进入 Settings → Collaborators（新界面为 Collaborators and teams / access）→ Add people → 输入组员的 GitHub 用户名 → 角色选 Write → 添加；组员到 GitHub 通知或邮箱里点 Accept invitation 接受邀请。没有这一步，组员在网页上「Add file → Upload files」会被 403 拒绝，`git push` 也会报 `Permission to ... denied`。
   - HTTPS 推送不能用账号密码，需用 GitHub Desktop / VS Code 的 GitHub 登录，或在 GitHub → Settings → Developer settings → Personal access tokens 生成 token 当密码；
   - 不想加协作者的话，组员可先 Fork 本仓库，在自己的 fork 里上传文件后发起 Pull Request。
1. 从 `main` 拉功能分支：`git switch -c feature/<功能>`
2. 本地提交后推送：`git push -u origin feature/<功能>`
3. 在 GitHub 上发起 Pull Request，评审通过后合并到 `main`
4. 合并后回到 `main` 拉取最新代码，再开下一个分支

常见报错对照：

| 现象 | 原因 | 解决 |
| --- | --- | --- |
| 网页上传报 `You need write access` / 403 | 还不是协作者 | 所有者按上面第 0 步邀请并接受 |
| `Permission to ... denied` / `403` | 登录的不是被邀请的账号 | 核对 `git config user.name`、凭据管理器里的 GitHub 账号 |
| `Support for password authentication was removed` | 用密码做 HTTPS 凭据 | 改用 GitHub Desktop 登录或 PAT |
| `Updates were rejected ... fetch first` / `non-fast-forward` | 远端 main 已有新提交（历史被改写过） | 先 `git pull --rebase origin main`，或从最新 main 重新切分支 |
| `failed to connect` / timeout | 访问不了 GitHub | 大学生网络可挂代理：`git config --global http.proxy http://127.0.0.1:7890` |

分支约定：

- `main`：可运行的主干
- `feature/eureka-server`：注册中心模块
- `feature/feign-demo`：Feign 服务调用演示
- 组员按模块各开自己的 `feature/producer-client`、`feature/consumer-client` 等分支

## 六、目录结构

```
share-cloud/
├── pom.xml                     父工程
├── eureka-server/              注册中心
│   ├── pom.xml
│   └── src/main/java/com/yht/eureka/EurekaServerApplication.java
│   └── src/main/resources/application.yml
├── feign-demo/                 Feign 调用演示（第 4 项）
│   ├── pom.xml
│   └── src/main/java/com/yht/feign/
│       ├── FeignDemoApplication.java
│       ├── FeignProducerClient.java
│       └── ConsumerController.java
│   └── src/main/resources/application.yml
├── docs/                       说明文档与运行截图
├── start-all.bat / stop-all.bat（+ .ps1）
├── sync.bat / sync.ps1 / sync-hidden.vbs   三方自动同步
└── README.md
```

## 七、三方同步（本地 / GitHub / Copilot 应用）

- 本地 `E:\deepseek\share-cloud` 是唯一工作目录；`C:\Users\asus\.copilot\repos\share-cloud` 是指向它的目录联接（Junction），在 Copilot 应用里改文件 = 改这里。
- 计划任务 `share-cloud-sync` 每 5 分钟执行一次，动作是 `wscript.exe sync-hidden.vbs`（隐藏运行，不弹窗）→ `sync.bat` → `sync.ps1`：先 `git pull --rebase --autostash`，有改动就提交，再 `git push`。
- 代理（127.0.0.1:7890）没开时脚本自动跳过本轮，不报错、不刷日志；代理恢复后下一轮自动补同步。
- 手动同步：双击 `sync.bat`，或 `schtasks /Run /TN share-cloud-sync`；查看日志 `logs\sync.log`。
- 详细说明见 `docs\同步说明.md`。
