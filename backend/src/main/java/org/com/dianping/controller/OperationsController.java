package org.com.dianping.controller;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Map;
import org.com.dianping.event.DeadLetterService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/operations")
public class OperationsController {
    private final DeadLetterService deadLetters;
    private final byte[] operationsToken;

    public OperationsController(DeadLetterService deadLetters,
                                @Value("${app.operations.token:}") String operationsToken) {
        this.deadLetters = deadLetters;
        this.operationsToken = operationsToken.getBytes(StandardCharsets.UTF_8);
    }

    @GetMapping("/dead-letters")
    public ResponseEntity<?> pendingDeadLetters(
            @RequestHeader(name = "X-Operations-Token", required = false) String suppliedToken) {
        if (!authorized(suppliedToken)) return unauthorized();
        return ResponseEntity.ok(Map.of("pending", deadLetters.pending()));
    }

    @PostMapping("/dead-letters/replay")
    public ResponseEntity<?> replayDeadLetter(
            @RequestHeader(name = "X-Operations-Token", required = false) String suppliedToken) {
        if (!authorized(suppliedToken)) return unauthorized();
        return ResponseEntity.ok(Map.of("replayed", deadLetters.replayOne()));
    }

    private boolean authorized(String suppliedToken) {
        return operationsToken.length > 0 && suppliedToken != null
                && MessageDigest.isEqual(operationsToken, suppliedToken.getBytes(StandardCharsets.UTF_8));
    }

    private ResponseEntity<Map<String, String>> unauthorized() {
        return ResponseEntity.status(HttpStatus.FORBIDDEN).body(Map.of("error", "Operations token required"));
    }
}
