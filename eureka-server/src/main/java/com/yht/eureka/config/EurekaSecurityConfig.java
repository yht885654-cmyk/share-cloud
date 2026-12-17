package com.yht.eureka.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.web.SecurityFilterChain;

/**
 * Eureka 注册中心安全配置（1217 课 9.3「单节点故障」：注册中心由组长统一配置）。
 *
 *  - /eureka/** 路径关闭 CSRF 防护：Eureka 客户端注册、续约走 POST/PUT/DELETE，不带 CSRF token
 *  - 其它所有请求（Eureka 控制台、/actuator/**）都需要登录，启用 HTTP Basic 认证
 *  - 用户名、密码在 application.yml 的 spring.security.user 中配置：admin / 123456
 */
@Configuration
@EnableWebSecurity
public class EurekaSecurityConfig {

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        http.csrf(csrf -> csrf.ignoringRequestMatchers("/eureka/**"))
                .authorizeHttpRequests(auth -> auth.anyRequest().authenticated())
                .httpBasic(Customizer.withDefaults());
        return http.build();
    }
}
