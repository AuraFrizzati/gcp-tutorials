# Deploy Your First App to Google Cloud Run

Minimal Python/Flask web service packaged for serverless deployment on Google Cloud Run.

## Quickstart

1. **Create a Minimal Web Application:**

Create a new directory for your project and add three files: your **application code**, its **dependencies**, and a **Dockerfile**.
- `main.py`: Cloud Run expects your container to **listen for HTTP requests** on the **port** defined by the `PORT` environment variable (defaulting to `8080`).
- `requirements.txt`: Use `gunicorn` as a production-ready WSGI server alongside `Flask`
- `Dockerfile`: Keep the **image** small and fast to cold-start by using a slim base image.

2. **Set your project and enable APIs:**

Set your **target project** and enable the **Cloud Run**, **Cloud Build**, and **Artifact Registry APIs**:
```bash
gcloud config set project YOUR_PROJECT_ID
gcloud services enable run.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com
```

3. **Deploy directly from source:**

Deploy directly from your source directory with a single command:
```bash
gcloud run deploy hello-service \
  --source . \
  --region europe-west2 \
  --allow-unauthenticated
```

4. **Verify your deployment:**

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

5. **Clean Up:**

Because Cloud Run scales to zero when no requests arrive, keeping the service deployed incurs virtually no compute cost. However, to delete the service and avoid any Artifact Registry storage charges:

```bash
gcloud run services delete hello-service --region europe-west2
```
