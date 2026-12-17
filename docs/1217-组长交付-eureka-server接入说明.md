# 1217 作业 · 组长交付：Eureka 注册中心（含安全认证）与组员接入说明

本次作业：**在上次作业基础上添加 config 配置**。
按老师的分工，本仓库负责**组长部分**——eureka-server（注册中心）；成员 A 的本地 config-server、成员 B 的远程 config-server 不在本仓库内实现，由组员各自完成并**注册到本注册中心**。

## 一、分工与边界

| 角色 | 负责内容 | 是否在本仓库 |
|---|---|---|
| 组长（本仓库） | eureka-server 注册中心（8761，带登录认证）；上一份作业的工程/注册中心继续可用 | 是 |
| 组员 A | 本地配置 config-server（native，配置文件放 `classpath:/properties/`） | 否（组员各自仓库） |
| 组员 B | 远程配置 config-server（git 仓库，gitee/github） | 否（组员各自仓库） |
| 其它组员 | 作为配置客户端连接 config-server（通过注册中心按服务名发现） | 否 |

## 二、本次组长改动（在 1215/1216 作业基础上）

1. `eureka-server` 增加 `spring-boot-starter-security`，新增 `config/EurekaSecurityConfig.java`：
   - `/eureka/**` 关闭 CSRF（Eureka 客户端注册/续约是 POST/PUT/DELETE，不带 CSRF token）；
   - 其余所有请求（控制台页面、`/actuator/**`）需要登录，启用 HTTP Basic；
   - 账号密码写在 `eureka-server/src/main/resources/application.yml` 的 `spring.security.user`：**admin / 123456**。
2. 三个客户端模块的注册地址改为带账号密码：
   `defaultZone: http://admin:123456@localhost:8761/eureka/`
   （`message-client`、`user-client`、`feign-demo` 都已改）。
3. `start-all.ps1` 在轮询 Eureka 注册表（等 `MESSAGE-CLIENT` 注册）时加上 Basic 认证头，否则会一直 401 等超时。
4. 重新 `mvn clean package` 并实测（见第五节）。

`eureka-server/src/main/resources/application.yml` 关键片段：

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
    register-with-eureka: false
    fetch-registry: false
    service-url:
      defaultZone: http://localhost:8761/eureka/
  server:
    enable-self-preservation: false
    eviction-interval-timer-in-ms: 5000
```

`EurekaSecurityConfig.java`：

```java
@Configuration
@EnableWebSecurity
public class EurekaSecurityConfig {

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        http.csrf(csrf -> csrf.ignoringRequestMatchers("/eureka/**"))
                .authorizeHttpRequests(auth -> auth.anyRequest().authenticated())
                .httpBasic(Customizer.withDefaults());
        return http.build();
    }
}
```

## 三、组员接入信息（发给组员）

| 项 | 值 |
|---|---|
| 注册中心控制台 | http://10.249.138.212:8761/ （本机用 http://localhost:8761/） |
| 控制台登录账号 | admin / 123456（浏览器会弹 HTTP Basic 登录框） |
| 客户端注册地址 defaultZone | `http://admin:123456@10.249.138.212:8761/eureka/` |
| 本机 WLAN IP | 10.249.138.212（以实际 `ipconfig` 为准） |
| 端口 | 8761（已在本机防火墙添加入站规则；如组员连不上先查是不是换了 WiFi 导致 IP 变了） |

> 注意：注册地址里把 `localhost` 换成本机（组长）的局域网 IP，账号密码保留 `admin:123456`。

## 四、config-server（成员 A / B）注册到组长的 eureka

“单节点故障”这节课的解决思路：**配置客户端不要写死 config-server 的 IP:端口，而是让 config-server 也注册到 Eureka，客户端通过服务名 `config-server` 发现它**。

### 4.1 config-server 端（A 本地版为例；B 只是把 native 换成 git）

pom 依赖：`spring-cloud-config-server`、`spring-cloud-starter-netflix-eureka-client`、`spring-boot-starter-web`（或 `spring-boot-starter-web` 已有）。
启动类：`@EnableConfigServer` + `@EnableDiscoveryClient`。

```yaml
server:
  port: 8001

spring:
  application:
    name: config-server
  profiles:
    active: native                 # 本地版：从 classpath:/properties/ 读取
  cloud:
    config:
      server:
        native:
          searchLocations: classpath:/properties/
          # 配置文件命名：<name>-<profile>.yml，例如 config-server-pro.yml

eureka:
  client:
    service-url:
      defaultZone: http://admin:123456@10.249.138.212:8761/eureka/   # 组长的注册中心
    fetch-registry: true
    register-with-eureka: true
  instance:
    prefer-ip-address: true
    instance-id: ${spring.cloud.client.ip-address}:${server.port}
```

成员 B 的远程版：把 `profiles.active: native` 和 `native.searchLocations` 换成 git 配置（保持 Eureka 配置不变）：

```yaml
spring:
  cloud:
    config:
      server:
        git:
          uri: https://gitee.com/<你的账号>/<配置仓库>.git
          search-paths: <仓库名>        # 可选：仓库内的子目录
          default-label: master         # 分支名：gitee 默认 master，github 常用 main
```

启动后，注册中心控制台（http://localhost:8761/ ，admin / 123456）里应出现 `CONFIG-SERVER` 为 UP。
自测配置服务端：`GET http://localhost:8001/config-server/pro`（或 `http://localhost:8001/config/pro`，取决于配置文件前缀）能返回 YAML 内容。

### 4.2 配置客户端（其它组员，含 8082 用户服务等）

pom 依赖：`spring-cloud-config-client`、`spring-cloud-starter-netflix-eureka-client`、`spring-boot-starter-web`。

```yaml
server:
  port: 8002

spring:
  application:
    name: user-client
  cloud:
    config:
      profile: pro                 # 对应 config-server-pro.yml 里的 pro
      name: config-server          # 配置文件名前缀（课件 9.3 起改成了 config-server-*）
      discovery:
        service-id: config-server  # 到 Eureka 按服务名找 config-server
        enabled: true
  config:
    import: "optional:configserver:"   # 不写死 http://localhost:8001

eureka:
  client:
    service-url:
      defaultZone: http://admin:123456@10.249.138.212:8761/eureka/
```

读取配置的例子（课件里的写法）：

```java
@RestController
@RequestMapping("/user")
public class UserController {
    @Value("${student.name}")
    String name;

    @GetMapping("/testconfig")
    public String test() {
        return "config server: student=" + name;
    }
}
```

访问 `http://localhost:8002/user/testconfig`，看到 `config server: student=pro` 就说明整条链路通了：
**客户端 → Eureka 找到 config-server → config-server 返回配置（本地 properties 或远程 git 仓库）**。

> 小提示：课件 9.1 用 `config-dev.yml / config-test.yml / config-pro.yml`（`spring.cloud.config.name: config`），9.3 改成 `config-server-dev.yml / config-server-pro.yml / config-server-test.yml`（`name: config-server`）。两边**前缀保持一致即可**：`name` + `profile` 正好对上文件名 `<name>-<profile>.yml`。

## 五、实测结果（2026-12-17 晚，本机 jar 启动）

| 检查项 | 结果 |
|---|---|
| 未登录访问 `http://localhost:8761/` | 401（要求登录） |
| 未登录访问 `http://localhost:8761/eureka/apps` | 401 |
| 未登录访问 `http://localhost:8761/actuator/health` | 401 |
| 带 admin:123456 访问 `http://localhost:8761/` | 200（控制台页面） |
| 带 admin:123456 访问 `http://localhost:8761/eureka/apps` | 200 |
| 带 admin:123456 访问 `http://localhost:8761/actuator/health` | 200 `status=UP` |
| 注册表里的实例 | MESSAGE-CLIENT `10.249.138.212:8081`、USER-CLIENT `10.249.138.212:8082`、CONSUMER-FEIGN `10.249.138.212:8080`，全部 UP |
| `http://localhost:8081/message/send` | 200 `send a message successfully !!!!` |
| `http://localhost:8082/user/regist` | 200 `User regist success -service :send a message successfully !!!!` |
| `http://localhost:8080/consumerget` | 200 `producer controller!!!` |

> 说明：加了 Security 后，`/eureka/**`（客户端注册/心跳）、控制台、`/actuator/**` 都走同一套 HTTP Basic；客户端只要在 `defaultZone` 里带上 `admin:123456@` 即可正常注册，无需改 Eureka 客户端代码。

## 六、给组员的联调步骤

1. 组长先起 `eureka-server`（8761）：浏览器打开 `http://<组长IP>:8761/`，输入 admin / 123456，能看到控制台。
2. 组员起自己的 config-server（8001）：它的控制台/注册日志里应显示注册到 `http://admin:123456@<组长IP>:8761/eureka/`；刷新组长控制台，出现 `CONFIG-SERVER` 为 UP。
3. 组员起配置客户端：访问 `/user/testconfig`，返回配置里的值（如 `student=pro`）。
4. 如果客户端起不来/拉不到配置：先确认 (a) config-server 是否在注册表里 UP；(b) 客户端 `spring.cloud.config.name`+`profile` 是否与文件名对得上；(c) 注册地址里 IP/账号密码是否写对（`admin:123456@`）。
