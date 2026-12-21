package org.com.dianping.config;

import org.com.dianping.handler.ErrorResponseWriter;
import org.springframework.beans.factory.annotation.Value;
import org.com.dianping.security.SessionUserFilter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.security.web.csrf.CookieCsrfTokenRepository;
import org.springframework.security.web.csrf.CsrfTokenRepository;

@Configuration
@EnableWebSecurity
public class SecurityConfig {
    @Bean
    CsrfTokenRepository csrfTokenRepository(
            @Value("${server.servlet.session.cookie.secure:false}") boolean secureCookie) {
        CookieCsrfTokenRepository repository = CookieCsrfTokenRepository.withHttpOnlyFalse();
        repository.setCookieCustomizer(cookie -> cookie.secure(secureCookie));
        return repository;
    }

    @Bean
    SecurityFilterChain securityFilterChain(HttpSecurity http, SessionUserFilter sessionUserFilter,
            CsrfTokenRepository csrfTokenRepository) throws Exception {
        return http.cors(org.springframework.security.config.Customizer.withDefaults()).csrf(csrf -> csrf
                        .csrfTokenRepository(csrfTokenRepository)
                        .csrfTokenRequestHandler(new SpaCsrfTokenRequestHandler()))
                .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.IF_REQUIRED))
                .authorizeHttpRequests(a -> a.requestMatchers("/api/orders/**", "/api/coupons/**", "/api/reviews/**", "/api/invitation-records", "/api/reward-coupons", "/api/operations/**", "/api/search/**").authenticated().anyRequest().permitAll())
                .exceptionHandling(e -> e.authenticationEntryPoint((request, response, error) -> ErrorResponseWriter.write(request, response, 401, "Login required")).accessDeniedHandler((request, response, error) -> ErrorResponseWriter.write(request, response, 403, "Access denied")))
                .logout(logout -> logout.logoutUrl("/logout").logoutSuccessHandler((request, response, authentication) -> response.setStatus(204)))
                .addFilterBefore(sessionUserFilter, UsernamePasswordAuthenticationFilter.class)
                .addFilterAfter(new CsrfCookieFilter(), UsernamePasswordAuthenticationFilter.class)
                .build();
    }
}
