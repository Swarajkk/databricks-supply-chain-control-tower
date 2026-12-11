from abc import ABC, abstractmethod
from typing import Any, Iterable

from src.utils.logging_config import get_logger


class BaseExtractor(ABC):
    """
    Common interface for source-system extractors.

    Concrete connectors must implement extract().
    """

    def __init__(
        self,
        source_name: str,
        config: dict[str, Any]
    ) -> None:

        if not source_name:
            raise ValueError("source_name cannot be empty")

        if not isinstance(config, dict):
            raise TypeError("config must be a dictionary")

        self.source_name = source_name
        self.config = config

        self.logger = get_logger(
            f"ingestion.{source_name}"
        )

    @abstractmethod
    def extract(self, **kwargs: Any) -> Iterable[Any]:
        """
        Extract records from the source system.

        Concrete connectors define the extraction behaviour.
        """
        raise NotImplementedError

    def validate_enabled(self) -> None:
        """Ensure the source is enabled before extraction."""

        if self.config.get("enabled") is not True:
            raise ValueError(
                f"Source is disabled: {self.source_name}"
            )

    def log_extraction_start(self) -> None:
        self.logger.info(
            "Starting extraction from source: %s",
            self.source_name
        )

    def log_extraction_complete(self, record_count: int) -> None:
        self.logger.info(
            "Extraction completed. Source: %s, Records: %s",
            self.source_name,
            record_count
        )
