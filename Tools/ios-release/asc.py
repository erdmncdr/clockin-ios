#!/usr/bin/env python3
"""App Store Connect API for Clockin's TestFlight builds, without a browser sign-in.

Key:    ~/.appstoreconnect/private_keys/AuthKey_<KEYID>.p8 (the only one there, or ASC_KEY_ID).
Issuer: ASC_ISSUER_ID, else the one line in ~/.appstoreconnect/issuer_id, else none,
        which only works for an individual key.
Neither the key nor the token is printed.

  asc.py builds [N]                 latest N builds with processing and beta states
  asc.py groups                     beta groups and their ids
  asc.py notes BUILD en.txt tr.txt  set What to Test (en-US and tr)
  asc.py add BUILD GROUP            add the build to a beta group (name or id)
  asc.py review BUILD               submit the build for beta review
  asc.py get PATH                   raw GET, e.g. /v1/apps
"""
import base64, glob, json, os, subprocess, sys, time, urllib.error, urllib.parse, urllib.request

APP_ID = "6811702631"
HOST = "https://api.appstoreconnect.apple.com"


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def key_file():
    folder = os.path.expanduser("~/.appstoreconnect/private_keys")
    wanted = os.environ.get("ASC_KEY_ID")
    files = sorted(glob.glob(os.path.join(folder, f"AuthKey_{wanted or '*'}.p8")))
    if len(files) != 1:
        sys.exit(f"Expected one key in {folder}, found {len(files)}; set ASC_KEY_ID.")
    return files[0], os.path.basename(files[0])[len("AuthKey_"):-len(".p8")]


def issuer():
    value = os.environ.get("ASC_ISSUER_ID")
    if value:
        return value.strip()
    path = os.path.expanduser("~/.appstoreconnect/issuer_id")
    return open(path).read().strip() or None if os.path.exists(path) else None


def raw_signature(der):
    # DER ECDSA-Sig-Value -> r || s, 32 bytes each, as ES256 wants.
    def read_int(at):
        assert der[at] == 0x02
        length = der[at + 1]
        value = der[at + 2:at + 2 + length].lstrip(b"\x00")
        return value.rjust(32, b"\x00"), at + 2 + length
    start = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    r, after = read_int(start)
    s, _ = read_int(after)
    return r + s


def token():
    path, key_id = key_file()
    now = int(time.time())
    claims = {"iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
    iss = issuer()
    if iss:
        claims["iss"] = iss
    else:
        claims["sub"] = "user"
    head = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    signing = f"{b64(json.dumps(head).encode())}.{b64(json.dumps(claims).encode())}"
    signed = subprocess.run(["openssl", "dgst", "-sha256", "-sign", path],
                            input=signing.encode(), capture_output=True)
    if signed.returncode != 0:
        sys.exit("openssl could not sign with the key.")
    return f"{signing}.{b64(raw_signature(signed.stdout))}"


def call(method, path, body=None):
    request = urllib.request.Request(HOST + path, method=method,
                                     data=json.dumps(body).encode() if body is not None else None)
    request.add_header("Authorization", "Bearer " + token())
    if body is not None:
        request.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            text = response.read().decode()
            return json.loads(text) if text else {}
    except urllib.error.HTTPError as error:
        detail = error.read().decode()
        try:
            detail = "; ".join(f"{e.get('code')}: {e.get('detail')}" for e in json.loads(detail)["errors"])
        except Exception:
            detail = detail[:300]
        sys.exit(f"{method} {path.split('?')[0]} -> HTTP {error.code}: {detail}")


def query(**fields):
    return "?" + urllib.parse.urlencode(fields, safe="[],")


def builds(limit=5):
    data = call("GET", "/v1/builds" + query(**{
        "filter[app]": APP_ID, "sort": "-uploadedDate", "limit": limit,
        "include": "buildBetaDetail,betaAppReviewSubmission,preReleaseVersion",
        "fields[builds]": "version,uploadedDate,processingState,expired,expirationDate,"
                          "buildBetaDetail,betaAppReviewSubmission,preReleaseVersion"}))
    extra = {(i["type"], i["id"]): i.get("attributes", {}) for i in data.get("included", [])}
    rows = []
    for build in data["data"]:
        def related(name):
            link = build["relationships"].get(name, {}).get("data")
            return extra.get((link["type"], link["id"]), {}) if link else {}
        a = build["attributes"]
        rows.append({"id": build["id"], "version": related("preReleaseVersion").get("version"),
                     "build": a["version"], "uploaded": a["uploadedDate"],
                     "processing": a["processingState"], "expired": a["expired"],
                     "expires": a.get("expirationDate"),
                     "internal": related("buildBetaDetail").get("internalBuildState"),
                     "external": related("buildBetaDetail").get("externalBuildState"),
                     "review": related("betaAppReviewSubmission").get("betaReviewState")})
    return rows


def build_id(number):
    data = call("GET", "/v1/builds" + query(**{"filter[app]": APP_ID, "filter[version]": number}))
    if len(data["data"]) != 1:
        sys.exit(f"Build {number}: {len(data['data'])} matches.")
    return data["data"][0]["id"]


def groups():
    data = call("GET", "/v1/betaGroups" + query(**{"filter[app]": APP_ID}))
    return [{"id": g["id"], "name": g["attributes"]["name"],
             "internal": g["attributes"]["isInternalGroup"],
             "allBuilds": g["attributes"].get("hasAccessToAllBuilds")} for g in data["data"]]


def set_notes(number, files):
    bid = build_id(number)
    existing = call("GET", f"/v1/builds/{bid}/betaBuildLocalizations")["data"]
    by_locale = {e["attributes"]["locale"]: e["id"] for e in existing}
    for locale, path in files.items():
        text = open(path, encoding="utf-8").read().strip()
        if locale in by_locale:
            call("PATCH", f"/v1/betaBuildLocalizations/{by_locale[locale]}",
                 {"data": {"type": "betaBuildLocalizations", "id": by_locale[locale],
                           "attributes": {"whatsNew": text}}})
        else:
            call("POST", "/v1/betaBuildLocalizations",
                 {"data": {"type": "betaBuildLocalizations",
                           "attributes": {"locale": locale, "whatsNew": text},
                           "relationships": {"build": {"data": {"type": "builds", "id": bid}}}}})
        print(f"{locale}: What to Test saved ({len(text)} characters)")


def add_to_group(number, wanted):
    match = [g for g in groups() if wanted in (g["id"], g["name"])]
    if len(match) != 1:
        sys.exit(f"Group {wanted!r}: {len(match)} matches.")
    call("POST", f"/v1/betaGroups/{match[0]['id']}/relationships/builds",
         {"data": [{"type": "builds", "id": build_id(number)}]})
    print(f"Build {number} added to {match[0]['name']}")


def submit_review(number):
    call("POST", "/v1/betaAppReviewSubmissions",
         {"data": {"type": "betaAppReviewSubmissions",
                   "relationships": {"build": {"data": {"type": "builds", "id": build_id(number)}}}}})
    print(f"Build {number} submitted for beta review")


def main(args):
    if not args:
        sys.exit(__doc__)
    command, rest = args[0], args[1:]
    if command == "builds":
        for row in builds(int(rest[0]) if rest else 5):
            print(json.dumps(row, ensure_ascii=False))
    elif command == "groups":
        for row in groups():
            print(json.dumps(row, ensure_ascii=False))
    elif command == "notes" and len(rest) == 3:
        set_notes(rest[0], {"en-US": rest[1], "tr": rest[2]})
    elif command == "add" and len(rest) == 2:
        add_to_group(rest[0], rest[1])
    elif command == "review" and len(rest) == 1:
        submit_review(rest[0])
    elif command == "get" and len(rest) == 1:
        print(json.dumps(call("GET", rest[0]), indent=1, ensure_ascii=False)[:6000])
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
