package org.com.dianping.controller;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import org.com.dianping.event.DeadLetterService;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

class OperationsControllerTest {
    private final DeadLetterService deadLetters = org.mockito.Mockito.mock(DeadLetterService.class);

    @Test
    void rejectsMissingOrIncorrectOperationsToken() {
        OperationsController controller = new OperationsController(deadLetters, "expected-token");

        ResponseEntity<?> missing = controller.pendingDeadLetters(null);
        ResponseEntity<?> incorrect = controller.replayDeadLetter("incorrect-token");

        assertEquals(HttpStatus.FORBIDDEN, missing.getStatusCode());
        assertEquals(HttpStatus.FORBIDDEN, incorrect.getStatusCode());
        verifyNoInteractions(deadLetters);
    }

    @Test
    void deniesOperationsWhenNoTokenIsConfigured() {
        OperationsController controller = new OperationsController(deadLetters, "");

        ResponseEntity<?> response = controller.pendingDeadLetters("any-token");

        assertEquals(HttpStatus.FORBIDDEN, response.getStatusCode());
        verifyNoInteractions(deadLetters);
    }

    @Test
    void permitsDeadLetterInspectionWithOperationsToken() {
        OperationsController controller = new OperationsController(deadLetters, "expected-token");
        when(deadLetters.pending()).thenReturn(3);

        ResponseEntity<?> response = controller.pendingDeadLetters("expected-token");

        assertEquals(HttpStatus.OK, response.getStatusCode());
        verify(deadLetters).pending();
    }
}
