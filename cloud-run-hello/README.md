# 01 — Deploy Your First App to Google Cloud Run

Minimal Python/Flask web service packaged for serverless deployment on Google Cloud Run.

## Quickstart

1. **Set your project and enable APIs:**
```bash
gcloud config set project YOUR_PROJECT_ID
gcloud services enable run.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com
```

2. **Deploy directly from source:**
```bash
gcloud run deploy hello-service \
  --source . \
  --region europe-west2 \
  --allow-unauthenticated
```

3. **Clean Up:**
```bash
gcloud run services delete hello-service --region europe-west2
```
