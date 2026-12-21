package org.com.dianping.event;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import com.rabbitmq.client.AMQP;
import com.rabbitmq.client.Channel;
import com.rabbitmq.client.Envelope;
import com.rabbitmq.client.GetResponse;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.core.ReturnedMessage;
import org.springframework.amqp.rabbit.connection.CorrelationData;
import org.springframework.amqp.rabbit.core.ChannelCallback;
import org.springframework.amqp.rabbit.core.RabbitAdmin;
import org.springframework.amqp.rabbit.core.RabbitTemplate;

class DeadLetterServiceTest {
    private final RabbitTemplate rabbit = mock(RabbitTemplate.class);
    private final Channel channel = mock(Channel.class);
    private final DeadLetterService service = new DeadLetterService(mock(RabbitAdmin.class), rabbit);

    @BeforeEach
    void useManualAcknowledgementChannel() throws Exception {
        doAnswer(invocation -> invocation.<ChannelCallback<Boolean>>getArgument(0).doInRabbit(channel))
                .when(rabbit).execute(any(ChannelCallback.class));
        when(channel.basicGet("order.created.dlq", false)).thenReturn(new GetResponse(
                new Envelope(42, false, "dianping.events", "order.dead"),
                new AMQP.BasicProperties.Builder().contentType("application/json").messageId("event-42").build(),
                "{}".getBytes(java.nio.charset.StandardCharsets.UTF_8), 0));
    }

    @Test
    void acknowledgesOriginalOnlyAfterConfirmedPublication() throws Exception {
        doAnswer(invocation -> {
            verify(channel, never()).basicAck(anyLong(), anyBoolean());
            invocation.<CorrelationData>getArgument(3).getFuture().complete(new CorrelationData.Confirm(true, null));
            return null;
        }).when(rabbit).send(anyString(), anyString(), any(Message.class), any(CorrelationData.class));
        assertTrue(service.replayOne());
        verify(channel).basicAck(42, false);
        verify(channel, never()).basicNack(anyLong(), anyBoolean(), anyBoolean());
    }

    @Test
    void requeuesOriginalIfPublicationFails() throws Exception {
        doThrow(new IllegalStateException("broker unavailable")).when(rabbit)
                .send(anyString(), anyString(), any(Message.class), any(CorrelationData.class));
        assertThrows(IllegalStateException.class, service::replayOne);
        verify(channel).basicNack(42, false, true);
        verify(channel, never()).basicAck(anyLong(), anyBoolean());
    }

    @Test
    void requeuesOriginalWhenConfirmedMessageIsReturned() throws Exception {
        doAnswer(invocation -> {
            CorrelationData confirmation = invocation.getArgument(3);
            confirmation.setReturned(new ReturnedMessage(new Message(new byte[0]), 312,
                    "NO_ROUTE", "dianping.events", "order.created"));
            confirmation.getFuture().complete(new CorrelationData.Confirm(true, null));
            return null;
        }).when(rabbit).send(anyString(), anyString(), any(Message.class), any(CorrelationData.class));
        assertThrows(IllegalStateException.class, service::replayOne);
        verify(channel).basicNack(42, false, true);
        verify(channel, never()).basicAck(anyLong(), anyBoolean());
    }
}
