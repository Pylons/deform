#!/bin/bash
#
# This will run Selenium tests against deformdemo.
# https://github.com/Pylons/deformdemo
#
# This script assumes you have checked out deformdemo to a folder named
# `deformdemo_functional_tests`
# If there is no checkout, then a fresh checkout is made.
# This allows you to check out a particular pull request to test against it.

set -u
set -e
set -x

function cleanup()
{
    kill $SERVER_PID
    # Cleanup locales
    cd ..
    git checkout -- deform/locale/*
}

CLEAN=true

# Add the deform checkout to your PATH, assuming you installed Firefox and
# geckodriver in the same location.
export PATH="${PWD}:$PATH"

# Checkout deformdemo
if [ ! -d deformdemo_functional_tests ] ; then
    git clone https://github.com/Pylons/deformdemo.git deformdemo_functional_tests
fi

# Test against the deformdemo branch that matches the current deform branch
# (e.g. "byebyejquery"), falling back to the default branch if it does not
# exist upstream. This keeps the demo tests in sync with the deform branch
# under test.
# On GitHub Actions a pull request is checked out as a detached merge commit,
# so prefer the PR source branch (GITHUB_HEAD_REF), then the pushed branch
# (GITHUB_REF_NAME), and only then the local branch name.
DEFORM_BRANCH="${GITHUB_HEAD_REF:-${GITHUB_REF_NAME:-}}"
if [ -z "$DEFORM_BRANCH" ] || [ "${DEFORM_BRANCH%/merge}" != "$DEFORM_BRANCH" ] ; then
    DEFORM_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo main)
fi
if [ "$DEFORM_BRANCH" = "HEAD" ] ; then
    DEFORM_BRANCH=main
fi
echo "Testing against deformdemo branch: $DEFORM_BRANCH (if it exists)"
git -C deformdemo_functional_tests fetch origin >/dev/null 2>&1 || true
git -C deformdemo_functional_tests checkout "$DEFORM_BRANCH" >/dev/null 2>&1 \
    || git -C deformdemo_functional_tests checkout main >/dev/null 2>&1 \
    || true

# Locales are needed for deformdemo tests
./i18n.sh

# We need to reinstall deform with translations included
pip install -e .

# Let's go for the demo
cd deformdemo_functional_tests
pip install -e .
pip freeze

# Run test server
pserve demo.ini &

SERVER_PID=$!

# Even if tests crash make sure we quit pserve
trap cleanup EXIT

# Run functional test suite against test server
pytest "$@"

exit 0
