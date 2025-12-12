# config/setting.py
from __future__ import annotations

from functools import lru_cache
from pathlib import Path
from urllib.parse import quote_plus

from pydantic import BaseModel, Field
from pydantic_settings import BaseSettings, SettingsConfigDict


# ==============================
# Kafka
# ==============================
class KafkaSettings(BaseModel):
    """Kafka configuration."""

    bootstrap_servers: str = "broker:9092"
    client_id: str = "iot-mgnt-telemetry"
    topic: str = "telemetry"

    # topic names
    topic_telemetry_ingest: str = "telemetry_ingest"
    topic_telemetry_dlq: str = "telemetry_dlq"


# ==============================
# Application Settings
# ==============================
class Settings(BaseSettings):
    """Application settings."""

    aws_region: str = "ca-central-1"
    kafka: KafkaSettings = KafkaSettings()

    # Pydantic Settings config
    model_config = SettingsConfigDict(
        # project root .env
        env_file=str(Path(__file__).resolve().parent.parent.parent / ".env"),
        env_file_encoding="utf-8",
        extra="ignore",               # ignore unknown env vars
        env_nested_delimiter="__",    # POSTGRES__HOST -> settings.postgres.host
    )

    @property
    def kafka_bootstrap_servers(self) -> str:
        """Kafka bootstrap servers string."""
        return self.kafka.bootstrap_servers

# ==============================
# Settings
# ==============================


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    """
    Get a cached Settings instance.
    """
    return Settings()
