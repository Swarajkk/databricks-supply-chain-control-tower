from typing import Any

from src.utils.config_loader import (
    get_source_config,
    load_source_config,
)

from src.ingestion.exceptions import (
    SourceConfigurationError,
)


def get_registered_sources() -> dict[str, Any]:
    """Return all registered source configurations."""

    config = load_source_config()
    return config["source_systems"]


def get_enabled_sources() -> dict[str, Any]:
    """Return only enabled source configurations."""

    sources = get_registered_sources()

    return {
        name: settings
        for name, settings in sources.items()
        if settings.get("enabled") is True
    }


def get_registered_source(source_name: str) -> dict[str, Any]:
    """Return one source configuration."""

    try:
        return get_source_config(source_name)

    except Exception as exc:
        raise SourceConfigurationError(
            f"Unable to retrieve source: {source_name}"
        ) from exc
