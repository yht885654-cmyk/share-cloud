package com.yht.message.controller;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.context.config.annotation.RefreshScope;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 生产服务对外接口。
 *
 * 1218 课 9.5：@RefreshScope 让本 Controller 成为配置中心客户端——
 * 发出 POST /actuator/refresh（只刷自己）或 /actuator/busrefresh（总线广播刷新所有客户端）后，
 * 下一次访问 /message/testconfig 时会重新绑定 @Value("${student.name}")，无需重启。
 */
@RestController
@RequestMapping("/message")
@RefreshScope
public class MessageController {

    /** 来自 config-server 的 config-server-pro.yml（1217 9.2 / 9.3，由 Eureka 服务名发现） */
    @Value("${student.name:未配置}")
    private String name;

    /**
     * 供消费服务（user-client）通过 OpenFeign 远程调用的接口。
     */
    @GetMapping("/send")
    public String send() {
        return "send a message successfully !!!!";
    }

    /**
     * 1218 课 9.6 / 9.7 动态刷新演示：与 user-client 的 /user/testconfig 一起验证
     * 一次 /actuator/busrefresh 广播后，所有配置客户端都拿到新的 student.name。
     */
    @GetMapping("/testconfig")
    public String testconfig() {
        return "config server: student=" + name;
    }
}
