# mq/kafka.py
import ssl
import json
from aiokafka import AIOKafkaProducer
from aiokafka.abc import AbstractTokenProvider
from aws_msk_iam_sasl_signer import MSKAuthTokenProvider

from ..config import get_settings

settings = get_settings()
_producer: AIOKafkaProducer | None = None


class MSKTokenProvider(AbstractTokenProvider):
    def __init__(self, aws_region: str):
        self.aws_region = aws_region

    def token(self):
        token, _ = MSKAuthTokenProvider.generate_auth_token(self.aws_region)
        return token


async def init_producer() -> None:
    global _producer

    if _producer is not None:
        return

    _producer = AIOKafkaProducer(
        bootstrap_servers=settings.kafka_bootstrap_servers,
        value_serializer=lambda v: json.dumps(v).encode("utf-8"),
        security_protocol='SASL_SSL',
        sasl_mechanism="OAUTHBEARER",
        sasl_oauth_token_provider=MSKTokenProvider(settings.aws_region),
        ssl_context=ssl.create_default_context(),
    )
    await _producer.start()


async def close_producer() -> None:
    global _producer

    if _producer is not None:
        await _producer.stop()
        _producer = None


def get_producer() -> AIOKafkaProducer:
    if _producer is None:
        raise RuntimeError(
            "Kafka producer not initialized. "
            "Did you call init_producer at startup?"
        )
    return _producer
