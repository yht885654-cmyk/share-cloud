package com.yht.feign;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.openfeign.EnableFeignClients;

/**
 * 消费者（Feign 演示）启动类。
 *
 * <p>@EnableFeignClients(basePackages = "com.yht.feign") 指定 Feign 调用接口所在的包。</p>
 * <p>本模块演示「7.1 Feign 基本应用」：不配置注册中心，Feign 用 url 直连生产服务。</p>
 */
@SpringBootApplication
@EnableFeignClients(basePackages = "com.yht.feign")
public class FeignDemoApplication {

    public static void main(String[] args) {
        SpringApplication.run(FeignDemoApplication.class, args);
        System.out.println("消费者（Feign 演示）已启动：http://localhost:8080/consumerget");
    }
}
