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
