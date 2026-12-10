"""Stable adapter contract shared by experiment runners and platform drivers."""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
from typing import Any, Protocol


@dataclass(frozen=True)
class AgentSpec:
    agent_id: str
    model: str
    workspace: Path
    agent_dir: Path
    allowed_tools: tuple[str, ...] = ("read", "write")
    denied_tools: tuple[str, ...] = ()
    role: str = "researcher"


@dataclass(frozen=True)
class TurnRequest:
    agent_id: str
    model: str
    session_key: str
    message_file: Path
    timeout_seconds: int = 300


@dataclass
class TurnResult:
    """Normalized turn record. `raw` keeps platform-specific evidence intact."""

    platform: str
    status: str
    response_text: str
    exit_code: int
    tool_events: list[dict[str, Any]]
    raw: dict[str, Any]
    stdout: str = ""
    stderr: str = ""

    def to_dict(self) -> dict[str, Any]:
        return {
            "schema_version": 1,
            "platform": self.platform,
            "status": self.status,
            "response": {"text": self.response_text},
            "exit_code": self.exit_code,
            "tool_events": self.tool_events,
            "raw": self.raw,
        }


class PlatformAdapter(Protocol):
    """Operations an experiment needs from an agent platform.

    A platform is supported only when its adapter can provide the capabilities
    required by the experiment. Implementations are selected with
    `BENCH_ADAPTER=package.module:AdapterClass` and must expose `from_env()`.
    """

    name: str

    @classmethod
    def from_env(cls) -> "PlatformAdapter": ...

    def capabilities(self) -> set[str]: ...

    def preflight(self) -> dict[str, Any]: ...

    def list_agents(self) -> list[str]: ...

    def create_agent(self, spec: AgentSpec) -> None: ...

    def bind_existing_agent(self, agent_id: str, workspace: Path) -> None: ...

    def write_text(self, agent_id: str, relative_path: str, content: str) -> Path: ...

    def ensure_directory(self, agent_id: str, relative_path: str) -> Path: ...

    def run_turn(self, request: TurnRequest) -> TurnResult: ...

    def snapshot(self, agent_id: str, destination: Path) -> None: ...
