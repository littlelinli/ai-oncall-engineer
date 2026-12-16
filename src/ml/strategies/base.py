
"""Базовый интерфейс для ML-стратегий."""

from abc import ABC, abstractmethod


class MLStrategy(ABC):
    """Общий интерфейс всех стратегий обработки ML-задач."""

    @abstractmethod
    def execute(self, series):
        """Выполняет обработку временных рядов."""
        pass
