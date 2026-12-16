# Deploy Your First App to Google Cloud Run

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

3. **Verify your deployment:**
Once the command finishes, gcloud prints your live HTTPS service URL:

```
Service [hello-service] revision [hello-service-00001-abc] has been deployed and is serving 100 percent of traffic.
Service URL: https://hello-service-xxxxxxxxxx-nw.a.run.app
```

Test it with `curl`:
```bash
curl https://hello-service-xxxxxxxxxx-nw.a.run.app
# Output: Hello, World! Running on Cloud Run.
```

4. **Clean Up:**
Because Cloud Run scales to zero when no requests arrive, keeping the service deployed incurs virtually no compute cost. However, to delete the service and avoid any Artifact Registry storage charges:

```bash
gcloud run services delete hello-service --region europe-west2
```
