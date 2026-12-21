package org.com.dianping.controller;

import jakarta.servlet.http.HttpSession;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.com.dianping.security.SessionAuthentication;
import org.com.dianping.DTO.LoginRequest;
import org.com.dianping.DTO.UserResponse;
import org.com.dianping.service.UserService;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class AuthController {
    private final UserService userService;
    private final SessionAuthentication authentication;

    public AuthController(UserService userService, SessionAuthentication authentication) {
        this.userService = userService;
        this.authentication = authentication;
    }

    @PostMapping("/login")
    public UserResponse login(@RequestBody LoginRequest request, HttpServletRequest servletRequest, HttpServletResponse servletResponse) {
        UserResponse response = userService.loginUser(request);
        authentication.authenticate(servletRequest, servletResponse, response);
        return response;
    }
}
