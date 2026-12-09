# Terraform ignores the plugin cache unless the directory exists.
export TF_PLUGIN_CACHE_DIR="$HOME/.cache/terraform"
[[ -d $TF_PLUGIN_CACHE_DIR ]] || mkdir -p "$TF_PLUGIN_CACHE_DIR"

alias tfi='terraform init'
alias tfim='terraform import'
alias tfp='terraform plan'
alias tfpp='terraform plan -out=plan.tfplan'
alias tfa='terraform apply'
alias tfap='terraform apply plan.tfplan'
alias tfd='terraform destroy'
alias tfssh='terraform state show'
alias tfsmv='terraform state mv'
alias tfsrm='terraform state rm'
alias tfsi='terraform state import'

alias tgsc='terragrunt stack clean'
alias tgsg='terragrunt stack generate'
alias tgp='terragrunt plan'
alias tgpp='terragrunt plan -out=plan.tfplan'
alias tgpa='terragrunt run --all plan'
alias tga='terragrunt apply'
alias tgap='terragrunt apply plan.tfplan'
alias tgaa='terragrunt run --all apply'
alias tgd='terragrunt destroy'
alias tgssh='terragrunt state show'
alias tgsmv='terragrunt state mv'
alias tgsrm='terragrunt state rm'
alias tgsi='terragrunt state import'
