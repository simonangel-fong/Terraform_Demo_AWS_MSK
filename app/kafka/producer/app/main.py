# producer.py
import asyncio
import json
import os
from datetime import datetime
from time import sleep
from .config import get_settings
from .mq import init_producer, close_producer, get_producer
from .config import get_settings

settings = get_settings()


async def main():
    await init_producer()

    while True:
        producer = get_producer()

        await producer.start()
        try:
            message = {
                "timestamp": datetime.utcnow().isoformat(),
                "text": "Hello from ECS + aiokafka"
            }

            await producer.send_and_wait(settings.kafka.topic, message)
            print("Sent:", message)
            sleep(1)
        finally:
            await close_producer()


if __name__ == "__main__":
    asyncio.run(main())
