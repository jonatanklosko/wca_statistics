#!/bin/bash

set -e

changed_statistic_files=$(git diff --name-only "$GITHUB_SHA~1..$GITHUB_SHA" -- 'statistics/**' ':!statistics/index.rb')

if [[ "$changed_statistic_files" == *statistics/abstract/* ]]; then
  FULL_BUILD=true
fi

if [[ "$FULL_BUILD" != "true" && "$changed_statistic_files" == "" ]]; then
  echo "There is nothing to compute."
  exit 0
fi

import_database() {
  bin/init.rb
  printf 'database: "wca_statistics"\nusername: "root"\npassword: "root"\n' > database.yml
  bin/update_database.rb
}

build_pages() {
  if [[ "$FULL_BUILD" == "true" ]]; then
    bin/compute_all.rb
  else
    while IFS= read -r file; do
      echo "File has changed: $file"
      bin/compute.rb "$file"
    done <<< "$changed_statistic_files"
  fi
  bin/compute_index.rb
  github_repo_slug="${GITHUB_REPOSITORY:-jonatanklosko/wca_statistics}"
  github_corner_template_html=$(cat bin/templates/github_corner.html)
  github_corner_html="${github_corner_template_html/"<<<GITHUB_REPO_SLUG>>>"/$github_repo_slug}"
  grep --files-without-match "github-corner" build/* | while read -r file; do
    echo -e "\n\n$github_corner_html" >> "$file"
  done
}

case "${1:-all}" in
  import) import_database ;;
  build) build_pages ;;
  all)
    import_database
    build_pages
    ;;
  *) exit 1 ;;
esac
