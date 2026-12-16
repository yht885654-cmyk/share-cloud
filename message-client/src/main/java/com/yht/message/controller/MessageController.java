package com.yht.message.controller;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 生产服务对外接口。
 */
@RestController
@RequestMapping("/message")
public class MessageController {

    /**
     * 供消费服务（user-client）通过 OpenFeign 远程调用的接口。
     */
    @GetMapping("/send")
    public String send() {
        return "send a message successfully !!!!";
    }
}
