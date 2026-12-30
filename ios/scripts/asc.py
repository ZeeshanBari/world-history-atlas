"""Talks to App Store Connect. Needs ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH.

  asc.py prepare     register the app's identifier, check the app record, print the team ID
  asc.py testers     make an internal TestFlight group that gets every build, with the account holder in it
"""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request
import jwt

BUNDLE = "com.zeeshanbari.historyatlas"
API = "https://api.appstoreconnect.apple.com/v1/"


def call(method, path, body=None, **query):
    now = int(time.time())
    token = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
                       open(os.environ["ASC_KEY_PATH"]).read(), algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"]})
    url = API + path + ("?" + urllib.parse.urlencode(query) if query else "")
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            text = r.read()
            return json.loads(text) if text else {}
    except urllib.error.HTTPError as e:
        errors = json.loads(e.read() or b"{}").get("errors", [])
        raise RuntimeError(f"{method} {path}: {e.code} " + "; ".join(x.get("detail", "") for x in errors)) from None


def app_record():
    return next((a for a in call("GET", "apps", **{"filter[bundleId]": BUNDLE})["data"] if a["attributes"]["bundleId"] == BUNDLE), None)


def prepare():
    ids = call("GET", "bundleIds", **{"filter[identifier]": BUNDLE})["data"]
    item = next((b for b in ids if b["attributes"]["identifier"] == BUNDLE), None)
    if not item:
        item = call("POST", "bundleIds", {"data": {"type": "bundleIds", "attributes": {"identifier": BUNDLE, "name": "World History Atlas", "platform": "IOS"}}})["data"]
        print("Registered " + BUNDLE, file=sys.stderr)
    if not app_record():
        sys.exit("::error::There is no app record yet. In App Store Connect choose Apps, +, New App, and pick the bundle ID " + BUNDLE)
    print(os.environ.get("APPLE_TEAM_ID") or item["attributes"]["seedId"])


def testers():
    app = app_record()["id"]
    groups = call("GET", "betaGroups", **{"filter[app]": app, "filter[isInternalGroup]": "true"})["data"]
    if groups:
        group = groups[0]["id"]
    else:
        group = call("POST", "betaGroups", {"data": {"type": "betaGroups", "attributes": {"name": "Internal", "isInternalGroup": True, "hasAccessToAllBuilds": True},
                     "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})["data"]["id"]
    if call("GET", f"betaGroups/{group}/betaTesters", limit=1)["data"]:
        return
    owner = call("GET", "users", **{"filter[roles]": "ACCOUNT_HOLDER"})["data"][0]["attributes"]
    call("POST", "betaTesters", {"data": {"type": "betaTesters", "attributes": {"email": owner["username"], "firstName": owner["firstName"], "lastName": owner["lastName"]},
         "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group}]}}}})
    print("The account holder is now a tester")


{"prepare": prepare, "testers": testers}[sys.argv[1]]()
