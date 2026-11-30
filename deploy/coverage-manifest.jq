# Aggregate restic's NDJSON listing of /srv/datasets into the report the
# dashboard reads. A dataset is a directory under /srv/datasets/; a file
# sitting directly in it is not one (same rule as listDatasets in the app).
#
# Invoked by write_coverage_manifest in scripts/um790-backup.sh as
#
#   restic ls --recursive --json <snap> /srv/datasets \
#     | jq --arg id <snap> --arg short <short_id> --arg time <time> \
#          -c -f /app/deploy/coverage-manifest.jq
#
# SYNC: the dashboard repo carries this same file at
# backup-dash/deploy/coverage-manifest.jq, with a fixture-based test. Edit both or
# the two sides disagree about the schema with nothing to notice it.
. as $all
| [
    $all[]
    | select(.type == "file" and (.path | startswith("/srv/datasets/")))
    | select(.path | ltrimstr("/srv/datasets/") | contains("/"))
    | .name = (.path | ltrimstr("/srv/datasets/") | split("/")[0])
  ] as $files
| [
    $all[]
    | select(.type == "dir" and (.path | startswith("/srv/datasets/")))
    | .path | ltrimstr("/srv/datasets/") | split("/")[0]
  ] as $dirnames
| ($files
   | group_by(.name)
   | map({name: .[0].name,
          path: ("/srv/datasets/" + .[0].name),
          items: length,
          bytes: (map(.size) | add)})) as $measured
| ([$dirnames[], ($measured[] | .name)] | unique) as $names
| [$names[] | . as $n
   | ($measured[] | select(.name == $n))
     // {name: $n, path: ("/srv/datasets/" + $n), items: 0, bytes: 0}] as $datasets
| {
    version: 1,
    source: "pipeline",
    root: "/srv",
    datasets_root: "/srv/datasets",
    snapshot: {id: $id, short_id: $short, time: $time},
    datasets: $datasets,
    totals: {
      items: ($datasets | map(.items) | add // 0),
      bytes: ($datasets | map(.bytes) | add // 0)
    }
  }
