#!/usr/bin/env python3
"""Reads the project board for bin/ai-kit-board-drift.sh and bin/hooks/merge-reminder.sh. Writes nothing to GitHub.
choose_board() is also the board rule of bin/ai-kit-issue-meta.sh, so a list and a card move mean the same board.

  board.py drift <dir> <owner/name> <ai-kit-claim.sh>   open cards whose column does not match the work
  board.py merged <dir> <owner/name> <number|branch>... open cards the merged pull request names; the
                                                        first argument that has a pull request counts
<dir> gives the pinned board (AI_KIT_BOARD_URL, else .branches.board_url in its .ai-kit-setup), "" reads the
marker the repo has committed. Without a pin choose_board() picks the board.
Exit 3: the repo has no board. Exit 1: GitHub could not be read, reason on stderr.
"""
import datetime
import json
import os
import re
import subprocess
import sys
import unicodedata
from collections import Counter

KEYWORD = r"(?:close[sd]?|fix(?:es|ed)?|resolve[sd]?|refs)"
ISSUE = r"(?:https://github\.com/([\w.-]+/[\w.-]+)/issues/|([\w.-]+/[\w.-]+)?#)(\d+)\b"
PLAIN = re.sub(r"\((?!\?)", "(?:", ISSUE)
NAMED = re.compile(
    rf"(?<![\w-]){KEYWORD}:?\s+({PLAIN}(?:(?:\s*,\s*(?:and\s+)?|\s+(?:and|&)\s+)(?:{KEYWORD}:?\s+)?{PLAIN})*)", re.I)
# i2078-table, issue-2078, 2078-x; not a date such as 2026-12-23.
IN_NAME = re.compile(r"(?:^|/)(?:i|issue-?)?(?!\d{4}-\d\d-\d\d)(\d+)(?=-|$)", re.I)
UNSET, ABSENT = "no status", "not on the board"
# GitHub's default columns, for a board that lacks the kit's own. Blocked has none.
STAND_IN = {"Backlog": "Todo", "Next": "Todo", "Doing": "In Progress"}


class Unavailable(Exception):
    pass


def nodes(parent, key):
    return [n for n in ((parent or {}).get(key) or {}).get("nodes") or [] if n]


def graphql(query):
    run = subprocess.run(["gh", "api", "graphql", "-f", "query=" + query], capture_output=True, text=True,
                         env={**os.environ, "GH_HOST": "github.com"})
    # gh exits 1 on a partial answer too, for example when a number is a pull request.
    try:
        data = json.loads(run.stdout).get("data")
    except ValueError:
        data = None
    if not data:
        raise Unavailable((run.stderr.strip().splitlines() or ["no answer from GitHub"])[0])
    return data


def repository(slug):
    owner, name = slug.split("/")
    return f"repository(owner:{json.dumps(owner)},name:{json.dumps(name)})"


STATUS = 'status:fieldValueByName(name:"Status"){... on ProjectV2ItemFieldSingleSelectValue{name}}'
BOARD = 'id field(name:"Status"){... on ProjectV2SingleSelectField{options{name}}}'
REPO_BOARDS = ("issues(states:OPEN,first:50,orderBy:{field:CREATED_AT,direction:DESC})"
               "{nodes{projectsV2(first:10){nodes{id}}}} projectsV2(first:2){nodes{" + BOARD + "}} "
               'marker:object(expression:"HEAD:.ai-kit-setup"){... on Blob{text}}')
OWN_BOARDS = "projectsV2(first:10){nodes{" + BOARD + "}}"


def columns(project):
    return {o["name"] for o in ((project or {}).get("field") or {}).get("options") or []}


def own_name(status, names):
    """The column that stands for the kit's status on a board with these column names."""
    return status if status in names else STAND_IN.get(status, status)


def kit_name(column):
    """The kit's status a column stands for, the name itself when it is no stand-in. Todo stands for both Backlog
    and Next; it reads as Backlog, the first in STAND_IN, because a card there may still need triage."""
    return next((status for status, name in STAND_IN.items() if name == column), column)


def choose_board(repo, issue, status):
    """The id of the board a card of this repo belongs on, "" when there is none: the board the issue is on,
    else the one most of the newest open issues are on, else the only linked one. A board known to lack the
    column named by status and its stand-in is passed over while another one is left; one known to have the
    column itself goes before a stand-in."""
    counts = Counter(p["id"] for n in nodes(repo, "issues") for p in nodes(n, "projectsV2"))
    own, linked = nodes(issue, "projectsV2"), nodes(repo, "projectsV2")
    known = {p.get("id"): columns(p)
             for p in [i.get("project") or {} for i in nodes(issue, "projectItems")] + own + linked if "field" in p}
    candidates = (sorted((p["id"] for p in own), key=lambda p: -counts[p]) + [p for p, _ in counts.most_common()]
                  + ([linked[0]["id"]] if len(linked) == 1 else []))
    fits = [p for p in candidates if not status or p not in known or own_name(status, known[p]) in known[p]]
    exact = [p for p in fits if status in known.get(p, ())] if fits and fits[0] in known else []
    return (exact or fits or candidates or [""])[0]


class Boards:
    """The board per card for one repo, and what those boards hold."""

    def __init__(self, slug, data, directory):
        self.slug, self.repo, self.read = slug, data or {}, {}
        url, self.pinned = os.environ.get("AI_KIT_BOARD_URL", ""), None
        try:
            if not url and directory:
                with open(os.path.join(directory, ".ai-kit-setup")) as marker:
                    url = (json.load(marker).get("branches") or {}).get("board_url") or ""
            elif not url:
                url = (json.loads((self.repo.get("marker") or {})["text"]).get("branches") or {}).get("board_url") or ""
        except (OSError, ValueError, KeyError):
            pass
        pin = re.fullmatch(r"https://github\.com/(?:orgs|users)/([\w.-]+)/projects/(\d+)/?", url)
        if pin:
            found = graphql(f"query{{pin:repositoryOwner(login:{json.dumps(pin[1])})"
                            f"{{... on ProjectV2Owner{{projectV2(number:{pin[2]}){{id}}}}}}}}")
            self.pinned = ((found.get("pin") or {}).get("projectV2") or {}).get("id")
            if not self.pinned:
                raise Unavailable(f"pinned board {url} not found")

    def of(self, issue):
        """The board on which `ai-kit-issue-meta.sh <issue> --status Doing` moves this card."""
        return self.pinned or choose_board(self.repo, issue, "Doing")

    def ids(self):
        if self.pinned:
            return [self.pinned]
        found = [p["id"] for n in nodes(self.repo, "issues") for p in nodes(n, "projectsV2")]
        return list(dict.fromkeys(found)) or [b for b in [self.of(None)] if b]

    def started(self, board):
        """({number: (column, issue)} of the repo's open cards past the first column, its column names).
        The first column, Backlog or Todo, can hold hundreds of cards and is never read."""
        if board in self.read:
            return self.read[board]
        found, names, after = {}, set(), ""
        while True:
            project = graphql(
                f"query{{node(id:{json.dumps(board)}){{... on ProjectV2{{{BOARD} items(first:100{after},"
                f'query:"repo:{self.slug} is:open is:issue -status:Backlog,Todo"){{pageInfo{{hasNextPage endCursor}} '
                f"nodes{{content{{... on Issue{{number subIssuesSummary{{total}} {OWN_BOARDS}}}}} {STATUS}}}}}}}}}}}"
            ).get("node") or {}
            names |= columns(project)
            for item in nodes(project, "items"):
                card = item.get("content") or {}
                if card.get("number"):
                    found[card["number"]] = ((item.get("status") or {}).get("name") or UNSET, card)
            page = (project.get("items") or {}).get("pageInfo") or {}
            if not page.get("hasNextPage"):
                break
            after = f",after:{json.dumps(page['endCursor'])}"
        self.read[board] = found, names
        return self.read[board]

    def column(self, card):
        """The card's column on its board; None when the repo has no board."""
        board = self.of(card)
        if not board:
            return None
        for item in nodes(card, "projectItems"):
            if (item.get("project") or {}).get("id") == board:
                return (item.get("status") or {}).get("name") or UNSET
        if all(p["id"] != board for p in nodes(card, "projectsV2")):
            return ABSENT
        # projectItems hides a card on a board of another owner; the board itself lists it.
        found, names = self.started(board)
        return found[card["number"]][0] if card["number"] in found else own_name("Backlog", names)


def quoted(title):
    """A title by someone else as one short quoted piece of text."""
    title = "".join(c for c in " ".join(title.split()) if unicodedata.category(c)[0] != "C").replace('"', "'")
    return f'"{title if len(title) <= 80 else title[:77] + "..."}"'


def open_cards(wanted, boards):
    """(slug, number, quoted title, column) of each wanted (slug, number) that is an open issue of a repo with a
    board. boards: {slug: Boards} already read; another repo in wanted is added."""
    wanted = sorted(wanted)
    if not wanted:
        return
    others = sorted({slug for slug, _ in wanted} - set(boards))
    data = graphql("query{" + " ".join(
        [f"c{i}:{repository(slug)}{{issue(number:{number}){{number title state projectItems(first:10)"
         f"{{nodes{{project{{{BOARD}}} {STATUS}}}}} {OWN_BOARDS}}}}}" for i, (slug, number) in enumerate(wanted)]
        + [f"r{i}:{repository(slug)}{{{REPO_BOARDS}}}" for i, slug in enumerate(others)]) + "}")
    for i, slug in enumerate(others):
        try:
            boards[slug] = Boards(slug, data.get(f"r{i}"), "")
        except Unavailable:
            boards[slug] = None
    for i, (slug, number) in enumerate(wanted):
        card = (data.get(f"c{i}") or {}).get("issue")
        if card and card["state"] == "OPEN":
            column = boards[slug].column(card) if boards[slug] else "column unknown"
            if column:
                yield slug, number, quoted(card["title"]), column


def issues(text, own):
    """The (slug, number) of every issue reference in the text."""
    return {((m[1] or m[2] or own).lower(), int(m[3])) for m in re.finditer(ISSUE, text)}


def scoped_lines(body):
    """Lines of a pull request body outside comments, code fences and an "Out of scope" section."""
    out = fence = False
    for line in re.sub(r"<!--.*?-->", "", body or "", flags=re.S).splitlines():
        if re.match(r"\s*(```|~~~)", line):
            fence = not fence
        elif not fence:
            label = re.match(r"\s*(?:#+\s+|\*\*|(?=(?:out of|buiten) scope\b))\W*(.*)", line, re.I)
            if label:
                out = bool(re.match(r"(out of|buiten) scope\b", label[1], re.I))
            if not out:
                yield re.sub(r"^\s*(?:[-+*]|\d+[.)])\s+|\*", "", line).strip()


def worktrees(directory):
    """(name, branch) per worktree; the first one is the main checkout."""
    listing = subprocess.run(["git", "-C", directory, "worktree", "list", "--porcelain"], capture_output=True, text=True)
    for record in listing.stdout.strip().split("\n\n"):
        fields = dict(line.partition(" ")[::2] for line in record.splitlines())
        if "prunable" not in fields:
            yield os.path.basename(fields.get("worktree", "")), fields.get("branch", "").replace("refs/heads/", "", 1)


def claimed(script, directory):
    """Issue numbers in the claims of live sessions on this project; None when the claims cannot be read."""
    env = {k: v for k, v in os.environ.items() if k != "AI_KIT_SESSION_ID"}
    run = subprocess.run([script, "live"], capture_output=True, text=True, env=env)
    if run.returncode:
        return None
    common = os.path.realpath(subprocess.run(
        ["git", "-C", directory, "rev-parse", "--path-format=absolute", "--git-common-dir"],
        capture_output=True, text=True).stdout.strip())
    found = set()
    for line in run.stdout.splitlines():
        root, cwd, owns = (line.split("\x1f") + ["", ""])[:3]
        if os.path.realpath(root or cwd) == os.path.dirname(common):
            for name in re.split(r"[\s,]+", owns) + [os.path.basename(cwd)]:
                found |= {int(n) for n in re.findall(r"#(\d+)|/issues/(\d+)", name) for n in n if n}
                found |= {int(n) for n in IN_NAME.findall(name.rpartition(":")[2])}
            found |= {int(n) for n in re.findall(r"\bissue[ -]?(\d+)", owns, re.I)}
    return found


def merged_pulls(slug):
    """(data of the repo with its boards and open pull requests, pull requests merged in the last 7 days)."""
    since = datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=7)
    search = json.dumps(f"repo:{slug} is:pr is:merged merged:>={since:%Y-%m-%dT%H:%M:%SZ}")
    repo, pulls, after = None, [], ""
    extra = (f"{repository(slug)}{{{REPO_BOARDS} pullRequests(states:OPEN,first:100)"
             f"{{nodes{{title body headRefName}}}}}}")
    while True:
        data = graphql(f"query{{search(type:ISSUE,first:100{after},query:{search})"
                       f"{{pageInfo{{hasNextPage endCursor}} nodes{{... on PullRequest{{number body}}}}}} {extra}}}")
        repo, extra = repo or data.get("repository") or {}, ""
        pulls += nodes(data, "search")
        page = (data.get("search") or {}).get("pageInfo") or {}
        if not page.get("hasNextPage"):
            return repo, pulls
        after = f",after:{json.dumps(page['endCursor'])}"


def drift(directory, slug, claim_script):
    repo, pulls = merged_pulls(slug)
    boards = Boards(slug, repo, directory)
    if not boards.ids():
        sys.exit(3)
    evidence, strong = {}, set()
    for pull in sorted(pulls, key=lambda p: p["number"]):
        for line in scoped_lines(pull["body"]):
            match = NAMED.match(line)
            # A keyword holds for the numbers after it, up to the next keyword.
            for part in re.split(rf"(?={KEYWORD}:?\s)", match[0], flags=re.I) if match else ():
                for number in (n for s, n in issues(part, slug) if s == slug):
                    evidence.setdefault(number, []).append(f"merged PR #{pull['number']}")
                    if not part.lower().startswith("refs"):
                        strong.add(number)
    trees = list(worktrees(directory))
    for name, branch in trees[1:]:
        for kind, text in (("worktree", name), ("branch", branch)):
            for number in IN_NAME.findall(text):
                evidence.setdefault(int(number), []).append(f"{kind} {text}")
                strong.add(int(number))

    planned = {"Next"} | {own_name("Next", boards.started(board)[1]) for board in boards.ids()}
    for _, number, title, column in open_cards({(slug, n) for n in evidence}, {slug: boards}):
        # refs alone means a part landed; the rest may be on Next on purpose.
        if column in ("Backlog", UNSET, ABSENT) or column in planned and number in strong:
            print(f"#{number} {title} ({column}): {', '.join(dict.fromkeys(evidence[number]))}")

    active = claimed(claim_script, directory)
    if active is None:
        return
    for text in [t for tree in trees for t in tree] + [p["headRefName"] for p in nodes(repo, "pullRequests")]:
        active |= {int(n) for n in IN_NAME.findall(text)}
    for pull in nodes(repo, "pullRequests"):
        active |= {n for s, n in issues(f"{pull['title']}\n{pull['body']}", slug) if s == slug}
    idle = sorted(n for board in boards.ids() for n, (column, card) in boards.started(board)[0].items()
                  if column == own_name("Doing", boards.started(board)[1]) and boards.of(card) == board and n not in active
                  and not (card.get("subIssuesSummary") or {}).get("total"))
    if idle:
        print(f"On Doing without a live session, worktree or open PR: {len(idle)} ({', '.join(f'#{n}' for n in idle)}). "
              "Not an error, check whether they still run.")


def merged(directory, slug, *targets):
    fields = "number state title body"
    for target in targets:
        if target.isdigit():
            pull = f"pullRequest(number:{target}){{{fields}}}"
        else:
            pull = (f"pullRequests(headRefName:{json.dumps(target)},first:1,"
                    f"orderBy:{{field:CREATED_AT,direction:DESC}}){{nodes{{{fields}}}}}")
        data = graphql(f"query{{{repository(slug)}{{{pull} {REPO_BOARDS}}}}}")
        repo = data.get("repository") or {}
        found = repo.get("pullRequest") if target.isdigit() else next(iter(nodes(repo, "pullRequests")), None)
        if found:
            break
    if not found or found["state"] != "MERGED":
        return
    text = "\n".join([found["title"], *scoped_lines(found["body"])])
    wanted = set().union(*(issues(match[1], slug) for match in NAMED.finditer(text)))
    if not wanted:
        return
    listed = [f"{'' if s == slug else s}#{number} {title} ({column})"
              for s, number, title, column in open_cards(wanted, {slug: Boards(slug, repo, directory)})]
    if listed:
        print(f"PR #{found['number']} is merged and names cards that are still open: {'; '.join(listed)}.")


if __name__ == "__main__":
    try:
        {"drift": drift, "merged": merged}[sys.argv[1]](*sys.argv[2:])
    except Unavailable as error:
        sys.exit(str(error))
