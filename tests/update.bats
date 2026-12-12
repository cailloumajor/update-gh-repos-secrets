#!/usr/bin/env bats

setup() {
    script="$BATS_TEST_DIRNAME/../update.sh"
    export PATH="$BATS_TEST_DIRNAME/mocks:$PATH"
    [[ $(command -v gh) == "$BATS_TEST_DIRNAME/mocks/gh" ]]
    export SECRET_NAME=TARGET DRY_RUN=false
    export calls="$BATS_TEST_TMPDIR/calls" expected="$BATS_TEST_TMPDIR/value"
    unset GH_TOKEN GITHUB_TOKEN EXPECTED_GH_TOKEN
    unset SECRET_VALUE SECRET_VALUE_FILE FILTER_SECRET_NAME FAIL
}

@test "defaults to the target name and ignores partial matches" {
    export SECRET_VALUE=dummy
    printf dummy > "$expected"
    run "$script"
    [ "$status" -eq 0 ]
    diff -u <(printf 'org/one\norg/two\n') "$calls"
}

@test "filters by a different secret and preserves multiline input" {
    export FILTER_SECRET_NAME=FILTER SECRET_VALUE_FILE="$expected"
    printf 'BEGIN TEST\r\nfake\r\nEND TEST\r\n' > "$expected"
    run "$script"
    [ "$status" -eq 0 ]
    diff -u <(printf 'org/one\norg/two\n') "$calls"
    [[ $output != *fake* ]]
}

@test "dry run lists matches without a value or writes" {
    export DRY_RUN=true FILTER_SECRET_NAME=FILTER
    run "$script"
    [ "$status" -eq 0 ]
    [[ $output == *'2 repositories matched FILTER'* ]]
    [[ $output == *org/one* && $output == *org/two* && $output != *org/skip* ]]
    [ ! -e "$calls" ]
}

@test "dry run skips reading the file" {
    export DRY_RUN=true SECRET_VALUE_FILE="$expected"
    run "$script"
    [ "$status" -eq 0 ]
    [ ! -e "$calls" ]
}

@test "rejects invalid dry run flags" {
    export DRY_RUN=invalid SECRET_VALUE=dummy
    run "$script"
    [ "$status" -ne 0 ]
    [[ $output == *'Invalid DRY_RUN'* ]]
    [ ! -e "$calls" ]
}

@test "rejects conflicting secret sources" {
    export SECRET_VALUE=dummy SECRET_VALUE_FILE="$expected"
    printf dummy > "$expected"
    run "$script"
    [ "$status" -ne 0 ]
    [[ $output == *'Set only one'* ]]
    [ ! -e "$calls" ]
}

@test "rejects a missing value" {
    run "$script"
    [ "$status" -ne 0 ]
    [ ! -e "$calls" ]
}

@test "rejects a missing file" {
    export SECRET_VALUE_FILE="$expected"
    run "$script"
    [ "$status" -ne 0 ]
    [ ! -e "$calls" ]
}

@test "rejects an empty file" {
    export SECRET_VALUE_FILE="$expected"
    : > "$expected"
    run "$script"
    [ "$status" -ne 0 ]
    [ ! -e "$calls" ]
}

@test "stops when listing secrets fails" {
    export FAIL="read" SECRET_VALUE=dummy
    run "$script"
    [ "$status" -ne 0 ]
    [ ! -e "$calls" ]
}

@test "reports a failed write and continues with the next repository" {
    export FAIL=org/one SECRET_VALUE=dummy
    printf dummy > "$expected"
    run "$script"
    [ "$status" -eq 1 ]
    [[ $output == *'1 writes failed'* ]]
    diff -u <(printf 'org/one\norg/two\n') "$calls"
}

@test "preserves GH_TOKEN for GitHub CLI in CI" {
    export GH_TOKEN=dummy EXPECTED_GH_TOKEN=dummy DRY_RUN=true
    run "$script"
    [ "$status" -eq 0 ]
    [[ $output == *'2 repositories matched TARGET'* ]]
}
