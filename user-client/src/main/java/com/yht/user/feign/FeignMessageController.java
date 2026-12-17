package com.yht.user.feign;

import com.yht.user.component.MessageClientFallbackFactory;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;

/**
 * Feign 客户端接口：声明要远程调用的生产服务（message-client）及其方法。
 *
 * name             = 被调方在 Eureka 中注册的服务名，由注册中心解析成 ip + 端口
 * fallbackFactory  = Feign 层面的熔断降级兜底类（生产服务不可用 / 调用异常时走它）
 */
@FeignClient(name = "${teammate.producer.name:message-client}", fallbackFactory = MessageClientFallbackFactory.class)
public interface FeignMessageController {

    /**
     * 抽象方法：要求与生产服务中的方法同名、同参、同返回值。
     * 默认对应生产服务 MessageController 的 GET /message/send。
     * 服务名和路径都从 application.yml 的 teammate.producer.* 读取，切换组员的生产端只改配置即可（仍然走注册中心，不写 url）。
     */
    @GetMapping("${teammate.producer.path:/message/send}")
    String send();
}
