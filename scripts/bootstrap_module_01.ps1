
$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $ProjectRoot

function Write-ProjectFile {
    param(
        [string]$RelativePath,
        [string]$Content
    )

    $FullPath = Join-Path $ProjectRoot $RelativePath
    $Directory = Split-Path -Parent $FullPath

    if (!(Test-Path $Directory)) {
        New-Item -ItemType Directory -Path $Directory -Force |
            Out-Null
    }

    Set-Content -Path $FullPath -Value $Content -Encoding UTF8

    Write-Host "Created/updated: $RelativePath" -ForegroundColor Green
}

# ---------------------------------------------------------
# 1. CONFIGURATION LOADER
# ---------------------------------------------------------

Write-ProjectFile "src/utils/config_loader.py" @'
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
'@

# ---------------------------------------------------------
# 2. LOGGING FRAMEWORK
# ---------------------------------------------------------

Write-ProjectFile "src/utils/logging_config.py" @'
import logging
import sys


def get_logger(
    name: str,
    level: str = "INFO"
) -> logging.Logger:
    """
    Return a consistently configured application logger.

    Avoids adding duplicate handlers when called repeatedly.
    """

    logger = logging.getLogger(name)

    resolved_level = getattr(
        logging,
        level.upper(),
        None
    )

    if not isinstance(resolved_level, int):
        raise ValueError(f"Invalid logging level: {level}")

    logger.setLevel(resolved_level)
    logger.propagate = False

    if not logger.handlers:

        handler = logging.StreamHandler(sys.stdout)

        formatter = logging.Formatter(
            "%(asctime)s | %(levelname)s | "
            "%(name)s | %(message)s"
        )

        handler.setFormatter(formatter)
        logger.addHandler(handler)

    return logger
'@

# ---------------------------------------------------------
# 3. INGESTION EXCEPTIONS
# ---------------------------------------------------------

Write-ProjectFile "src/ingestion/exceptions.py" @'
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
'@

# ---------------------------------------------------------
# 4. BASE EXTRACTOR INTERFACE
# ---------------------------------------------------------

Write-ProjectFile "src/ingestion/base.py" @'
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
'@

# ---------------------------------------------------------
# 5. SOURCE REGISTRY
# ---------------------------------------------------------

Write-ProjectFile "src/ingestion/registry.py" @'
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
'@

# ---------------------------------------------------------
# 6. CONFIGURATION UNIT TESTS
# ---------------------------------------------------------

Write-ProjectFile "tests/unit/test_config_loader.py" @'
import pytest

from src.utils.config_loader import (
    ConfigurationError,
    load_yaml,
    load_dev_config,
    load_source_config,
    get_source_config,
)


def test_load_dev_config():

    config = load_dev_config()

    assert config["project"]["environment"] == "dev"
    assert config["databricks"]["catalog"] == "workspace"


def test_load_source_config():

    config = load_source_config()

    assert "postgresql" in config["source_systems"]
    assert "mongodb" in config["source_systems"]


def test_get_source_config():

    config = get_source_config("postgresql")

    assert config["enabled"] is True
    assert config["ingestion_method"] == "sqlalchemy"


def test_unknown_source():

    with pytest.raises(ConfigurationError):
        get_source_config("unknown_database")


def test_missing_file():

    with pytest.raises(ConfigurationError):
        load_yaml("config/missing_file.yml")


def test_invalid_yaml(tmp_path):

    invalid_file = tmp_path / "invalid.yml"
    invalid_file.write_text("invalid: [yaml", encoding="utf-8")

    with pytest.raises(ConfigurationError):
        load_yaml(invalid_file)


def test_credentials_not_stored():

    config = load_source_config()

    assert (
        config["security"]["store_credentials_in_config"]
        is False
    )
'@

# ---------------------------------------------------------
# 7. BASE EXTRACTOR UNIT TESTS
# ---------------------------------------------------------

Write-ProjectFile "tests/unit/test_ingestion_base.py" @'
import pytest

from src.ingestion.base import BaseExtractor


class DummyExtractor(BaseExtractor):

    def extract(self, **kwargs):
        return [
            {"id": 1, "name": "Supplier A"},
            {"id": 2, "name": "Supplier B"},
        ]


def test_extractor_initialization():

    extractor = DummyExtractor(
        "test_source",
        {"enabled": True}
    )

    assert extractor.source_name == "test_source"


def test_extraction():

    extractor = DummyExtractor(
        "test_source",
        {"enabled": True}
    )

    records = list(extractor.extract())

    assert len(records) == 2
    assert records[0]["id"] == 1


def test_validate_enabled():

    extractor = DummyExtractor(
        "test_source",
        {"enabled": True}
    )

    extractor.validate_enabled()


def test_disabled_source():

    extractor = DummyExtractor(
        "test_source",
        {"enabled": False}
    )

    with pytest.raises(ValueError):
        extractor.validate_enabled()


def test_abstract_extractor_cannot_be_instantiated():

    with pytest.raises(TypeError):
        BaseExtractor("test_source", {})
'@

# ---------------------------------------------------------
# 8. REGISTRY UNIT TESTS
# ---------------------------------------------------------

Write-ProjectFile "tests/unit/test_registry.py" @'
from src.ingestion.registry import (
    get_registered_sources,
    get_enabled_sources,
    get_registered_source,
)


def test_registered_sources():

    sources = get_registered_sources()

    assert "postgresql" in sources
    assert "aws_s3" in sources


def test_enabled_sources():

    sources = get_enabled_sources()

    assert all(
        settings["enabled"] is True
        for settings in sources.values()
    )


def test_registered_source():

    source = get_registered_source("mongodb")

    assert source["source_type"] == "nosql_database"
'@

# ---------------------------------------------------------
# 9. PACKAGE INITIALIZATION FILES
# ---------------------------------------------------------

$PackageFiles = @(
    "src/__init__.py",
    "src/utils/__init__.py",
    "src/ingestion/__init__.py"
)

foreach ($File in $PackageFiles) {

    $FullPath = Join-Path $ProjectRoot $File

    if (!(Test-Path $FullPath)) {

        New-Item -ItemType File -Path $FullPath |
            Out-Null

        Write-Host "Created: $File" -ForegroundColor Green
    }
}

Write-Host ""
Write-Host "Module 01 framework generation completed." -ForegroundColor Cyan
Write-Host "Project root: $ProjectRoot" -ForegroundColor Cyan
