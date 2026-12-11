from pathlib import Path
from typing import Any

import yaml


PROJECT_ROOT = Path(__file__).resolve().parents[2]
CONFIG_DIR = PROJECT_ROOT / "config"


class ConfigurationError(Exception):
    """Raised when project configuration is missing or invalid."""


def load_yaml(file_path: str | Path) -> dict[str, Any]:
    """Load and parse a YAML configuration file."""

    path = Path(file_path)

    if not path.is_absolute():
        path = PROJECT_ROOT / path

    if not path.exists():
        raise ConfigurationError(
            f"Configuration file not found: {path}"
        )

    try:
        with path.open("r", encoding="utf-8") as file:
            config = yaml.safe_load(file)

    except yaml.YAMLError as exc:
        raise ConfigurationError(
            f"Invalid YAML syntax in {path}: {exc}"
        ) from exc

    if not isinstance(config, dict):
        raise ConfigurationError(
            f"Configuration must contain a YAML mapping: {path}"
        )

    return config


def load_dev_config() -> dict[str, Any]:
    """Load and validate development configuration."""

    config = load_yaml(CONFIG_DIR / "dev.yml")

    required_sections = [
        "project",
        "databricks",
        "storage",
        "ingestion",
        "data_quality",
        "processing",
        "logging",
    ]

    missing = [
        section
        for section in required_sections
        if section not in config
    ]

    if missing:
        raise ConfigurationError(
            f"Missing development sections: {missing}"
        )

    return config


def load_source_config() -> dict[str, Any]:
    """Load and validate source-system configuration."""

    config = load_yaml(CONFIG_DIR / "source_config.yml")

    sources = config.get("source_systems")

    if not isinstance(sources, dict):
        raise ConfigurationError(
            "source_systems must be a valid mapping"
        )

    security = config.get("security", {})

    if security.get("store_credentials_in_config") is True:
        raise ConfigurationError(
            "Credentials must not be stored in configuration files."
        )

    for source_name, source in sources.items():

        if not isinstance(source, dict):
            raise ConfigurationError(
                f"Invalid configuration for source: {source_name}"
            )

        if "enabled" not in source:
            raise ConfigurationError(
                f"Missing enabled flag for source: {source_name}"
            )

        if not isinstance(source["enabled"], bool):
            raise ConfigurationError(
                f"enabled must be boolean for source: {source_name}"
            )

    return config


def get_source_config(source_name: str) -> dict[str, Any]:
    """Retrieve configuration for an individual source."""

    if not isinstance(source_name, str) or not source_name.strip():
        raise ConfigurationError("Source name must be a non-empty string.")

    config = load_source_config()
    sources = config["source_systems"]

    if source_name not in sources:
        raise ConfigurationError(
            f"Unknown source system: {source_name}"
        )

    return sources[source_name]
