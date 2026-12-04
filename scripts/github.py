#!/usr/bin/env python3
"""Fetch what the GitHub widget shows, through the gh CLI (which handles sign-in).

Prints one JSON object: your login, the contribution calendar for the last 20 weeks,
open pull requests you wrote, pull requests waiting for your review, and the unread
notification count. Prints {"error": "..."} if gh is missing or not signed in.
"""
import json, shutil, subprocess, sys

WEEKS = 20
QUERY = """
query {
  viewer {
    login
    contributionsCollection {
      contributionCalendar {
        totalContributions
        weeks { contributionDays { contributionCount contributionLevel } }
      }
    }
    pullRequests(states: OPEN, first: 5, orderBy: {field: UPDATED_AT, direction: DESC}) {
      totalCount
      nodes { title url number repository { nameWithOwner } }
    }
  }
  reviews: search(query: "is:pr is:open review-requested:@me archived:false", type: ISSUE, first: 5) {
    issueCount
    nodes { ... on PullRequest { title url number repository { nameWithOwner } } }
  }
}
"""
LEVELS = {"NONE": 0, "FIRST_QUARTILE": 1, "SECOND_QUARTILE": 2, "THIRD_QUARTILE": 3, "FOURTH_QUARTILE": 4}


def gh_text(*args):
    r = subprocess.run(["gh", *args], capture_output=True, text=True, timeout=30)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip().splitlines()[-1] if r.stderr.strip() else "gh failed")
    return r.stdout


def gh(*args):
    return json.loads(gh_text(*args))


def items(nodes):
    return [{"title": n["title"], "url": n["url"], "repo": n["repository"]["nameWithOwner"], "number": n["number"]}
            for n in nodes if n]


def main():
    if not shutil.which("gh"):
        print(json.dumps({"error": "install"}))
        return
    try:
        data = gh("api", "graphql", "-f", "query=" + QUERY)["data"]
        # --paginate with --jq prints one count per page
        unread = sum(int(x) for x in gh_text("api", "notifications", "--paginate", "--jq", "length").split())
    except RuntimeError as e:
        msg = str(e)
        print(json.dumps({"error": "login" if "auth" in msg.lower() or "login" in msg.lower() else msg}))
        return
    except Exception as e:
        print(json.dumps({"error": str(e)}))
        return
    v = data["viewer"]
    cal = v["contributionsCollection"]["contributionCalendar"]
    weeks = [[LEVELS.get(d["contributionLevel"], 0) for d in w["contributionDays"]] for w in cal["weeks"][-WEEKS:]]
    print(json.dumps({
        "login": v["login"],
        "total": cal["totalContributions"],
        "weeks": weeks,
        "prs": {"count": v["pullRequests"]["totalCount"], "items": items(v["pullRequests"]["nodes"])},
        "reviews": {"count": data["reviews"]["issueCount"], "items": items(data["reviews"]["nodes"])},
        "unread": unread,
    }))


if __name__ == "__main__":
    main()
