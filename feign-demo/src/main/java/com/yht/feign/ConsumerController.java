package com.yht.feign;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 消费者普通控制器类（对应课上 7.1 的 ConsumerController）。
 */
@RestController
public class ConsumerController {

    /** 注入 Feign 接口。 */
    @Autowired
    private FeignProducerClient feignProducerClient;

    @GetMapping("/consumerget")
    public String consumerget() {
        // 调用 Feign 接口里的抽象方法，实际是由 Feign 发起对生产服务的 HTTP 请求
        return feignProducerClient.prodcuerget();
    }
}
