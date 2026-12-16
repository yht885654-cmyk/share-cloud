package com.yht.user;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;
import org.springframework.cloud.openfeign.EnableFeignClients;

/**
 * 消费服务（用户服务）启动类。
 *
 * @EnableDiscoveryClient 开启服务发现（从 Eureka 拉取注册表）
 * @EnableFeignClients    开启 Feign，扫描 com.yht.user.feign 包下的 @FeignClient 接口
 */
@EnableFeignClients(basePackages = "com.yht.user.feign")
@EnableDiscoveryClient
@SpringBootApplication
public class UserClientApplication {

    public static void main(String[] args) {
        SpringApplication.run(UserClientApplication.class, args);
        System.out.println("消费服务（user-client）已启动：http://localhost:8082/user/regist");
    }
}
