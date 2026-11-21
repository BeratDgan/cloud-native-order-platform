const { Kafka, logLevel } = require("kafkajs");

function startOrderPublisher({ repository, broker, logger }) {
  if (!broker) return async () => {};
  if (!repository.publishNextOrder) throw new Error("Kafka requires PostgreSQL");
  const producer = new Kafka({
    clientId: "order-service", brokers: [broker], logLevel: logLevel.NOTHING,
    connectionTimeout: 3000, requestTimeout: 5000, retry: { retries: 1 }
  }).producer({ allowAutoTopicCreation: false });

  let stopping = false;
  let connected = false;
  let current = Promise.resolve();
  let timer;
  async function tick() {
    if (!connected) {
      await producer.connect();
      connected = true;
    }
    for (let count = 0; count < 10 && !stopping; count++) {
      const sent = await repository.publishNextOrder((event) => producer.send({
        topic: "orders.created",
        messages: [{ key: String(event.orderId), value: JSON.stringify(event) }]
      }));
      if (!sent) break;
    }
  }
  function schedule() {
    timer = setTimeout(() => {
      current = tick().catch(async (error) => {
        connected = false;
        await producer.disconnect().catch(() => {});
        logger.error("order_events.publish_failed", { message: error.message });
      }).finally(() => { if (!stopping) schedule(); });
    }, 2000);
  }
  schedule();
  return async () => {
    stopping = true;
    clearTimeout(timer);
    await current;
    await producer.disconnect();
  };
}

module.exports = { startOrderPublisher };
