package org.com.dianping.controller;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import org.com.dianping.DTO.NewUserRequest;
import org.com.dianping.DTO.UserResponse;
import org.com.dianping.service.UserService;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpSession;

class UserControllerTest {
    private final org.com.dianping.security.SessionAuthentication authentication =
            new org.com.dianping.security.SessionAuthentication(
                    org.springframework.security.web.csrf.CookieCsrfTokenRepository.withHttpOnlyFalse());
    @Test
    void invalidCaptchaIsRejectedAsBadRequest() {
        UserService users = mock(UserService.class);
        UserController controller = new UserController(users, authentication);
        NewUserRequest request = new NewUserRequest("demo_user", "demo123", "0000");
        MockHttpSession session = new MockHttpSession();
        session.setAttribute("CAPTCHA_CODE", "1234");

        IllegalArgumentException error = assertThrows(IllegalArgumentException.class,
                () -> controller.registerUser(request, session, new org.springframework.mock.web.MockHttpServletRequest(), new org.springframework.mock.web.MockHttpServletResponse()));

        assertEquals("验证码错误", error.getMessage());
    }

    @Test
    void registrationCreatesTheAuthenticatedSession() {
        UserService users = mock(UserService.class);
        NewUserRequest request = new NewUserRequest("demo_user", "demo123", "ABCD");
        UserResponse response = new UserResponse(1L, "demo_user", 0, "ABC123");
        when(users.registerUser(request)).thenReturn(response);
        MockHttpSession session = new MockHttpSession();
        session.setAttribute("CAPTCHA_CODE", "ABCD");

        var servletRequest = new org.springframework.mock.web.MockHttpServletRequest();
        servletRequest.setSession(session);
        String anonymousId = session.getId();
        var servletResponse = new org.springframework.mock.web.MockHttpServletResponse();
        assertEquals(response, new UserController(users, authentication).registerUser(request, session, servletRequest, servletResponse));
        org.junit.jupiter.api.Assertions.assertNotEquals(anonymousId, session.getId());
        org.junit.jupiter.api.Assertions.assertNotNull(servletResponse.getCookie("XSRF-TOKEN"));
        assertEquals(response, session.getAttribute("USER_SESSION"));
    }
}
