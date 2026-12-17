package com.yht.feign;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;
import org.springframework.cloud.openfeign.EnableFeignClients;

/**
 * 消费者（Feign 演示）启动类。
 *
 * <p>@EnableDiscoveryClient 开启服务发现（从 Eureka 拉取注册表）。</p>
 * <p>@EnableFeignClients(basePackages = "com.yht.feign") 指定 Feign 调用接口所在的包。</p>
 * <p>本模块对应 1214 课 7.2「结合 Eureka」：Feign 接口只写服务名 message-client，地址由 Eureka 解析。</p>
 */
@EnableDiscoveryClient
@SpringBootApplication
@EnableFeignClients(basePackages = "com.yht.feign")
public class FeignDemoApplication {

    public static void main(String[] args) {
        SpringApplication.run(FeignDemoApplication.class, args);
        System.out.println("消费者（Feign 演示）已启动：http://localhost:8080/consumerget");
    }
}
