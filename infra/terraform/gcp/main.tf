terraform {
  required_version = ">= 1.6"
  required_providers { google = { source = "hashicorp/google", version = "~> 5.0" } }
  backend "gcs" { bucket = "CHANGE-YOUR-GCS-TFSTATE-BUCKET", prefix = "foodapp/gcp" }
}
provider "google" { project = var.gcp_project_id, region = var.gcp_region }

resource "google_compute_network" "vpc" { name = "${var.project}-vpc", auto_create_subnetworks = false }

resource "google_compute_subnetwork" "subnet" {
  name          = "${var.project}-subnet"
  ip_cidr_range = "10.1.0.0/16"
  region        = var.gcp_region
  network       = google_compute_network.vpc.id
  secondary_ip_range = [
    { range_name = "pods",     ip_cidr_range = "10.2.0.0/16" },
    { range_name = "services", ip_cidr_range = "10.3.0.0/16" }
  ]
}

resource "google_container_cluster" "primary" {
  name                     = "${var.project}-gke"
  location                 = var.gcp_region
  remove_default_node_pool = true
  initial_node_count       = 1
  network                  = google_compute_network.vpc.name
  subnetwork               = google_compute_subnetwork.subnet.name
  ip_allocation_policy { cluster_secondary_range_name = "pods", services_secondary_range_name = "services" }
  workload_identity_config { workload_pool = "${var.gcp_project_id}.svc.id.goog" }
}

resource "google_container_node_pool" "general" {
  name       = "general"
  location   = var.gcp_region
  cluster    = google_container_cluster.primary.name
  node_count = 2
  node_config {
    machine_type = "e2-standard-2"
    disk_size_gb = 50
    oauth_scopes = ["https://www.googleapis.com/auth/cloud-platform"]
    workload_metadata_config { mode = "GKE_METADATA" }
  }
  autoscaling { min_node_count = 1, max_node_count = 4 }
  management  { auto_repair = true, auto_upgrade = true }
}

resource "google_artifact_registry_repository" "foodapp" {
  location      = var.gcp_region
  repository_id = var.project
  format        = "DOCKER"
}

resource "google_service_account" "cloud_build" {
  account_id   = "${var.project}-cloudbuild"
  display_name = "Cloud Build SA"
}

resource "google_artifact_registry_repository_iam_member" "build_push" {
  location   = google_artifact_registry_repository.foodapp.location
  repository = google_artifact_registry_repository.foodapp.name
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${google_service_account.cloud_build.email}"
}
