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
