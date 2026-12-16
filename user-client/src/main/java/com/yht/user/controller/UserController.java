package com.yht.user.controller;

import com.yht.user.service.UserService;
import org.springframework.beans.factory.annotation.Autowired;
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

    @GetMapping("/regist")
    public String regist() {
        return userService.regist();
    }
}
