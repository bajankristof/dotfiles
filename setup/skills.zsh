#!/bin/zsh

set -e

cd "${0:a:h}"

source ../colors.zsh

typeset -A skills=(
  'mattpocock/skills@v1.3.2' '
    skills/productivity/grill-me
    skills/productivity/grilling
    skills/productivity/wait-what
    skills/productivity/writing-for-agents
    skills/engineering/domain-modeling
    skills/engineering/grill-with-docs
    skills/engineering/to-spec
    skills/engineering/to-tickets
    skills/engineering/triage
  '
  'cloudflare/security-audit-skill@ff8913ca900023b4b50b7d0db54fb9c321d7d29f' 'skills/security-audit'
)

blue 'Installing agent skills...'
for source paths in "${(@kv)skills}"; do
  for skill in ${=paths}; do
    gh skill install "${source%@*}" "$skill" --pin "${source#*@}" --dir ../../common/.claude/skills --force
  done
done
green 'done'
echo ''
