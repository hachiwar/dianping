package org.com.dianping.security;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.com.dianping.DTO.UserResponse;
import org.springframework.security.web.csrf.CsrfTokenRepository;
import org.springframework.stereotype.Component;

@Component
public class SessionAuthentication {
    private final CsrfTokenRepository csrfTokens;

    public SessionAuthentication(CsrfTokenRepository csrfTokens) {
        this.csrfTokens = csrfTokens;
    }

    public void authenticate(HttpServletRequest request, HttpServletResponse response, UserResponse user) {
        request.getSession();
        request.changeSessionId();
        request.getSession().setAttribute("USER_SESSION", user);
        csrfTokens.saveToken(csrfTokens.generateToken(request), request, response);
    }
}
