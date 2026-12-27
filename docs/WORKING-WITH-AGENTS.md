# Working with AI agents

Most of this code was typed by AI coding agents, Claude Code and Codex,
often in parallel sessions. My time went to direction, taste and checking.
These are the habits that made it hold together.

## A few documents every agent reads first

| Document | Holds |
|---|---|
| Project | Vision, settled decisions, art direction, architecture. Durable |
| Worklog | One dated entry per session: goal, decisions, changes, verification, next step |
| Launch | The ledger of what is live: payments, distribution, releases |
| Release, Stores, Support | Runbooks |

An agent starts by reading the project document and the latest worklog
entry. That is the whole handoff between sessions, and between different
tools. The originals stay private because they name customers; this
repository's docs are written from them.

## Rules that earned their place

- **Do not re-litigate settled decisions.** The name, the art style and
  the feel of the cord are closed. "The rope physics feel is sacred. Tune
  only when asked."
- **Mirror, never invent.** The website's charms are copied from the
  app's source. The Windows app imports the website's physics. Nothing is
  redrawn from memory.
- **Check it the way a user meets it.** Render the charm to a PNG and
  look. Step the physics headlessly and read the numbers. Launch the
  packaged app with the build folder moved away.
- **Say what was not verified.** Every worklog entry separates what was
  checked from what was assumed. "Unverified on real hardware" is an
  acceptable sentence; a confident guess is not.
- **Scripts refuse; they do not remind.** The release script and the
  pre-push hook stop on a missing step. A rule that lives only in a
  document gets skipped, by people and by models.

## Where the agent stops

Agents draft; I send. Support replies, refunds, store submissions, pushes
and anything that spends money or speaks for me wait for a yes. The
release script is run by me, not by an agent.

## A mistake worth keeping

During launch an agent polled the live site so eagerly that the host's
firewall blocked it, and it reported a global outage. The site was fine.
An agent's observation is taken through its own tools, and a tool can be
the thing that is broken.

## Art

Image models made the painted charm masters, and the process around them
is the same as for code: a written spec, real references, many rejected
rounds, a log of every prompt and processing step, and a check by eye at
the size the charm is actually shown. The story, with the thirteen
hand-drawn versions that came first, is in the
[README](../README.md#2-design). One cord redesign was rejected so many
times that it was rolled back completely before it was solved.
