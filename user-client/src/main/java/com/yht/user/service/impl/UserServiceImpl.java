package com.yht.user.service.impl;

import com.yht.user.feign.FeignMessageController;
import com.yht.user.service.UserService;
import io.github.resilience4j.circuitbreaker.annotation.CircuitBreaker;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 用户业务层实现：注册用户时通过 Feign 调用生产服务（message-client）发一条消息。
 */
@Service
public class UserServiceImpl implements UserService {

    @Autowired
    private FeignMessageController messageController;   // 引入 Feign 接口依赖对象

    /**
     * service 层面的熔断降级：
     * name = 熔断器实例名，对应 application.yml 里 resilience4j.circuitbreaker.instances.messageClient；
     * fallbackMethod = 降级方法名（返回类型与原方法一致，参数列表最后追加一个 Exception 参数）。
     */
    @CircuitBreaker(name = "messageClient", fallbackMethod = "sendFallback")
    @Override
    public String regist() {
        // 调用 Feign 接口里的抽象方法 → 实际由 OpenFeign 发 HTTP 请求到生产服务
        return "User regist success -service :" + messageController.send();
    }

    public String sendFallback(Exception e) {
        return "熔断降级：调用失败===" + e.getMessage();
    }
}
