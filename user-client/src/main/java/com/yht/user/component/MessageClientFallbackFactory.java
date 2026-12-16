package com.yht.user.component;

import com.yht.user.feign.FeignMessageController;
import org.springframework.cloud.openfeign.FallbackFactory;
import org.springframework.stereotype.Component;

/**
 * Feign 层面的熔断降级兜底类（FallbackFactory）。
 * 生产服务不可用、调用超时或熔断器打开时，由它返回托底数据，调用方不会感知到硬故障。
 */
@Component
public class MessageClientFallbackFactory implements FallbackFactory<FeignMessageController> {

    @Override
    public FeignMessageController create(Throwable cause) {
        return new FeignMessageController() {   // 匿名内部类
            @Override
            public String send() {
                return "Feign降级兜底==========" + cause.getMessage();
            }
        };
    }
}
