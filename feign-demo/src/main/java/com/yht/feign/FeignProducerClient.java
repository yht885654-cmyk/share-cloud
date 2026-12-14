package com.yht.feign;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;

/**
 * Feign 调用接口（对应课上 7.1 基本应用的 FeignProducerClient）。
 *
 * <p>name 是请求接口服务的唯一标识，必须加上，但只有配置 eureka 的时候这个属性才生效；<br>
 * url 是请求的接口服务 IP + 端口，如果配置了 eureka，则该属性可以不配。</p>
 *
 * <p>抽象方法要求与生产服务中的方法「同名 / 同参 / 同返回值」。</p>
 */
@FeignClient(name = "producer", url = "http://localhost:8081")
public interface FeignProducerClient {

    /**
     * 调用生产服务的 GET /producerget。
     */
    @GetMapping("/producerget")
    String prodcuerget();
}
