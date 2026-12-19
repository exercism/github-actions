#!/usr/bin/env bash
set -eo pipefail

skipped_exercises() {
  jq -r '.exercises | ("concept", "practice") as $type | .[$type][]? |
    select(.status == "deprecated" or .status == "wip") | "exercises/\($type)/\(.slug)"' | sort
}

# HEAD is GitHub's merge of the PR into the base branch, and its first parent is the base branch
exercises_to_test() {
  {
    # An exercise can go live with a change to config.json alone
    comm -23 <(git show HEAD^1:config.json | skipped_exercises) <(skipped_exercises < config.json)

    git -c core.quotePath=false diff --name-only --no-renames HEAD^1 HEAD -- \
      exercises/concept exercises/practice \
      ':(exclude,glob)exercises/*/*/.docs/**' \
      ':(exclude,glob)exercises/*/*/.approaches/**' \
      ':(exclude,glob)exercises/*/*/.articles/**' |
      cut -d/ -f1-3
  } | sort -u |
    while read -r path; do
      # A deleted exercise is still in the diff
      if [[ ! -d "$path" ]]; then continue; fi

      slug=$(basename "$path")
      status=$(jq -r --arg slug "$slug" '.exercises | (.concept, .practice)[]? | select(.slug == $slug).status // empty' config.json)
      if [[ "$status" == deprecated || "$status" == wip ]]; then
        echo "SKIP: $slug ($status)" >&2
      else
        echo "$path"
      fi
    done
}

# Match files by name, then by extension. Any examples left over are helper files,
# unless they are named as another example (such as Bowling.example3.elm).
copy_examples() {
  jq -r '
    def name: split("/") | last;
    def ext: split(".") | last;
    .files | .solution as $solutions | (.exemplar // .example) as $examples |
      [$solutions[] as $solution | $examples[] | select(name == ($solution | name)) | [$solution, .]] as $same_name |
      ($examples - [$same_name[][1]]) as $rest |
      [$solutions - [$same_name[][0]] | group_by(ext)[] | (.[0] | ext) as $ext |
        [., [$rest[] | select(ext == $ext)]] | transpose[] | select(all)] as $same_ext |
      [$rest - [$same_ext[][1]] | .[] | select(name | test("example|exemplar"; "i") | not) |
        [($solutions[0] | sub("[^/]*$"; "")) + name, .]] as $helpers |
      ($same_name + $same_ext + $helpers)[] | @tsv
  ' .meta/config.json |
    while IFS=$'\t' read -r solution example; do cp "$example" "$solution"; done
}

test_exercise() {
  slug=$(basename "$1")
  dir="$RUNNER_TEMP/$slug"
  exec &> "$dir.log"

  cp -R "$1" "$dir"
  cd "$dir"
  copy_examples
  # The image may run as a different user
  chmod -R a+rwX .

  SECONDS=0
  if ! timeout -k 1 "$TIMEOUT_SECONDS" docker run --rm --name "$slug" --stop-timeout 0 --network none --memory 3g \
    -v "$dir:/mnt/exercism-iteration" \
    "$IMAGE" "$slug" /mnt/exercism-iteration/ /mnt/exercism-iteration/; then
    echo "The test runner crashed or hit the $TIMEOUT_SECONDS second limit, after $SECONDS seconds"
    docker kill "$slug" &> /dev/null || true
    exit 1
  fi
  echo "The test runner took $SECONDS seconds"
  jq -e '.status == "pass"' results.json > /dev/null
  touch "$dir.passed"
}

has_test_runner=$(jq '.status.test_runner' config.json)
# 8th has a test runner, but its image isn't published
if [[ "$has_test_runner" != true || "$IMAGE" == exercism/8th-test-runner ]]; then
  echo "This track has no live test runner, so there is nothing to check"
  exit 0
fi

changed=$(exercises_to_test)
if [[ -z "$changed" ]]; then
  echo "No exercises to test"
  exit 0
fi
mapfile -t exercises <<< "$changed"

docker pull --quiet "$IMAGE"

# Test runners use several cores each, so one per core makes slow ones time out
for exercise in "${exercises[@]}"; do
  while (($(jobs -rp | wc -l) * 2 >= $(nproc))); do wait -n || true; done
  test_exercise "$exercise" &
done
wait

failed=0
for exercise in "${exercises[@]}"; do
  slug=$(basename "$exercise")
  dir="$RUNNER_TEMP/$slug"
  if [[ -f "$dir.passed" ]]; then
    echo "PASS: $slug"
    continue
  fi

  failed=1
  echo "::error::$slug did not pass on the test runner"
  cat "$dir.log"
  if [[ -f "$dir/results.json" ]]; then
    jq -r '"Status: \(.status)", (.message // empty), (.tests[]? | select(.status != "pass") | "\(.status | ascii_upcase): \(.name)\n\(.message // "")")' "$dir/results.json" || true
  fi
done
exit "$failed"
