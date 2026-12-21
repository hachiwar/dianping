package org.com.dianping.service;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

import java.math.BigDecimal;
import java.time.Duration;
import java.util.List;
import java.util.Optional;
import org.com.dianping.entity.Merchant;
import org.com.dianping.entity.Order;
import org.com.dianping.entity.PackageGroup;
import org.com.dianping.entity.User;
import org.com.dianping.event.OutboxService;
import org.com.dianping.repository.CouponRepository;
import org.com.dianping.repository.MerchantRepository;
import org.com.dianping.repository.OrderRepository;
import org.com.dianping.repository.PackageGroupRepository;
import org.com.dianping.repository.UserRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

class OrderCacheInvalidationTest {
    private final OrderRepository orders = mock(OrderRepository.class);
    private final PackageGroupRepository packages = mock(PackageGroupRepository.class);
    private final CouponRepository coupons = mock(CouponRepository.class);
    private final MerchantRepository merchants = mock(MerchantRepository.class);
    private final UserRepository users = mock(UserRepository.class);
    private final StringRedisTemplate redis = mock(StringRedisTemplate.class);
    private final ValueOperations<String, String> values = mock(ValueOperations.class);
    private final RedisLockService locks = mock(RedisLockService.class);
    private final OrderService service = new OrderService(orders, packages, coupons,
            mock(CouponService.class), merchants, users, mock(ApplicationEventPublisher.class),
            redis, mock(OutboxService.class), locks);

    @BeforeEach
    void prepareOrder() {
        TransactionSynchronizationManager.initSynchronization();
        PackageGroup meal = new PackageGroup();
        meal.setId(2L);
        meal.setMerchantId(3L);
        meal.setPrice(new BigDecimal("128.00"));
        when(packages.findById(2L)).thenReturn(Optional.of(meal));
        when(packages.decrementStockAndIncrementSales(2L, null)).thenReturn(1);
        when(merchants.findById(3L)).thenReturn(Optional.of(new Merchant()));
        when(coupons.findValidCouponsByUserIdAndMerchant(1L, null, 3L, new BigDecimal("128.00")))
                .thenReturn(List.of());
        when(users.findById(1L)).thenReturn(Optional.of(new User()));
        when(locks.tryAcquire(anyString(), any(Duration.class))).thenReturn(Optional.of("owner"));
        Order savedOrder = mock(Order.class);
        when(savedOrder.getId()).thenReturn(4L);
        when(orders.saveAndFlush(any(Order.class))).thenReturn(savedOrder);
        when(redis.opsForValue()).thenReturn(values);
    }

    @AfterEach
    void clearSynchronization() {
        TransactionSynchronizationManager.clearSynchronization();
    }

    @Test
    void evictsPackageDetailsOnlyAfterOrderCommit() {
        service.createOrder(1L, 2L, 3L, null, "request-1");
        verify(redis, never()).delete(anyString());

        TransactionSynchronizationManager.getSynchronizations().forEach(TransactionSynchronization::afterCommit);

        verify(redis).delete("package:detail:2");
        verify(values).set("order:idempotency:1:request-1", "4", Duration.ofHours(24));
    }

    @Test
    void retainsPackageDetailsWhenOrderRollsBack() {
        service.createOrder(1L, 2L, 3L, null, "request-1");

        TransactionSynchronizationManager.getSynchronizations().forEach(
                synchronization -> synchronization.afterCompletion(TransactionSynchronization.STATUS_ROLLED_BACK));

        verify(redis, never()).delete(anyString());
        verifyNoInteractions(values);
    }

    @Test
    void stillEvictsPackageDetailsWhenIdempotencyCacheWriteFails() {
        doThrow(new IllegalStateException("Redis write unavailable"))
                .when(values).set(anyString(), anyString(), any(Duration.class));
        service.createOrder(1L, 2L, 3L, null, "request-1");

        assertDoesNotThrow(() -> TransactionSynchronizationManager.getSynchronizations()
                .forEach(TransactionSynchronization::afterCommit));

        verify(redis).delete("package:detail:2");
    }

    @Test
    void cacheDeletionFailureDoesNotFailCommittedOrder() {
        when(redis.delete("package:detail:2")).thenThrow(new IllegalStateException("Redis unavailable"));
        service.createOrder(1L, 2L, 3L, null, "request-1");

        assertDoesNotThrow(() -> TransactionSynchronizationManager.getSynchronizations()
                .forEach(TransactionSynchronization::afterCommit));

        verify(redis).delete("package:detail:2");
        verify(values).set("order:idempotency:1:request-1", "4", Duration.ofHours(24));
    }
}
