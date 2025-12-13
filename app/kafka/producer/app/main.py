import asyncio
from datetime import datetime

from .config import get_settings
from .mq.kafka import init_producer, close_producer

settings = get_settings()

async def main():
    producer = await init_producer()

    try:
        while True:
            message = {
                "timestamp": datetime.utcnow().isoformat(),
                "text": "Hello from ECS + aiokafka",
            }
            await producer.send_and_wait(settings.kafka.topic, message)
            print("Sent:", message)
            
            await asyncio.sleep(1)
    finally:
        await close_producer(producer)

if __name__ == "__main__":
    asyncio.run(main())
