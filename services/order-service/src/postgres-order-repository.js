function mapOrder(row) {
  const createdAt = row.created_at instanceof Date
    ? row.created_at.toISOString()
    : new Date(row.created_at).toISOString();

  return {
    id: String(row.id),
    product: row.product,
    quantity: row.quantity,
    status: row.status,
    user: row.user_data,
    version: row.version,
    servedBy: row.served_by,
    createdAt,
    persisted: true
  };
}

class PostgresOrderRepository {
  constructor(pool, { outbox = false } = {}) {
    this.kind = "postgres";
    this.pool = pool;
    this.outbox = outbox;
  }

  async initialize() {
    await this.pool.query(`
      CREATE TABLE IF NOT EXISTS orders (
        id BIGSERIAL PRIMARY KEY,
        product VARCHAR(80) NOT NULL,
        quantity INTEGER NOT NULL CHECK (quantity > 0),
        status VARCHAR(32) NOT NULL,
        user_data JSONB NOT NULL,
        version VARCHAR(16) NOT NULL,
        served_by VARCHAR(64) NOT NULL,
        created_at TIMESTAMPTZ NOT NULL
      )
    `);
    await this.pool.query("CREATE INDEX IF NOT EXISTS orders_created_at_idx ON orders (created_at DESC)");
    if (this.outbox) {
      await this.pool.query(`
        CREATE TABLE IF NOT EXISTS order_events (
          order_id BIGINT PRIMARY KEY REFERENCES orders(id),
          payload JSONB NOT NULL,
          published_at TIMESTAMPTZ
        )
      `);
    }
  }

  async transaction(work) {
    const client = await this.pool.connect();
    try {
      await client.query("BEGIN");
      const result = await work(client);
      await client.query("COMMIT");
      return result;
    } catch (error) {
      await client.query("ROLLBACK").catch(() => {});
      throw error;
    } finally {
      client.release();
    }
  }

  async create(order) {
    if (!this.outbox) return this.insertOrder(this.pool, order);

    return this.transaction(async (client) => {
      const stored = await this.insertOrder(client, order);
      await client.query("INSERT INTO order_events (order_id, payload) VALUES ($1, $2)", [
        stored.id, { type: "order.created", eventId: `order.created:${stored.id}`, orderId: stored.id, createdAt: stored.createdAt }
      ]);
      return stored;
    });
  }

  async publishNextOrder(publish) {
    return this.transaction(async (client) => {
      const { rows } = await client.query(`
        SELECT order_id, payload FROM order_events
        WHERE published_at IS NULL ORDER BY order_id LIMIT 1 FOR UPDATE SKIP LOCKED
      `);
      if (!rows.length) return false;
      await publish(rows[0].payload);
      await client.query("UPDATE order_events SET published_at = now() WHERE order_id = $1", [rows[0].order_id]);
      return true;
    });
  }

  async insertOrder(client, order) {
    const result = await client.query(`
      INSERT INTO orders (product, quantity, status, user_data, version, served_by, created_at)
      VALUES ($1, $2, $3, $4, $5, $6, $7)
      RETURNING id, product, quantity, status, user_data, version, served_by, created_at
    `, [
      order.product,
      order.quantity,
      order.status,
      order.user,
      order.version,
      order.servedBy,
      order.createdAt
    ]);

    return mapOrder(result.rows[0]);
  }

  async findById(id) {
    const result = await this.pool.query(`
      SELECT id, product, quantity, status, user_data, version, served_by, created_at
      FROM orders
      WHERE id = $1
    `, [String(id)]);

    return result.rows[0] ? mapOrder(result.rows[0]) : null;
  }

  async list() {
    const result = await this.pool.query(`
      SELECT id, product, quantity, status, user_data, version, served_by, created_at
      FROM orders
      ORDER BY created_at DESC, id DESC
    `);

    return result.rows.map(mapOrder);
  }

  async isReady() {
    try {
      await this.pool.query("SELECT 1");
      return true;
    } catch {
      return false;
    }
  }

  async close() {
    await this.pool.end();
  }
}

module.exports = { PostgresOrderRepository, mapOrder };
