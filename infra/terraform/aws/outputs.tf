output "cluster_name"              { value = module.eks.cluster_name }
output "ecr_urls"                  { value = { for k, v in aws_ecr_repository.services : k => v.repository_url } }
output "github_actions_role_arn"   { value = aws_iam_role.github_actions.arn }
output "kubeconfig_command"        { value = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}" }
