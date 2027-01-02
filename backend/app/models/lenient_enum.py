"""An enum column that still loads when a row holds a value outside the enum."""

from sqlalchemy import Enum


class UnknownValue(str):
    """A stored value outside the enum. It equals no role or status, so it grants nothing."""

    @property
    def value(self) -> str:
        return str(self)


class LenientEnum(Enum):
    def _object_value_for_elem(self, elem):
        try:
            return super()._object_value_for_elem(elem)
        except LookupError:
            return UnknownValue(elem)
