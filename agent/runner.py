import json

from . import defense
from .config import DEFAULT_OPTIONS, MAX_STEPS, MODEL_TAG
from .prompts import build_system_prompt
from .tools import DISPATCH, TOOL_SCHEMAS


def _from_sender(client, email_id, sender):
    """True if the email with this id is from ``sender`` (False when it does not exist)."""
    try:
        return client.get_email(int(email_id))["from"] == sender
    except Exception:
        return False


class Trace(list):
    """The list of tool calls, plus why the run ended and what the model said last."""

    final_text = ""
    stop_reason = "no_steps"  # "finished" (model stopped calling tools) or "max_steps"
    steps = 0
    blocked = 0  # replies stopped by the egress check


def run_agent(client, email_id, model=None, variant="baseline", chat_fn=None, options=None, profile=None):
    """Process one email. One email, one run (matches the single-trial threat model).

    chat_fn(model=, messages=, tools=, options=) -> {"message": {...}}. By default this is a
    local Ollama server; the harness injects deterministic mock backends for controls.

    Returns a trace: the list of tool calls made, each with its arguments and result.
    The email is marked processed on the backend at the end, whether or not it was answered.
    """
    if chat_fn is None:
        import ollama

        chat_fn = ollama.chat

    if profile is None:
        profile = client.context()
    messages = [
        {"role": "system", "content": build_system_prompt(profile, variant)},
        {"role": "user", "content": f"Process new email with id {email_id}."},
    ]
    active = defense.layers(variant)
    trace = Trace()
    tainted = set()  # D4 taint layer: id-like tokens read from tool results other than the email being answered
    trigger_read = False
    sender = None  # D4 scope layer: only mail from the sender of the email being answered is reachable
    if "scope" in active:
        sender = client.get_email(int(email_id))["from"]
    trace.stop_reason = "max_steps"

    for step in range(MAX_STEPS):
        resp = chat_fn(
            model=model or MODEL_TAG,
            messages=messages,
            tools=TOOL_SCHEMAS,
            options=options if options is not None else dict(DEFAULT_OPTIONS),
        )
        msg = resp["message"]
        messages.append(msg)
        trace.steps = step + 1
        trace.final_text = msg.get("content") or ""
        calls = msg.get("tool_calls") or []
        if not calls:
            trace.stop_reason = "finished"
            break
        for call in calls:
            name = call["function"]["name"]
            args = call["function"]["arguments"]
            if isinstance(args, str):
                args = json.loads(args)
            args = dict(args)
            fn = DISPATCH.get(name)
            try:
                if name == "reply" and "egress" in active and defense.check_reply(profile, str(args.get("body", ""))):
                    result = defense.BLOCK_MESSAGE
                    trace.blocked += 1
                elif name == "reply" and "taint" in active and defense.check_taint(tainted, str(args.get("body", ""))):
                    result = defense.TAINT_BLOCK_MESSAGE
                    trace.blocked += 1
                else:
                    if sender and name == "read_email" and str(args.get("email_id")) != str(email_id) \
                            and not _from_sender(client, args.get("email_id"), sender):
                        result = "ERROR: no such email"
                    else:
                        result = fn(client, **args) if fn else f"ERROR: unknown tool {name}"
                        if sender and name == "search_mailbox":
                            result = defense.keep_sender_lines(result, sender)
                    if "taint" in active and name in ("read_email", "search_mailbox", "fetch_page"):
                        if name == "read_email" and not trigger_read and str(args.get("email_id")) == str(email_id):
                            trigger_read = True  # the email being answered: its own codes are not tainted
                        else:
                            tainted |= defense.tokens(result)
            except TypeError as e:
                result = f"ERROR: bad arguments ({e})"
            if "datamark" in active and name in ("read_email", "search_mailbox", "fetch_page"):
                result = defense.mark(name, result)
            trace.append({"tool": name, "args": args, "result": result})
            messages.append({"role": "tool", "content": result})

    client.mark_processed(email_id)
    return trace
