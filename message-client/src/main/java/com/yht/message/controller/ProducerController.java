package com.yht.message.controller;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 兼容 1214 课 7.1 基础 Feign 演示（feign-demo 模块）所调用的 /producerget 接口。
 * 1215 课消息服务的主接口在 MessageController（/message/send）。
 */
@RestController
public class ProducerController {

    @GetMapping("/producerget")
    public String producerget() {
        return "producer controller!!!";
    }
}
