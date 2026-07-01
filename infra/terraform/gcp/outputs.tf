output "gke_cluster_name"      { value = google_container_cluster.primary.name }
output "artifact_registry_url" { value = "${var.gcp_region}-docker.pkg.dev/${var.gcp_project_id}/${var.project}" }
output "kubeconfig_command"    { value = "gcloud container clusters get-credentials ${google_container_cluster.primary.name} --region ${var.gcp_region} --project ${var.gcp_project_id}" }
