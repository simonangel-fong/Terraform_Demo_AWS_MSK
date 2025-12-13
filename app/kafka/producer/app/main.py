import asyncio
from datetime import datetime
from .config import get_settings
from .mq.kafka import init_producer, close_producer, get_producer

settings = get_settings()

async def main():
    await init_producer()
    producer = get_producer()

    try:
        while True:
            msg = {"timestamp": datetime.utcnow().isoformat(), "text": "Hello from ECS + aiokafka"}
            await producer.send_and_wait(settings.kafka.topic, msg)
            print("Sent:", msg)
            await asyncio.sleep(1)
    finally:
        await close_producer()

if __name__ == "__main__":
    asyncio.run(main())
