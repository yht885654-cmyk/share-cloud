package com.yht.config;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;
import org.springframework.cloud.config.server.EnableConfigServer;

/**
 * 配置中心服务端启动类（1217 课 9.x）。
 *
 * @EnableConfigServer   标识这是一个配置中心服务端，对外提供 /{application}/{profile} 等配置查询接口
 * @EnableDiscoveryClient 作为 Eureka 客户端注册到注册中心，供配置客户端按服务名发现（9.3 单节点故障方案）
 *
 * 两种配置来源，通过 spring.profiles.active 切换：
 *   native（默认）—— 读取 classpath:/properties/ 下的本地配置文件
 *   git            —— 读取远程 git 仓库中的配置文件
 */
@EnableConfigServer
@EnableDiscoveryClient
@SpringBootApplication
public class ConfigServerApplication {

    public static void main(String[] args) {
        SpringApplication.run(ConfigServerApplication.class, args);
        System.out.println("配置中心（config-server）已启动：http://localhost:8001");
    }
}
