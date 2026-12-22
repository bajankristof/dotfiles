#!/bin/zsh

set -e

cd "${0:a:h}"

source ../colors.zsh

blue 'Setting up GitHub CLI aliases...'
# The argument only ever reaches --jq, so allowing `gh threads *` and `gh pulls *` can't change the queries.
gh alias set threads - --shell --clobber <<'EOF'
gh api graphql -f query='{
  search(query: "is:pr is:open author:@me archived:false", type: ISSUE, first: 30) {
    nodes { ... on PullRequest {
      number title url
      repository { nameWithOwner }
      reviewThreads(first: 100) { nodes {
        id isResolved isOutdated path line
        comments(first: 50) { nodes {
          databaseId url body viewerDidAuthor
          author { login __typename }
        } }
      } }
    } }
  }
}' --jq 'def excerpt: gsub("<!--.*?-->|</?(picture|source|img|details|summary|dl|dd|br)[^>]*>"; "") | gsub("\\s+"; " ") | .[0:500];
def comment: {databaseId, url, author, viewerDidAuthor, body: (.body | excerpt)};
[.data.search.nodes[] | {
  repository: .repository.nameWithOwner, number, title, url,
  reviewThreads: [.reviewThreads.nodes[] | select(.isResolved | not) | .comments.nodes as $c | {
    id, path, line, isOutdated,
    viewerDidReply: any($c[]; .viewerDidAuthor),
    firstComment: ($c[0] | comment),
    lastComment: (if ($c | length) > 1 then ($c[-1] | comment) else null end)
  }]
}]'" | ${1:-.}"
EOF
gh alias set pulls - --shell --clobber <<'EOF'
gh api graphql -f query='fragment pull on PullRequest {
  number title url isDraft createdAt headRefName mergeable mergeStateStatus reviewDecision
  repository { nameWithOwner }
  author { login __typename }
  viewerLatestReview { state submittedAt }
  reviewRequests(first: 20) { nodes { requestedReviewer { ... on User { login } ... on Team { slug } } } }
  latestOpinionatedReviews(first: 20) { nodes { state submittedAt author { login __typename } } }
  closingIssuesReferences(first: 5) { nodes { url } }
  commits(first: 100) { nodes { commit { messageHeadline messageBody } } }
  headRef { target { ... on Commit {
    committedDate
    statusCheckRollup { state contexts(first: 100) { nodes {
      ... on CheckRun { name conclusion }
      ... on StatusContext { context state }
    } } }
  } } }
  comments(last: 10) { nodes { createdAt body viewerDidAuthor author { login __typename } } }
  reviewThreads(first: 100) { nodes {
    isResolved path
    comments(first: 50) { nodes { body viewerDidAuthor author { login __typename } } }
  } }
}
{
  authored: search(query: "is:pr is:open author:@me archived:false", type: ISSUE, first: 30) { nodes { ...pull } }
  reviewRequested: search(query: "is:pr is:open user-review-requested:@me archived:false", type: ISSUE, first: 30) { nodes { ...pull } }
  reviewed: search(query: "is:pr is:open reviewed-by:@me -author:@me archived:false", type: ISSUE, first: 30) { nodes { ...pull } }
}' --jq 'def excerpt: gsub("<!--.*?-->|</?(picture|source|img|details|summary|dl|dd|br)[^>]*>"; "") | gsub("\\s+"; " ") | .[0:250];
def pull: {
  repository: .repository.nameWithOwner, number, title, url, isDraft, createdAt, author,
  ticketIds: ([.headRefName, .title, (.commits.nodes[].commit | .messageHeadline, .messageBody) | scan("[A-Za-z]{2,}-[0-9]+") | ascii_upcase] | unique),
  closingIssuesReferences: [.closingIssuesReferences.nodes[].url],
  mergeable, mergeStateStatus, reviewDecision, viewerLatestReview,
  reviewRequests: [.reviewRequests.nodes[].requestedReviewer | .login // .slug],
  latestReviews: [.latestOpinionatedReviews.nodes[] | {author, state, submittedAt}],
  committedDate: .headRef.target.committedDate,
  statusCheckRollup: .headRef.target.statusCheckRollup.state,
  failingStatusChecks: [.headRef.target.statusCheckRollup.contexts.nodes[]? | select((.conclusion // .state) | IN("FAILURE", "ERROR", "TIMED_OUT", "CANCELLED", "ACTION_REQUIRED")) | .name // .context],
  comments: ([.comments.nodes[] | select(.author.__typename != "Bot") | {author, viewerDidAuthor, createdAt, body: (.body | excerpt)}] | .[-3:]),
  reviewThreads: [.reviewThreads.nodes[] | select(.isResolved | not) | .comments.nodes as $c | {
    path, author: $c[0].author,
    viewerDidReply: any($c[]; .viewerDidAuthor),
    viewerDidAuthorLastComment: $c[-1].viewerDidAuthor,
    body: ($c[0].body | excerpt)
  }]
};
.data | map_values([.nodes[] | pull])'" | ${1:-.}"
EOF
green 'done'
echo ''
