# Spring Cloud 小组协作工程（Eureka + OpenFeign + Resilience4j + Config 配置中心 + Spring Cloud Bus）

一个 Maven 父子工程，演示用 GitHub 进行小组协作开发：用 Eureka 搭建服务注册中心，生产服务注册、消费服务发现并通过 OpenFeign 远程调用，
再在消费服务上用 Resilience4j 做熔断、降级；1217 课加上了配置中心（本地 native / 远程 git 两种配置来源）；1218 课又给配置客户端加上动态刷新（`@RefreshScope` + `/actuator/refresh`）与 Spring Cloud Bus 广播刷新（RabbitMQ，`POST :8001/actuator/busrefresh`）。

| 模块 | 端口 | 说明 |
|---|---|---|
| share-cloud-parent（父 pom） | — | 统一 Spring Boot / Spring Cloud 版本、统一 JDK 与插件配置，聚合子模块 |
| eureka-server | 8761 | 注册中心，提供服务的注册与发现 |
| message-client | 8081 | 生产服务（消息服务）：Eureka 客户端，提供 `/message/send` 接口；1218 起也是配置客户端（`/message/testconfig`、`@RefreshScope`、Bus 订阅） |
| user-client | 8082 | 消费服务（用户服务）：Eureka 客户端 + OpenFeign 调用生产服务 + Resilience4j 熔断降级；1218 起是配置客户端（`/user/testconfig`、`@RefreshScope`、Bus 订阅） |
| feign-demo | 8080 | 1214 课 7.2 结合 Eureka 的 Feign 演示：Eureka 客户端，按服务名 `message-client` 调用生产服务 |
| config-server | 8001 | 1217 配置中心服务端：`native` 读本地 `classpath:/properties/`，`git` 读远程仓库 `share-cloud-config`；同时注册到 Eureka |
| RabbitMQ（本机便携版，不在 Maven 工程里） | 5672（AMQP）/ 15672（管理台） | 1218 课 Spring Cloud Bus 的消息总线，账号 guest / guest；`start-all.ps1` 会在 5672 没监听时自动拉起 `E:\RabbitMQ\start-rabbitmq.bat` |

技术栈：Spring Boot 3.3.0、Spring Cloud 2023.0.3、Eureka、OpenFeign、Spring Cloud CircuitBreaker（Resilience4j）、Spring Cloud Config、Spring Cloud Bus（AMQP / RabbitMQ 4.4）、Spring Boot Actuator、JDK 17、Maven 父子工程。

与作业要求的对应关系：

| 要求 | 实现位置 |
|---|---|
| 1. 使用 Git 进行项目协作 | 本仓库（分支、提交记录、PR 流程见第七节） |
| 2. 组长：工程搭建 + 创建注册中心 | 父 `pom.xml` + `eureka-server`（8761） |
| 3. 组员：完成一个生产 / 一个消费 | `message-client`（生产，8081）+ `user-client`（消费，8082） |
| 4. 使用 Feign 实现服务调用 | `user-client` 的 `FeignMessageController`（按服务名调用 + 熔断降级）；`feign-demo`（Eureka + Feign 基础演示，按服务名调用） |
| 5. 熔断降级（1215 课） | `user-client` 的 Resilience4j 配置 + `@CircuitBreaker` + `MessageClientFallbackFactory` |
| 6. 1217 config 配置中心（组长部分） | `eureka-server` 加 Spring Security（admin / 123456，8761）；三个客户端 `defaultZone` 带账号；组员 A/B 的 config-server 接入模板与联调步骤见 [docs/1217-组长交付-eureka-server接入说明.md](docs/1217-组长交付-eureka-server接入说明.md) |
| 7. 1217 config 配置中心（本地 + 远程两版） | `config-server`（8001，native 本地 / git 远程两套 profile）；`user-client` 作为配置客户端（`spring.config.import` + Eureka 发现 config-server），`/user/testconfig` 返回配置文件里的 `student.name`；详见第十二节 |
| 8. 1218 动态刷新 + Spring Cloud Bus | `user-client`、`message-client` 都成为配置客户端（`@RefreshScope` + `spring-boot-starter-actuator`，暴露 `/actuator/refresh`）；Spring Cloud Bus（`spring-cloud-starter-bus-amqp`，RabbitMQ 5672）挂在 `config-server` 上，`POST :8001/actuator/busrefresh` 一次广播即可刷新全部客户端；详见第十三节 |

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

spring:
  application:
    name: eureka-server
  # HTTP Basic login for the Eureka console and /eureka/** endpoints
  security:
    user:
      name: admin
      password: "123456"

eureka:
  client:
    # 单机注册中心：不向自己注册、不从其他节点拉取注册表
    register-with-eureka: false
    fetch-registry: false
    service-url:
      defaultZone: http://localhost:8761/eureka/
  server:
    enable-self-preservation: false
    eviction-interval-timer-in-ms: 5000   # 演示用：剔除下线实例的间隔调短
```

1217 作业起，注册中心加了 **HTTP Basic 登录**（`eureka-server/src/main/java/com/yht/eureka/config/EurekaSecurityConfig.java`）：
`/eureka/**` 关 CSRF，其余请求（控制台、`/actuator/**`）都要认证，账号 **admin / 123456**。
三个客户端模块的 `defaultZone` 相应改成 `http://admin:123456@localhost:8761/eureka/`。

启动后浏览器访问 <http://localhost:8761/>，输入 **admin / 123456** 登录，“Instances currently registered with Eureka” 列表里能看到
`MESSAGE-CLIENT`、`USER-CLIENT`、`CONSUMER-FEIGN` 服务为 `UP`。客户端都把 `eureka.client.service-url.defaultZone` 指向
`http://admin:123456@localhost:8761/eureka/` 完成注册，并把 `lease-renewal-interval-in-seconds` 调成 5 秒、
`lease-expiration-duration-in-seconds` 调成 10 秒（演示用，停掉生产服务后注册中心约 10 秒就会把它剔除）。
用 curl 访问 Eureka 的 API 时同样要带账号：`curl -u admin:123456 http://localhost:8761/eureka/apps`。

## 三、生产服务与消费服务（第 3 项）

### 3.1 生产服务 message-client（端口 8081）

Eureka 客户端，应用名 `message-client`。`MessageController`：

```java
@RestController
@RequestMapping("/message")
public class MessageController {

    @GetMapping("/send")
    public String send() {
        return "send a message successfully !!!!";
    }
}
```

另外为了兼容 1214 课 7.1 的基础 Feign 演示，`ProducerController` 还保留了 `GET /producerget`（返回 `producer controller!!!`）。

### 3.2 消费服务 user-client（端口 8082）

Eureka 客户端，应用名 `user-client`。调用链：`UserController → UserService → FeignMessageController → message-client`。

- `UserController`：`GET /user/regist`，调用 `userService.regist()`
- `UserServiceImpl`：通过注入的 Feign 接口远程调用生产服务（见第四、五节）
- `FeignMessageController`：`@FeignClient(name = "message-client")`，由 Eureka 把服务名解析成 IP + 端口

实测：两个服务都启动后访问 <http://localhost:8082/user/regist>，返回
`User regist success -service :send a message successfully !!!!`（截图 `docs/screenshots/user-regist-ok.png`）。

## 四、Feign 服务调用（第 4 项）

### 4.1 结合 Eureka 的 Feign 演示（feign-demo，8080，1214 课 7.2）

依赖 `spring-cloud-starter-openfeign` + `spring-cloud-starter-netflix-eureka-client` + `spring-cloud-starter-web`；
启动类加 `@EnableDiscoveryClient`（注册到 Eureka、拉取注册表）和 `@EnableFeignClients(basePackages = "com.yht.feign")`。

```java
// name 是生产服务在 Eureka 注册的服务名；不写 url，由注册中心解析 IP + 端口
@FeignClient(name = "message-client")
public interface FeignProducerClient {

    // 抽象方法：要求与请求接口服务中的方法同名 / 同参 / 同返回值
    @GetMapping("/producerget")
    String prodcuerget();
}
```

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

访问 <http://localhost:8080/consumerget> 返回 `producer controller!!!`（截图 `docs/screenshots/feign-consumerget.png`）。

> 说明：1214 课 7.1「基本应用」是 `@FeignClient(name = "producer", url = "http://localhost:8081")` 的 url 直连写法（不配注册中心），
> 本模块一开始按 7.1 直连实现；后来接入 Eureka，改成只写服务名、由注册中心解析（7.2「springboot + eureka + feign」）。
> feign-demo 在 Eureka 里注册的服务名是 `consumer-feign`，启动前需要先起 eureka-server 和 message-client。

### 4.2 生产/消费服务之间的调用：按服务名 + 熔断降级（user-client，8082，1215 课）

生产服务注册到 Eureka 后，Feign 接口去掉 `url`，只保留服务名，由注册中心解析 IP + 端口：

```java
@FeignClient(name = "${teammate.producer.name:message-client}", fallbackFactory = MessageClientFallbackFactory.class)
public interface FeignMessageController {

    @GetMapping("${teammate.producer.path:/message/send}")   // 被调方的方法
    String send();
}
```

`@EnableFeignClients(basePackages = "com.yht.user.feign")` 扫描该接口。服务名和路径都从 `user-client` 的 `application.yml` 里读，默认是 `message-client` + `/message/send`。

### 4.3 换成组员的生产端（仍然走注册中心）

`user-client` 的 Feign 接口**没有写 `url`**，只按服务名从 Eureka 查实例，所以只要组员的生产端注册到同一个 Eureka，消费端就能发现并调用它，不需要直连。

1）`user-client/src/main/resources/application.yml`：

```yaml
# 消费端要调用的生产端（从注册中心按服务名查找，不写 url）
# 要改调组员的生产端：把 name 改成组员在 Eureka 注册的服务名，path 改成组员的接口路径，重启 user-client 即可
teammate:
  producer:
    name: message-client      # 组员生产端的 spring.application.name（注册中心里显示的大写名）
    path: /message/send       # 组员的接口路径
```

2）组员的生产端要注册到**同一个注册中心**（本机为例，把 IP 换成实际运行 Eureka 的机器 IP）：

```yaml
eureka:
  client:
    service-url:
      defaultZone: http://admin:123456@10.249.138.212:8761/eureka/   # 组长的注册中心（带登录账号）
  instance:
    prefer-ip-address: true
    instance-id: ${spring.cloud.client.ip-address}:${server.port}
```

本工程已经做的准备（避免组员连不上）：

- `eureka-server` 监听所有网卡（`:: 8761`），登录账号 admin / 123456；
- 已在本机防火墙添加入站规则：8761 / 8080 / 8081 / 8082；
- `message-client`、`user-client` 的 yml 加了 `spring.cloud.inetutils.preferred-networks: 10.249.`，只按 WLAN 网段注册，不会注册成 VMnet 虚拟网卡 IP（否则别的机器访问不到）；
- 消费端的 `user-client` 也在同一个 Eureka（`defaultZone: http://admin:123456@localhost:8761/eureka/` 即本机）。

3）验证：

- 看注册中心 <http://localhost:8761/>（登录 admin / 123456）：`MESSAGE-CLIENT` 下除了本机实例，还会出现组员机器的实例（例如 `10.249.138.xx:8081`）；
- 访问 <http://localhost:8082/user/regist>：由 `@LoadBalanced` 轮询调用这些实例。
- 只调组员那台：先把本机 `message-client` 停掉（任务管理器结束对应 java，或 `stop-all` 后只起 eureka-server + user-client），再访问 `/user/regist`。
- 如果组员的生产端服务名和接口路径跟默认不一样，只改上面 `teammate.producer.name` / `path` 两行（不用改代码、不用 url）；如果他们的接口返回的是 JSON，把 `FeignMessageController.send()` 的返回类型按实际改即可。
- 如果组员的生产端服务名同样是 `message-client`、接口同样是 `GET /message/send`，那 `user-client` 什么都不用改——组员的实例注册上来，消费端会自动把它和本机实例一起轮询。

## 五、熔断降级（Resilience4j，1215 课 8.x）

### 5.1 概念

- 熔断器是有限状态机：`CLOSED`（正常放行、统计成功/失败/慢调用）→ 失败率或慢调用率达到阈值 → `OPEN`（直接拒绝请求、快速失败，不再调用下游）
  → 等待一段时间 → `HALF_OPEN`（放行少量试探请求）→ 试探成功回 `CLOSED`，失败回到 `OPEN`。
- 降级是熔断的出口动作：`@CircuitBreaker` 保护的方法抛出异常时，优先匹配 `fallbackMethod` 指定的降级方法。
  降级方法的签名规则：返回类型与原方法一致；参数列表与原方法一致，最后追加一个 `Exception` 参数接收异常。
- Feign 层面可用 `fallbackFactory` 做降级；`fallbackFactory` 和 `@CircuitBreaker` 可以同时存在，通常保证一种方式作为主要的降级入口。

### 5.2 消费服务改动

1）`user-client/pom.xml` 增加依赖：

```xml
<!-- resilience4j 熔断降级的核心依赖 -->
<dependency>
    <groupId>org.springframework.cloud</groupId>
    <artifactId>spring-cloud-starter-circuitbreaker-resilience4j</artifactId>
</dependency>
<!-- @CircuitBreaker 要生效就必须依赖 AOP，进行切面织入 -->
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-aop</artifactId>
</dependency>
```

2）`user-client/src/main/resources/application.yml` 打开开关并配置熔断器参数：

```yaml
spring:
  cloud:
    openfeign:
      circuitbreaker:
        enabled: true      # 打开此开关，feign 客户端的方法才会被 circuitbreaker 包裹
                           # 注意：讲义里写的是 enable，实测 Spring 不识别，必须写 enabled

resilience4j:
  circuitbreaker:
    configs:
      default:
        sliding-window-type: COUNT_BASED
        sliding-window-size: 10
        minimum-number-of-calls: 5            # 统计失败率前的最小请求数
        failure-rate-threshold: 50            # 失败率的阈值
        slow-call-duration-threshold: 2s      # 慢调用的时间界限
        slow-call-rate-threshold: 50          # 慢调用比例阈值
        wait-duration-in-open-state: 10s      # open 进入多久后进入 half_open
        permitted-number-of-calls-in-half-open-state: 3   # half_open 允许的试探请求数
        record-exceptions:
          - feign.FeignException
          - java.lang.Exception
        ignore-exceptions:
          - java.lang.IllegalArgumentException
    instances:
      messageClient:
        base-config: default
        failure-rate-threshold: 60
```

3）service 层面的熔断降级：`UserServiceImpl`

```java
@Service
public class UserServiceImpl implements UserService {

    @Autowired
    private FeignMessageController messageController;   // 引入 Feign 接口依赖对象

    @CircuitBreaker(name = "messageClient", fallbackMethod = "sendFallback")
    @Override
    public String regist() {
        return "User regist success -service :" + messageController.send();
    }

    public String sendFallback(Exception e) {   // 与原方法同返回值，参数最后追加 Exception
        return "熔断降级：调用失败===" + e.getMessage();
    }
}
```

4）Feign 层面的熔断降级：`MessageClientFallbackFactory`

```java
@Component
public class MessageClientFallbackFactory implements FallbackFactory<FeignMessageController> {

    @Override
    public FeignMessageController create(Throwable cause) {
        return new FeignMessageController() {   // 匿名内部类
            @Override
            public String send() {
                return "Feign降级兜底==========" + cause.getMessage();
            }
        };
    }
}
```

并在 Feign 接口的注解里关联：`@FeignClient(name = "message-client", fallbackFactory = MessageClientFallbackFactory.class)`。

### 5.3 实测结果

| 步骤 | 操作 | 实际返回 | 状态 |
|---|---|---|---|
| 1 | 正常访问 `GET http://localhost:8082/user/regist` | `User regist success -service :send a message successfully !!!!` | CLOSED |
| 2 | 停止 message-client，连续访问 `/user/regist` | 前 4 次约 1 秒后返回 `User regist success -service :Feign降级兜底==========TimeLimiter 'FeignMessageControllersend' recorded a timeout exception.` | 失败累计中 |
| 3 | 第 5 次起继续访问 | 约 15 毫秒返回 `User regist success -service :Feign降级兜底==========CircuitBreaker 'FeignMessageControllersend' is OPEN and does not permit further calls` | OPEN（快速失败） |
| 4 | 等 10 秒后再访问 | 进入 `HALF_OPEN` 放行试探请求；生产服务还没起来时试探超时，再次回到 `OPEN` | HALF_OPEN → OPEN |
| 5 | 重新启动 message-client，继续访问 | 先返回 503 兜底（注册表/负载均衡缓存还没刷新），随后恢复 `User regist success -service :send a message successfully !!!!` | HALF_OPEN → CLOSED |

截图：`docs/screenshots/user-regist-ok.png`（正常）、`user-regist-fallback.png`（超时降级）、`user-regist-open.png`（熔断 OPEN）。

> 说明：Feign 方法开头的 `Feign降级兜底==========` 来自回调的 `MessageClientFallbackFactory`；
> 因为它在 Feign 层已经把异常“接住”并返回了托底字符串，所以 service 层的 `@CircuitBreaker` 把它当成一次正常返回，
> `sendFallback`（`熔断降级：调用失败===`）这次的演示里没有触发——这正对应课件里说的「两种降级方式可以同时存在，通常保证一种作为主要的降级入口」。
> 当生产服务恢复了但注册表还没刷新时，返回的是带 `Load balancer does not contain an instance for the service message-client` 的兜底串。

### 5.4 演示步骤

1. 双击 `start-all.bat`，等 1–2 分钟，四个端口就绪（8761 / 8081 / 8082 / 8080）；
2. 浏览器打开 <http://localhost:8761/>，弹出登录框时输入 **admin / 123456**，看到 `MESSAGE-CLIENT`、`USER-CLIENT`、`CONSUMER-FEIGN` 均为 UP；
3. 打开 <http://localhost:8082/user/regist>，看到 `…send a message successfully !!!!`；
4. 结束 message-client（任务管理器结束对应 java，或命令行 `taskkill`），反复刷新 `/user/regist`：
   到 `Feign降级兜底…TimeLimiter…` 和 `…CircuitBreaker … is OPEN…` 截图；
5. 等 10 秒后再访问，看到 `HALF_OPEN` 试探；
6. 重新 `start-all.bat`（会补起 message-client），等注册表刷新后再访问，恢复成功。

## 六、启动方式

方式一（脚本，推荐）：

```
双击 start-all.bat      # 检查 jar（缺则自动 mvn package）→ 依次启动 eureka-server(8761) → config-server(8001，默认 native)
                        #   → message-client(8081) → 等 CONFIG-SERVER、MESSAGE-CLIENT 在 Eureka 注册成功
                        #   → user-client(8082) → feign-demo(8080)
start-all.bat -ConfigProfile git   # config-server 改用远程 git 仓库配置（默认 native 本地配置）
双击 stop-all.bat       # 停止以上五个服务（按 jar 名精确匹配，不误伤其它 java 进程）
```

方式二（IDEA / 命令行）：

```
mvn -DskipTests clean package
java -jar eureka-server/target/eureka-server-1.0.0.jar
java -jar config-server/target/config-server-1.0.0.jar                              # 默认 native 本地配置
java -jar config-server/target/config-server-1.0.0.jar --spring.profiles.active=git  # 改为远程 git 配置（二选一）
java -jar message-client/target/message-client-1.0.0.jar
java -jar user-client/target/user-client-1.0.0.jar
java -jar feign-demo/target/feign-demo-1.0.0.jar
```

注意：先起 eureka-server，再起 message-client，最后起 user-client / feign-demo；后两者都从 Eureka 按服务名找 message-client，
生产服务还没注册时直接调用会走降级兜底（feign-demo 直接报错 500）。

## 七、协作流程（GitHub）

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
| 启动报 `MalformedInputException: Input length = 1`（解析 application.yml 时） | IDEA 工程编码是 GBK，构建时按 GBK 把 `application.yml` 的 UTF-8 中文注释复制进 `target/classes`，Spring 用 UTF-8 读就报错 | 各模块 `application.yml` 注释已改为纯 ASCII；同时把 IDEA 的 File → Settings → Editor → File Encodings → Project Encoding 设为 UTF-8，再 Build → Rebuild Project |

分支约定：

- `main`：可运行的主干
- `feature/eureka-server`：注册中心模块
- `feature/feign-demo`：基础 Feign 调用演示
- `feature/message-user-client`：生产服务 + 消费服务 + 熔断降级（本次合入 main）

## 八、目录结构

```
share-cloud/
├── pom.xml                     父工程（eureka-server / message-client / user-client / feign-demo / config-server）
├── eureka-server/              注册中心（8761，账号 admin / 123456）
├── config-server/              1217 配置中心（8001）
│   └── src/main/
│       ├── java/com/yht/config/ConfigServerApplication.java（@EnableConfigServer + @EnableDiscoveryClient）
│       └── resources/
│           ├── application.yml            公共配置（端口、Eureka、Actuator）
│           ├── application-native.yml     本地配置：classpath:/properties/
│           ├── application-git.yml        远程配置：github.com/yht885654-cmyk/share-cloud-config
│           └── properties/config-server-{dev,test,pro}.yml   student.name = dev / test / pro
├── message-client/             生产服务（8081）
│   └── src/main/java/com/yht/message/
│       ├── MessageClientApplication.java
│       └── controller/MessageController.java（/message/send）、ProducerController.java（/producerget，兼容 feign-demo）
├── user-client/                消费服务（8082）：Eureka 客户端 + Feign + Resilience4j
│   └── src/main/java/com/yht/user/
│       ├── UserClientApplication.java
│       ├── controller/UserController.java        /user/regist
│       ├── service/UserService.java、service/impl/UserServiceImpl.java（@CircuitBreaker）
│       ├── feign/FeignMessageController.java      @FeignClient(name = "message-client", fallbackFactory = …)
│       └── component/MessageClientFallbackFactory.java
├── feign-demo/                 1214 课 7.2 结合 Eureka 的 Feign 演示（8080，按服务名 message-client 调用）
├── docs/                       说明文档与运行截图（eureka-8761、feign-consumerget、user-regist-ok/fallback/open、1217-*）
├── start-all.bat / stop-all.bat（+ .ps1）
├── sync.bat / sync.ps1 / sync-hidden.vbs   三方自动同步
└── README.md
```

## 九、三方同步（本地 / GitHub / Copilot 应用）

- 本地 `E:\deepseek\share-cloud` 是唯一工作目录；`C:\Users\asus\.copilot\repos\share-cloud` 是指向它的目录联接（Junction），在 Copilot 应用里改文件 = 改这里。
- 计划任务 `share-cloud-sync` 每 5 分钟执行一次，动作是 `wscript.exe sync-hidden.vbs`（隐藏运行，不弹窗）→ `sync.bat` → `sync.ps1`：先 `git pull --rebase --autostash`，有改动就提交，再 `git push`。
- 代理（127.0.0.1:7890）没开时脚本自动改用直连；GitHub 不通时约 15 秒超时失败并记一条日志，下一轮（或网络恢复后）自动补同步。
- 手动同步：双击 `sync.bat`，或 `schtasks /Run /TN share-cloud-sync`；查看日志 `logs\sync.log`。
- 详细说明见 `docs\同步说明.md`。

## 十、Actuator 健康检查与监控端点

四个模块都引入了 `spring-boot-starter-actuator`，在 `application.yml` 里按模块暴露需要的端点（`health,info,metrics`，消费服务多一个 `circuitbreakers`），并在 `info.app` 下写了模块名、端口、说明，所以 `/actuator/info` 不再是 `{}`：

| 模块 | 端口 | 可用端点（基地址 `http://localhost:<端口>`） |
| --- | --- | --- |
| eureka-server | 8761 | `/actuator/health`、`/actuator/info` |
| message-client | 8081 | `/actuator/health`、`/actuator/info`、`/actuator/metrics` |
| user-client | 8082 | `/actuator/health`、`/actuator/info`、`/actuator/metrics`、**`/actuator/circuitbreakers`** |
| feign-demo | 8080 | `/actuator/health`、`/actuator/info`、`/actuator/metrics` |

示例（实测 200）：

```
GET http://localhost:8082/actuator/info
{"app":{"name":"user-client","port":8082,"description":"Consumer service (OpenFeign + Resilience4j circuit breaker)"}}

GET http://localhost:8082/actuator/health
{"status":"UP", ...}

GET http://localhost:8082/actuator/circuitbreakers
{"circuitBreakers":{"FeignMessageControllersend":{"state":"CLOSED",...},"messageClient":{"state":"CLOSED",...}}}
```

说明：

- 之前访问 `/actuator/info` 返回 404（Whitelabel Error Page），是因为工程里还没有引 actuator 依赖，这几个端点根本不存在；加上依赖并暴露后即可访问。
- 为什么 `/actuator/info` 默认可能是空对象 `{}`：Spring Boot 3 里 `info.*` 需要 `management.info.env.enabled: true` 才会出现在端点里，本工程已经打开并配置了下表内容。
- 消费服务（8082）额外打开了 `management.health.circuitbreakers.enabled: true`，所以 `/actuator/health` 里会带 `circuitBreakers` 组件，`/actuator/circuitbreakers` 还能看到两个熔断器 `FeignMessageControllersend`（Feign 层）和 `messageClient`（service 层）各自的状态/失败率/调用次数——演示熔断时可以让同学顺手刷新这个端点，直观看到 `CLOSED → OPEN → HALF_OPEN`。
- 引入 actuator 后，Eureka 控制台里每个实例的 `statusPageUrl` 会指向 `/actuator/info`，`healthCheckUrl` 指向 `/actuator/health`，Eureka 页面上的实例链接点进去不再是 404。
- 新加的依赖需要 Maven 重新拉取：执行 `mvn clean package -DskipTests`（或 IDEA 里点 Maven 的 Reload + Rebuild）后重启四个服务；不要不重新编译就直接 Run。
- 1217 起 `eureka-server` 加了 HTTP Basic 登录，所以它的 `/actuator/health`、`/actuator/info` 也要带账号：`curl -u admin:123456 http://localhost:8761/actuator/health`（不带账号是 401）；其它三个模块的 actuator 端点不受影响。

## 十一、1217 作业：组长部分（eureka-server）与组员接入

本次作业「在上次作业基础上添加 config 配置」的分工是：成员 A 做本地配置 config-server（native）、成员 B 做远程配置 config-server（git），**eureka-server 仍由组长配置**，其它组员作为配置客户端连接。

**本仓库这次只做组长部分**（A/B 的 config-server 不在本仓库）：

1. `eureka-server` 加 `spring-boot-starter-security` + `EurekaSecurityConfig`（`/eureka/**` 关 CSRF，其余请求 HTTP Basic），账号 **admin / 123456**；
2. `message-client`、`user-client`、`feign-demo` 的 `defaultZone` 改为 `http://admin:123456@localhost:8761/eureka/`；
3. `start-all.ps1` 等 `MESSAGE-CLIENT` 注册时带 Basic 认证头。

实测（本机 jar 跑）：未登录 `8761/`、`8761/eureka/apps`、`8761/actuator/health` 都是 401；带 `admin:123456` 都是 200；注册表里 `MESSAGE-CLIENT`、`USER-CLIENT`、`CONSUMER-FEIGN` 全部 UP；三个业务接口照常 200。

组员怎么接（config-server 注册到组长 eureka、客户端用服务名发现 config-server、本地/远程两版 yaml 模板、联调步骤），见
**[docs/1217-组长交付-eureka-server接入说明.md](docs/1217-组长交付-eureka-server接入说明.md)**。

## 十二、1217 配置中心：config-server（本地 / 远程）+ 配置客户端

按 1217 课 9.1～9.4 在本仓库把配置中心补齐（`config-server` 模块 + `user-client` 作为配置客户端）。

### 12.1 config-server（8001）

- `spring.profiles.active=native`（默认）：从**本地** `classpath:/properties/` 读配置——`config-server-dev.yml` / `config-server-test.yml` / `config-server-pro.yml`（`student.name` 分别为 `dev` / `test` / `pro`）。
- `spring.profiles.active=git`：从**远程 git 仓库**读配置：
  `https://github.com/yht885654-cmyk/share-cloud-config.git`（分支 `main`，文件同上三份）。
  > 本机校园网直连 GitHub 会超时、JGit 走 https 代理又会 SSL 握手失败，所以 `application-git.yml` 里的 `uri` 写的是 gh-proxy 镜像
  > `https://gh-proxy.com/https://github.com/yht885654-cmyk/share-cloud-config.git`（指向同一个 GitHub 仓库，无需代理、可直接 git clone）；能直连 GitHub 的机器把 `uri` 换回上面原地址即可。
- `@EnableConfigServer` + `@EnableDiscoveryClient`：config-server 自己也注册到 Eureka（`CONFIG-SERVER 10.249.138.212:8001`），供客户端按服务名发现。
- 配置查询接口：`GET http://localhost:8001/config-server/pro` → 返回 `student.name=pro`。

### 12.2 配置客户端：user-client（8082）

- `pom.xml` 加 `spring-cloud-config-client`；
- `application.yml`：

```yaml
spring:
  config:
    import: "optional:configserver:"
  cloud:
    config:
      profile: pro
      name: config-server
      discovery:
        enabled: true
        service-id: config-server
```

- `UserController` 增加 `@Value("${student.name:未配置}") private String name;` 和 `GET /user/testconfig` → `config server: student=pro`。
- 说明：`optional:` 表示配置中心暂时不可用时应用仍能启动（此时拿到默认值）；`discovery.service-id: config-server` 对应 9.3 单节点故障的解决思路——**不写死 `http://localhost:8001`**，由 Eureka 把服务名解析成实际地址。

### 12.3 实测（本机 2026-12-18 实跑）

| 场景 | 请求 | 结果 |
|---|---|---|
| native 本地配置 | `GET :8001/config-server/pro` | 200，`propertySources[0].name = classpath:/properties/config-server-pro.yml`，`student.name = pro` |
| native 下配置客户端 | `GET :8082/user/testconfig` | 200，`config server: student=pro` |
| 客户端如何找到配置中心 | user-client 启动日志 | `Fetching config from server at : http://10.249.138.212:8001/`（来自 Eureka 服务名 `CONFIG-SERVER`，不是写死地址） |
| git 远程配置 | config-server 以 `--spring.profiles.active=git` 启动后 `GET :8001/config-server/pro` | 200，`version = 6520398…`（git commit id），`propertySources[0].name = https://github.com/yht885654-cmyk/share-cloud-config.git/config-server-pro.yml`，`student.name = pro` |
| git 下重启配置客户端 | `GET :8082/user/testconfig` | 200，`config server: student=pro`，日志 `Located environment: name=config-server, profiles=[pro], version=6520398…` |
| 其它接口回归 | `:8081/message/send`、`:8082/user/regist`、`:8080/consumerget` | 全部 200，返回与之前一致 |
| Eureka 注册表 | `GET :8761/eureka/apps`（admin:123456） | `CONFIG-SERVER :8001`、`MESSAGE-CLIENT :8081`、`USER-CLIENT :8082`、`CONSUMER-FEIGN :8080` 均 UP |

运行截图：`docs/screenshots/1217-user-testconfig.png`、`docs/screenshots/1217-config-server-git-json.png`、`docs/screenshots/1217-eureka-with-config-server.png`。

### 12.4 演示步骤

1. 跑**本地配置**：双击 `start-all.bat`（或 `start-all.bat -ConfigProfile native`），浏览器看 `http://localhost:8082/user/testconfig` → `config server: student=pro`；
   看 `http://localhost:8001/config-server/pro` → `propertySources` 来源是 `classpath:/properties/config-server-pro.yml`。
2. 跑**远程配置**：`start-all.bat -ConfigProfile git`（等价于 `java -jar config-server-1.0.0.jar --spring.profiles.active=git`，再重启 user-client），
   看 `http://localhost:8001/config-server/pro` → 来源变成 `https://github.com/yht885654-cmyk/share-cloud-config.git/config-server-pro.yml` 且带 git `version`；`http://localhost:8082/user/testconfig` 仍返回 `student=pro`。
3. 想换环境：把 `user-client` 的 `spring.cloud.config.profile` 改成 `dev`/`test`（改完重启 user-client），`/user/testconfig` 会变成 `dev` / `test`；需要同时有对应的 `config-server-dev.yml` / `config-server-test.yml`（本仓库和远程仓库都已备好）。
4. 单节点故障思路验证：`config-server` 注册到 Eureka 后，把配置中心地址在客户端里只保留 `service-id`（本仓库写法）；`config-server` 重新注册/换 IP，客户端靠 Eureka 拿到新地址，不需要改配置。

常见问题：

- **git 模式拉不到配置**：确认 `https://github.com/yht885654-cmyk/share-cloud-config` 可访问（本机访问 GitHub 不稳定时可挂代理，或临时切回 native）；首次请求会 clone 到本机临时目录，稍等几秒再访问。
- **改了配置没生效**：配置客户端只在启动时拉取一次；重启客户端，或者按 1218 课用 `POST :8082/actuator/refresh`（单个客户端）/ `POST :8001/actuator/busrefresh`（全部客户端，需要 RabbitMQ）刷新，详见第十三节。
- **config-server 起不来**：检查 8001 端口是否被占用、Eureka 是否已起（`eureka-server` 先启动，因为 config-server 注册需要它）。
- **改了远程配置**：直接改 `share-cloud-config` 仓库里的 `config-server-pro.yml` 并提交，重新访问 `:8001/config-server/pro` 即可看到新值（git 模式按 commit 取最新）。

## 十三、1218 动态刷新与 Spring Cloud Bus（9.5 / 9.6 / 9.7）

1218 课三个知识点：9.5 **单客户端动态刷新**（`@RefreshScope` + `POST /actuator/refresh`）→ 9.6 用 **Spring Cloud Bus** 一次通知所有客户端（`/actuator/busrefresh`，消息总线 RabbitMQ）→ 9.7 **单一职责**：把 Bus 放到配置中心 `config-server` 上，客户端只保留 `actuator` + `bus-amqp` 并订阅总线；以后只对 config-server 发一次 `POST http://localhost:8001/actuator/busrefresh`，所有配置客户端都会刷新。

### 13.1 改动清单

| 模块 | 改动 |
|---|---|
| user-client | `pom.xml` 加 `spring-cloud-starter-bus-amqp`；`UserController` 加 `@RefreshScope`；`application.yml` 加 `spring.cloud.bus.trace.enabled: true`、`spring.rabbitmq`（localhost:5672，guest/guest，virtual-host `/`）；`management.endpoints.web.exposure.include: "*"`（开放 `/actuator/refresh`、`/actuator/busrefresh` 等） |
| message-client | `pom.xml` 加 `spring-cloud-config-client` + `spring-cloud-starter-bus-amqp`；`application.yml` 同 user-client 的配置客户端写法（`spring.config.import: "optional:configserver:"`、`name: config-server`、`profile: pro`、`discovery.enabled: true`、`service-id: config-server`）+ bus / rabbitmq；`MessageController` 加 `@RefreshScope`、`@Value("${student.name:未配置}")`，新增 `GET /message/testconfig` → `config server: student=xx`（保留 `/message/send`） |
| config-server | `pom.xml` 加 `spring-cloud-starter-bus-amqp`（Bus 挂在配置中心，9.7）；`application.yml` 加 `spring.cloud.bus.trace.enabled: true`、`spring.rabbitmq`；`management` 暴露 `*`；`application-git.yml` 的 git uri 走 gh-proxy 镜像（见 12.1） |
| eureka-server | `eureka.server.use-read-only-response-cache: false`、`response-cache-update-interval-ms: 1000`：关掉默认 30 秒的只读响应缓存，让刚注册的 `CONFIG-SERVER` 立即能被配置客户端发现（否则客户端会报 `No instances found of configserver (config-server)` 并回退到 `http://localhost:8888`，拿到默认值「未配置」） |
| 启动脚本 | `start-all.ps1` 第 0 步：检测 5672，没起就自动 `E:\RabbitMQ\start-rabbitmq.bat`；`message-client` 启动前也等 `CONFIG-SERVER` 在 Eureka 变为 UP；`start-all.bat` 修复为把参数（如 `-ConfigProfile git`）透传给 ps1；注释更新 1218 |
| 本机 RabbitMQ | `E:\RabbitMQ\etc\rabbitmq.conf` 末尾加 `deprecated_features.permit.queue_master_locator = true`（见 13.4） |

`application.yml` 关键片段（user-client / message-client 相同）：

```yaml
spring:
  config:
    import: "optional:configserver:"
  cloud:
    config:
      profile: pro
      name: config-server
      discovery:
        enabled: true
        service-id: config-server
    bus:
      trace:
        enabled: true
  rabbitmq:
    host: localhost
    port: 5672
    username: guest
    password: guest
    virtual-host: /
management:
  endpoints:
    web:
      exposure:
        include: "*"
```

### 13.2 实测（本机 2026-12-18，`start-all.bat -ConfigProfile git`）

基线（远程配置 `student.name=pro-refresh`，git commit `94acff9`）：两个客户端启动日志都拿到 `Located environment: name=config-server, profiles=[pro]`，`/user/testconfig` 与 `/message/testconfig` 都返回 `config server: student=pro-refresh`；其它接口 `/message/send`、`/user/regist`、`/consumerget` 照常 200；Eureka 注册表 `CONFIG-SERVER 8001`、`MESSAGE-CLIENT 8081`、`USER-CLIENT 8082`、`CONSUMER-FEIGN 8080` 全 UP。

9.5 单客户端动态刷新（只刷 user-client）：

| 步骤 | 操作 | user-client `/user/testconfig` | message-client `/message/testconfig` |
|---|---|---|---|
| 1 | 改远程配置 `student.name: pro-single-refresh` 并 push（commit `382f674`），`GET :8001/config-server/pro` 已是新值 | `pro-refresh`（未刷） | `pro-refresh`（未刷） |
| 2 | `POST http://localhost:8082/actuator/refresh`（`Content-Type: application/json`，body `{}`）→ **200**，返回变更键 `["config.client.version","student.name"]` | `config server: student=pro-single-refresh` | `config server: student=pro-refresh`（**没变**，说明只刷了一个客户端） |

9.7 Bus 广播刷新（一次 busrefresh 刷新全部客户端）：

| 步骤 | 操作 | user-client | message-client |
|---|---|---|---|
| 1 | 改远程配置 `student.name: pro-bus-refresh` 并 push（commit `9ec4089`），`GET :8001/config-server/pro` 已是新值 | `pro-single-refresh`（旧） | `pro-refresh`（旧） |
| 2 | `POST http://localhost:8001/actuator/busrefresh`（JSON，body `{}`）→ **204** | `config server: student=pro-bus-refresh` | `config server: student=pro-bus-refresh` |
| 3 | 恢复 `student.name: pro` 并 push（commit `2d56d27`），再 `POST :8001/actuator/busrefresh` → **204** | `config server: student=pro` | `config server: student=pro` |

> 两个客户端都要用 `Content-Type: application/json`、body `{}` 去 POST；不带 JSON 会返回 **415**（Spring Boot 3 的 actuator 写操作按 JSON 处理）。

### 13.3 演示步骤

1. 先保证 RabbitMQ 可用：`start-all.ps1` 会自动拉起本机 `E:\RabbitMQ`（或手动 `E:\RabbitMQ\start-rabbitmq.bat`，管理台 http://127.0.0.1:15672 guest/guest，能看到 `springCloudBus` 交换机和两个 `springCloudBus.anonymous.*` 队列）。
2. `start-all.bat -ConfigProfile git` 启动全部服务（eureka-server → config-server → message-client → user-client → feign-demo；首次走远程仓库，等 30~60 秒）。
3. 浏览器开 `http://localhost:8082/user/testconfig`、`http://localhost:8081/message/testconfig`，记下当前 `student=xx`。
4. 改 `share-cloud-config` 仓库的 `config-server-pro.yml` 里的 `student.name` 并 push（或在本机仓库 commit 后 `git push`）。
5. **单客户端刷新**：用 Postman 向 `http://localhost:8082/actuator/refresh` 发 `POST`（Headers: `Content-Type: application/json`，Body raw JSON `{}`）→ 200；再刷两个 testconfig，只有 user-client 变了。
6. **广播刷新**：Postman 向 `http://localhost:8001/actuator/busrefresh` 发 `POST`（JSON `{}`）→ 204；再刷两个 testconfig，两个都变了。

### 13.4 踩坑与修复记录

1. **RabbitMQ 4.4 拒绝旧参数 `queue_master_locator`（最关键）**：config-server 一启动就报 `Failed to declare queue: springCloudBus.anonymous.xxx`、`NOT_FOUND - no queue 'springCloudBus.anonymous.xxx'`、`Connection reset`。看 RabbitMQ 日志 `E:\RabbitMQ\data\log\rabbit@*.log` 才知道真正原因是：`Deprecated features: queue_master_locator ... By default, this feature is not permitted anymore` → `operation queue.declare caused a connection exception internal_error`。Spring AMQP 3.1.5 / amqp-client 5.21.0 声明匿名队列时带了已弃用的 `x-queue-master-locator`，RabbitMQ 4.4 默认不允许。修复：`E:\RabbitMQ\etc\rabbitmq.conf` 加一行 `deprecated_features.permit.queue_master_locator = true`，重启 RabbitMQ（`stop-rabbitmq.bat` → `start-rabbitmq.bat`）后，config-server 日志出现 `declaring queue for inbound: springCloudBus.anonymous.xxx, bound to: springCloudBus`，不再报错，`/actuator/busrefresh` 返回 204。
2. **配置客户端启动时找不到 config-server（`No instances found of configserver (config-server)` → 回退 `http://localhost:8888` → 「未配置」）**：Eureka server 默认有 30 秒只读响应缓存。已在 `eureka-server` 关闭 `use-read-only-response-cache` 并 1 秒刷新缓存，客户端启动即可通过 `CONFIG-SERVER` 服务名发现并拉到配置（11:31 起两次启动日志都显示 `Fetching config from server at : http://10.249.138.212:8001/`）。
3. **本机访问 GitHub**：直连 github 超时；给 JGit 配 `spring.cloud.config.server.git.proxy.https` 后报 `SSL peer shut down incorrectly`。最终用 gh-proxy 镜像地址（同一个 GitHub 仓库）解决；远程库里新 commit 推上去后 `GET :8001/config-server/pro` 能直接看到新 `version` 与新 `student.name`。
4. **`/actuator/refresh` 返回 415**：POST 需带 `Content-Type: application/json` 与 JSON body（`{}`）。
5. **构建时 jar 被占用**：服务正在跑时 `mvn package` 会因 jar 文件被锁报错，先 `stop-all.bat` 再构建；构建完再 `start-all.bat`。
6. **`start-all.bat` 不传参**：原 bat 直接调 `powershell -File start-all.ps1` 没带 `%*`，`-ConfigProfile git` 传不进去；已改成透传。
7. **PowerShell 脚本编码**：`start-all.ps1`、`start-all.bat` 等含中文的脚本要 UTF-8（ps1 带 BOM、bat 不带 BOM + chcp 65001 + CRLF）；编辑工具改完记得补回 ps1 的 BOM。
8. 1218 动态刷新演示结束后已把远程仓库 `config-server-pro.yml` 恢复为 `student.name: pro`。

证据：`docs/screenshots/1218-动态刷新与Bus-运行证据.png`（9.5 与 9.7 的真实请求与返回汇总）；跟课笔记见 `docs/1218-动态刷新与Bus总线-跟课笔记.md`。
