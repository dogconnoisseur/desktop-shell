#!/usr/bin/env python3
"""GitHub for the shell, through the gh CLI (which handles sign-in): what needs you, for the
island's dashboard (pull requests waiting for your review, unread notifications), and your
contributions, for the desktop gadget.

Prints one JSON object: {"login", "total", "weeks": [[level 0-4] x 7 per week, last 20 weeks],
"reviews": {"count", "items": [{title, url, repo, number}]}, "unread"}, or
{"error": "install" | "login" | "..."} if gh is missing or not signed in.
"""
import json, shutil, subprocess

WEEKS = 20
LEVELS = {"NONE": 0, "FIRST_QUARTILE": 1, "SECOND_QUARTILE": 2, "THIRD_QUARTILE": 3, "FOURTH_QUARTILE": 4}
QUERY = """
query {
  viewer {
    login
    contributionsCollection {
      contributionCalendar {
        totalContributions
        weeks { contributionDays { contributionLevel } }
      }
    }
  }
  reviews: search(query: "is:pr is:open review-requested:@me archived:false", type: ISSUE, first: 5) {
    issueCount
    nodes { ... on PullRequest { title url number repository { nameWithOwner } } }
  }
}
"""


def gh_text(*args):
    r = subprocess.run(["gh", *args], capture_output=True, text=True, timeout=30)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip().splitlines()[-1] if r.stderr.strip() else "gh failed")
    return r.stdout


def items(nodes):
    return [{"title": n["title"], "url": n["url"], "repo": n["repository"]["nameWithOwner"], "number": n["number"]}
            for n in nodes if n]


def main():
    if not shutil.which("gh"):
        print(json.dumps({"error": "install"}))
        return
    try:
        data = json.loads(gh_text("api", "graphql", "-f", "query=" + QUERY))["data"]
        # --paginate with --jq prints one count per page
        unread = sum(int(x) for x in gh_text("api", "notifications", "--paginate", "--jq", "length").split())
    except RuntimeError as e:
        msg = str(e)
        print(json.dumps({"error": "login" if "auth" in msg.lower() or "login" in msg.lower() else msg}))
        return
    except Exception as e:
        print(json.dumps({"error": str(e)}))
        return
    cal = data["viewer"]["contributionsCollection"]["contributionCalendar"]
    print(json.dumps({
        "login": data["viewer"]["login"],
        "total": cal["totalContributions"],
        "weeks": [[LEVELS.get(d["contributionLevel"], 0) for d in w["contributionDays"]] for w in cal["weeks"][-WEEKS:]],
        "reviews": {"count": data["reviews"]["issueCount"], "items": items(data["reviews"]["nodes"])},
        "unread": unread,
    }))


if __name__ == "__main__":
    main()
