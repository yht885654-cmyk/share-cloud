package com.yht.user.controller;

import com.yht.user.service.UserService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 消费服务（用户服务）对外接口。
 */
@RestController
@RequestMapping("/user")
public class UserController {

    @Autowired
    private UserService userService;   // 调用业务层

    /**
     * 1217 config center: the value of student.name comes from config-server
     * (profile pro -> config-server-pro.yml). Falls back when config-server is unavailable.
     */
    @Value("${student.name:未配置}")
    private String name;

    @GetMapping("/regist")
    public String regist() {
        return userService.regist();
    }

    @GetMapping("/testconfig")
    public String test() {
        return "config server: student=" + name;
    }
}
