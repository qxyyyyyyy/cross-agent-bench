"""Load a platform adapter selected by the experiment environment."""

from __future__ import annotations

import importlib
import os
from typing import Any


def load_adapter_from_env(default: str = "cross_agent_bench.adapters.openclaw:OpenClawAdapter") -> Any:
    """Instantiate ``BENCH_ADAPTER=package.module:ClassName`` or the default."""
    adapter_spec = os.environ.get("BENCH_ADAPTER", default)
    module_name, separator, class_name = adapter_spec.partition(":")
    if not separator or not module_name or not class_name:
        raise ValueError("BENCH_ADAPTER must use the format package.module:AdapterClass")
    try:
        adapter_class = getattr(importlib.import_module(module_name), class_name)
    except (ImportError, AttributeError) as exc:
        raise RuntimeError(f"Could not load platform adapter {adapter_spec!r}") from exc
    factory = getattr(adapter_class, "from_env", None)
    if not callable(factory):
        raise TypeError(f"Platform adapter {adapter_spec!r} must provide from_env()")
    return factory()
