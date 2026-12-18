"""The default target guard is built once per event loop, not once per check."""

from __future__ import annotations

import asyncio

import pytest

from hle_operator import tunnel_manager as tm

# Captured at import, before conftest's autouse fixture swaps in AllowAllGuard.
_REAL_DEFAULT_GUARD = tm._default_guard


@pytest.fixture
def built(monkeypatch):
    """Count guards built from the environment (no DNS, no refresh timers)."""
    guards: list[object] = []

    def fake_from_env() -> object:
        guard = object()
        guards.append(guard)
        return guard

    monkeypatch.setattr(tm.KubernetesTargetGuard, "from_env", staticmethod(fake_from_env))
    monkeypatch.setattr(tm, "_shared_guard", None)
    return guards


async def test_every_check_in_one_loop_shares_one_guard(built):
    first = _REAL_DEFAULT_GUARD()
    for _ in range(50):
        assert _REAL_DEFAULT_GUARD() is first
    assert len(built) == 1


def test_a_new_loop_gets_its_own_guard(built):
    async def get() -> object:
        return _REAL_DEFAULT_GUARD()

    first = asyncio.run(get())
    second = asyncio.run(get())
    assert first is not second
    assert len(built) == 2
