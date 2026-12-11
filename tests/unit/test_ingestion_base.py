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
