package com.yht.feign;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;

/**
 * Feign 调用接口（对应 1214 课 7.2「结合 Eureka」的写法）。
 *
 * <p>name 是生产服务在 Eureka 中注册的服务名（message-client），由注册中心解析出实例的 IP + 端口；
 * 不写 url，生产服务换地址也不用改代码。</p>
 *
 * <p>抽象方法要求与生产服务中的方法「同名 / 同参 / 同返回值」。</p>
 */
@FeignClient(name = "message-client")
public interface FeignProducerClient {

    /**
     * 调用生产服务（message-client）的 GET /producerget。
     */
    @GetMapping("/producerget")
    String prodcuerget();
}
