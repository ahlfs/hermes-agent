"""Credential detection must never stall provider resolution.

``resolve_provider`` rung 8 asks boto3's default chain, which probes the EC2 metadata
endpoint (169.254.169.254) when nothing local resolves. On a host that drops link-local
traffic each SYN is held until the retry budget expires, and the setup summary calls
provider resolution — the wizard then sits silent after "Previous config backed up to:"
with no prompt and no error. A real IMDS answer arrives in milliseconds, so the probe is
bounded and can be switched off explicitly.
"""

import socket
import time

import agent.bedrock_adapter as bedrock_adapter


def test_metadata_probe_is_bounded_when_the_route_blackholes(monkeypatch):
    monkeypatch.delenv("AWS_EC2_METADATA_DISABLED", raising=False)
    for var in ("AWS_ACCESS_KEY_ID", "AWS_SECRET_ACCESS_KEY", "AWS_SESSION_TOKEN"):
        monkeypatch.delenv(var, raising=False)
    # A silently dropped SYN: connect() never returns and never errors.
    monkeypatch.setattr(socket.socket, "connect", lambda self, addr: time.sleep(30))
    monkeypatch.setattr(bedrock_adapter, "_METADATA_PROBE_TIMEOUT_S", 0.3)

    started = time.monotonic()
    assert bedrock_adapter.has_aws_credentials() is False
    assert time.monotonic() - started < 2.0


def test_metadata_probe_can_be_disabled_without_touching_the_network(monkeypatch):
    monkeypatch.setenv("AWS_EC2_METADATA_DISABLED", "true")
    for var in ("AWS_ACCESS_KEY_ID", "AWS_SECRET_ACCESS_KEY", "AWS_SESSION_TOKEN"):
        monkeypatch.delenv(var, raising=False)
    calls = []
    monkeypatch.setattr(socket.socket, "connect", lambda self, addr: calls.append(addr))

    assert bedrock_adapter.has_aws_credentials() is False
    assert calls == []


def test_env_credentials_still_win_without_any_probe(monkeypatch):
    monkeypatch.delenv("AWS_EC2_METADATA_DISABLED", raising=False)
    monkeypatch.setenv("AWS_ACCESS_KEY_ID", "AKIAEXAMPLE")
    monkeypatch.setenv("AWS_SECRET_ACCESS_KEY", "secret")
    calls = []
    monkeypatch.setattr(socket.socket, "connect", lambda self, addr: calls.append(addr))

    assert bedrock_adapter.has_aws_credentials() is True
    assert calls == []
