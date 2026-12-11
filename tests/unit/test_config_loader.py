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
