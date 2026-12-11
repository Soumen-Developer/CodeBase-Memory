#!/usr/bin/env bash
# Sync Soumen-Developer/CodeBase-Memory fork with upstream (DeusData/codebase-memory-mcp)
# Uses merge strategy to preserve local branding commits

set -euo pipefail

REPO_DIR="/Users/infoadalovelacetechnologies.com/Downloads/codebase-memory-mcp-personal"
UPSTREAM="upstream"
ORIGIN="origin"
MAIN_BRANCH="main"

cd "$REPO_DIR"

echo "=== Fork Sync Started: $(date) ==="

# 1. Stash any uncommitted changes
if ! git diff --quiet || ! git diff --cached --quiet; then
    echo "Stashing uncommitted changes..."
    git stash push -m "pre-sync-$(date +%s)" --include-untracked
    STASHED=1
else
    STASHED=0
fi

# 2. Fetch latest from both remotes
echo "Fetching from upstream and origin..."
git fetch "$UPSTREAM" --prune
git fetch "$ORIGIN" --prune

# 3. Identify the local branding commits (in order from oldest to newest)
# These are the personal branding commits on top of the last synced upstream (oldest -> newest).
# NOTE: keep these in sync with `git log upstream/main..main` (oldest first).
LOCAL_COMMITS=(
    "b6a88a2f"  # fix the ui
    "db53bd6c"  # docker fixes
    "2ee3b81b"  # fix fo rth codebase and the docker compose have been added
    "435d61c5"  # chore: restore local customizations after upstream sync (resolved conflicts)
    "4a2ae0ac"  # chore: rebrand to Soumen-Developer/CodeBase-Memory fork
)

UPSTREAM_HEAD=$(git rev-parse "$UPSTREAM/$MAIN_BRANCH")
echo "Upstream HEAD: $UPSTREAM_HEAD"

# 4. Check if already up to date
CURRENT_HEAD=$(git rev-parse HEAD)
if git merge-base --is-ancestor "$UPSTREAM_HEAD" HEAD && git merge-base --is-ancestor HEAD "$UPSTREAM_HEAD"; then
    echo "Already up to date with upstream."
elif git merge-base --is-ancestor "$UPSTREAM_HEAD" HEAD; then
    echo "Local is ahead of upstream (has local commits). Fast-forwarding origin..."
    git push "$ORIGIN" "$MAIN_BRANCH" --force-with-lease
else
    echo "Creating merge commit with upstream changes + local branding..."

    # Create a temporary branch at upstream/main
    TEMP_BRANCH="sync-merge-$(date +%s)"
    git checkout -b "$TEMP_BRANCH" "$UPSTREAM_HEAD"

    # Cherry-pick local commits in order (oldest first)
    for commit in "${LOCAL_COMMITS[@]}"; do
        echo "Cherry-picking $commit..."
        if git cherry-pick "$commit"; then
            echo "  ✓ $commit"
        else
            echo "  ✗ Conflict in $commit - resolving automatically for README.md"
            # For README.md conflicts, prefer our version (local branding)
            if git diff --name-only | grep -q README.md; then
                git checkout --ours README.md
                git add README.md
                git cherry-pick --continue
                echo "  ✓ $commit (README resolved: kept local branding)"
            else
                echo "  ✗ Manual resolution needed for non-README conflicts"
                echo "Run: git cherry-pick --abort"
                git checkout "$MAIN_BRANCH"
                git branch -D "$TEMP_BRANCH"
                exit 1
            fi
        fi
    done

    # Fast-forward main to the merged result
    git checkout "$MAIN_BRANCH"
    git reset --hard "$TEMP_BRANCH"
    git branch -D "$TEMP_BRANCH"

    # Push to origin
    echo "Pushing to origin..."
    git push "$ORIGIN" "$MAIN_BRANCH" --force-with-lease
fi

# 5. Restore stashed changes
if [[ $STASHED -eq 1 ]]; then
    echo "Restoring stashed changes..."
    git stash pop || echo "Stash pop had conflicts - resolve manually"
fi

echo "=== Fork Sync Complete: $(date) ==="