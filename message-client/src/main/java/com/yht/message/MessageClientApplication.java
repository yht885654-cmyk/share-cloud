package com.yht.message;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;

/**
 * 生产服务（消息服务）启动类。
 * 既是 Eureka 客户端（把自己的服务名 message-client 注册到注册中心），
 * 又对外提供 /message/send 接口供消费服务远程调用。
 */
@EnableDiscoveryClient
@SpringBootApplication
public class MessageClientApplication {

    public static void main(String[] args) {
        SpringApplication.run(MessageClientApplication.class, args);
        System.out.println("生产服务（message-client）已启动：http://localhost:8081/message/send");
    }
}
