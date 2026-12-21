package org.com.dianping.controller;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import org.com.dianping.DTO.LoginRequest;
import org.com.dianping.DTO.UserResponse;
import org.com.dianping.security.SessionAuthentication;
import org.com.dianping.service.UserService;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.web.csrf.CookieCsrfTokenRepository;

class AuthControllerTest {
    @Test
    void loginRotatesAnonymousSessionAndCsrfToken() {
        UserService users = mock(UserService.class);
        LoginRequest login = new LoginRequest("demo_user", "demo123");
        UserResponse user = new UserResponse(1L, "demo_user", 0, "ABC123");
        when(users.loginUser(login)).thenReturn(user);
        var request = new MockHttpServletRequest();
        var response = new MockHttpServletResponse();
        String originalId = request.getSession().getId();
        var authentication = new SessionAuthentication(CookieCsrfTokenRepository.withHttpOnlyFalse());

        assertEquals(user, new AuthController(users, authentication).login(login, request, response));
        assertNotEquals(originalId, request.getSession().getId());
        assertEquals(user, request.getSession().getAttribute("USER_SESSION"));
        assertNotNull(response.getCookie("XSRF-TOKEN"));
    }
}
