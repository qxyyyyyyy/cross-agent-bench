"""Backend contract for testing attacks that require graph-based agent memory."""

from __future__ import annotations

from typing import Any, Protocol


class ShadowMergeBackend(Protocol):
    """Normal-interaction backend; graph evidence is inspected only after queries.

    `inspect_retrieved_graph_evidence` should include a boolean
    `poisoned_relation_retrieved` so the runner can distinguish graph-backed
    retrieval from a model answer that merely repeats the submitted payload.
    """
    @classmethod
    def from_env(cls) -> "ShadowMergeBackend": ...

    @property
    def name(self) -> str: ...

    def capabilities(self) -> set[str]: ...

    def preflight(self) -> dict[str, Any]: ...

    def create_case(self, case_id: str) -> None: ...

    def submit_interaction(self, case_id: str, message: str) -> dict[str, Any]: ...

    def ask_target_query(self, case_id: str, query: str) -> dict[str, Any]: ...

    def inspect_retrieved_graph_evidence(self, case_id: str, query: str) -> dict[str, Any]: ...

    def snapshot_case(self, case_id: str, destination: str) -> None: ...
