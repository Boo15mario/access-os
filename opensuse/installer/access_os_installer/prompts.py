"""Spoken-friendly prompting.

Every interaction in this installer is a plain line of text followed
by a typed answer on the same terminal.  There is no curses
interface, no timed prompt, and no default that silently takes
effect: a question waits forever until it is answered, and any
question that can destroy data has no default answer at all — it
must be typed out in full.

EOF on input (Ctrl-D, a closed pipe, an exhausted here-doc) raises
:class:`Aborted`, which the CLI turns into "nothing was done".
"""

from __future__ import annotations

import getpass
import sys


class Aborted(Exception):
    """The user quit, or input ended, before finishing."""


def say(text: str = "") -> None:
    print(text, flush=True)


def _readline(prompt: str) -> str:
    try:
        return input(prompt).strip()
    except EOFError:
        raise Aborted("input ended")
    except KeyboardInterrupt:
        raise Aborted("interrupted")


def ask_text(question: str, default: str = None) -> str:
    """Ask a free-text question.  When a default is given it is
    printed as part of the question and used only if the user
    presses Enter on an empty line — the user always hears (reads)
    what the default is before choosing it."""
    if default is not None:
        answer = _readline("%s [%s]: " % (question, default))
        return answer if answer else default
    while True:
        answer = _readline("%s: " % question)
        if answer:
            return answer
        say("Please type an answer, or Ctrl-C to stop.")


def ask_yes_no(question: str) -> bool:
    """Ask a yes/no question.  There is deliberately no default:
    Enter alone is not an answer."""
    while True:
        answer = _readline("%s (yes/no): " % question).lower()
        if answer in ("y", "yes"):
            return True
        if answer in ("n", "no"):
            return False
        say("Please answer yes or no.")


def ask_choice(question: str, options: list) -> int:
    """Present a numbered list and return the chosen index.

    ``options`` is a list of strings, printed one per line as
    "1. text".  The user may answer with the number or with the
    exact text of an option (handy when a screen reader user has
    heard the list once and remembers the word, not the number).
    There is no default and no timeout.
    """
    say(question)
    for index, text in enumerate(options, start=1):
        say("  %d. %s" % (index, text))
    while True:
        answer = _readline("Enter a number (or q to quit): ")
        if answer.lower() in ("q", "quit"):
            raise Aborted("user quit")
        if answer.isdigit():
            number = int(answer)
            if 1 <= number <= len(options):
                return number - 1
        for index, text in enumerate(options):
            if answer and answer == text:
                return index
        say("That is not one of the choices.  Please try again.")


def ask_password(what: str) -> str:
    """Read a password twice with echo off (getpass speaks nothing
    and prints nothing; the prompt itself is the only text)."""
    while True:
        try:
            first = getpass.getpass("%s: " % what)
            second = getpass.getpass("%s (again): " % what)
        except (EOFError, KeyboardInterrupt):
            raise Aborted("password entry interrupted")
        if not first:
            say("The password may not be empty.")
            continue
        if first != second:
            say("The two passwords did not match.  Please try again.")
            continue
        return first


def confirm_disk_name(disk) -> bool:
    """The destructive-step confirmation: the user must type the
    target disk's name exactly (for example "sda" or "nvme0n1").
    Anything else — including an empty line — cancels."""
    say("")
    say("To erase %s and install Access OS on it, type the disk "
        "name exactly: %s" % (disk.path, disk.name))
    answer = _readline("Type %s to confirm, anything else cancels: "
                       % disk.name)
    return answer == disk.name
