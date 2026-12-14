package com.yht.eureka;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.netflix.eureka.server.EnableEurekaServer;

/**
 * 注册中心服务端启动类。
 *
 * @EnableEurekaServer 开启 Eureka 服务端，启动后访问 http://localhost:8761 查看注册列表。
 */
@EnableEurekaServer
@SpringBootApplication
public class EurekaServerApplication {

    public static void main(String[] args) {
        SpringApplication.run(EurekaServerApplication.class, args);
        System.out.println("注册中心已启动：http://localhost:8761");
    }
}
