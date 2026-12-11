class IngestionError(Exception):
    """Base exception for ingestion-related failures."""


class SourceConnectionError(IngestionError):
    """Raised when a source connection cannot be established."""


class ExtractionError(IngestionError):
    """Raised when source extraction fails."""


class SourceConfigurationError(IngestionError):
    """Raised when source configuration is invalid."""


class IngestionValidationError(IngestionError):
    """Raised when extracted data fails validation."""
