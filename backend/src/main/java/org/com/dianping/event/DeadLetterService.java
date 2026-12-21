package org.com.dianping.event;

import java.util.Properties;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.connection.CorrelationData;
import org.springframework.amqp.rabbit.core.RabbitAdmin;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.amqp.rabbit.support.DefaultMessagePropertiesConverter;
import org.springframework.stereotype.Service;

@Service
public class DeadLetterService {
    private final RabbitAdmin admin;
    private final RabbitTemplate rabbit;

    public DeadLetterService(RabbitAdmin admin, RabbitTemplate rabbit) {
        this.admin = admin;
        this.rabbit = rabbit;
    }

    public int pending() {
        try {
            Properties properties = admin.getQueueProperties("order.created.dlq");
            return properties == null ? 0 : (Integer) properties.get(RabbitAdmin.QUEUE_MESSAGE_COUNT);
        } catch (RuntimeException error) {
            return -1;
        }
    }

    public boolean replayOne() {
        Boolean replayed = rabbit.execute(channel -> {
            var delivery = channel.basicGet("order.created.dlq", false);
            if (delivery == null) return false;
            long tag = delivery.getEnvelope().getDeliveryTag();
            try {
                var properties = new DefaultMessagePropertiesConverter()
                        .toMessageProperties(delivery.getProps(), delivery.getEnvelope(), "UTF-8");
                Message message = new Message(delivery.getBody(), properties);
                CorrelationData confirmation = new CorrelationData(UUID.randomUUID().toString());
                rabbit.send("dianping.events", "order.created", message, confirmation);
                if (!confirmation.getFuture().get(2, TimeUnit.SECONDS).isAck()
                        || confirmation.getReturned() != null) {
                    throw new IllegalStateException("Dead-letter publication was not confirmed and routed");
                }
                channel.basicAck(tag, false);
                return true;
            } catch (Exception error) {
                channel.basicNack(tag, false, true);
                if (error instanceof InterruptedException) Thread.currentThread().interrupt();
                throw new IllegalStateException("死信补偿失败", error);
            }
        });
        return Boolean.TRUE.equals(replayed);
    }
}
