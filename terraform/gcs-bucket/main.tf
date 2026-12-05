module "my_bucket" {
  source        = "../modules/gcs-bucket"
  name          = "bucket"
  stage         = "production"
  namespace     = "snigdha"
  project       = var.project
  force_destroy = true

  lifecycle_rules = [{
    action = {
      type = "Delete"
    }
    condition = {
      age        = 365
      with_state = "ANY"
    }
  }]
}
