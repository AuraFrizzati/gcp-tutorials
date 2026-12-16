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

When you **deploy from source**, the three APIs you enabled in step 2 work together to build and deploy your container image:

- **Cloud Build API**: takes your **raw source code** (`main.py`, `requirements.txt` and `Dockerfile`) and executes each step within Dockerfile in a **managed cloud environment** and compiles everything into a **runnable Linux 64-bit container image**. Cloud Build lets you deploy directly from source code, without installing or running Docker locally on your machine.
- **Artifact Registry API**: it acts as your **private container registry** where the **finished Docker image** created by Cloud Build is **stored and versioned**. Cloud Run cannot execute raw python files directly, it needs a centralised, secure registry from which to pull the package container image whenever it spins up or scales out instances.
  - By default, `gcloud` **automatically creates** a **repository** called `cloud-run-source-deploy` to store the **images** it builds
- **Cloud Run Amin API**: it **pulls** your **container image from Artifact Registry**, provisions the **serverless compute environment**, creates an **immutable service revision**, **assigns** your public **`*.run.app` HTTPS endpoint**, and **handles request-based autoscaling**.

**How They Work Together in One Command**

When you run `gcloud run deploy --source .`, the three APIs hand off work in sequence:

- **Cloud Build** zips your local directory, **builds the container image** from your `Dockerfile`, and **pushes it out**.
- **Artifact Registry** receives and **stores** that **tagged container image**.
- **Cloud Run** pulls the image from Artifact Registry, **starts a container instance** listening on `$PORT`, and **routes HTTPS traffic** to it.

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
PROJECT_ID=$(gcloud config get-value project)

# Delete the Cloud Run Service
gcloud run services delete hello-service --region europe-west2

# Delete just the image for hello-service
gcloud artifacts docker images delete \
  europe-west2-docker.pkg.dev/${PROJECT_ID}/cloud-run-source-deploy/hello-service \
  --delete-tags \
  --quiet

# Delete the Cloud Build Storage Buckets
PROJECT_NUMBER=$(gcloud projects describe$PROJECT_ID --format="value(projectNumber)")
gcloud storage rm -r \
  gs://${PROJECT_ID}_cloudbuild \
  gs://${PROJECT_NUMBER}-global-cloudbuild-logs
```

```mermaid
flowchart TD
    Local["Local Machine<br/>(main.py, requirements.txt, Dockerfile)"]
    CLI["gcloud run deploy --source ."]
    GCS["Cloud Storage<br/>(Zipped Source Archive)"]
    Build["Cloud Build<br/>(Builds Container Image)"]
    Registry["Artifact Registry<br/>(Stores Tagged Image)"]
    Run["Cloud Run<br/>(Provisions Revision & Routes HTTPS)"]
    URL(["Live Service URL<br/>(https://*.run.app)"])

    Local --> CLI
    CLI -->|"1. Uploads source"| GCS
    GCS -->|"2. Triggers build"| Build
    Build -->|"3. Pushes image"| Registry
    Registry -->|"4. Pulls image"| Run
    Run -->|"5. Exposes endpoint"| URL

    classDef local fill:#f1f3f4,stroke:#5f6368,color:#202124,font-weight:bold;
    classDef gcp fill:#e8f0fe,stroke:#1a73e8,color:#174ea6,font-weight:bold;
    classDef endpoint fill:#e6f4ea,stroke:#1e8e3e,color:#137333,font-weight:bold;

    class Local,CLI local;
    class GCS,Build,Registry,Run gcp;
    class URL endpoint;
  ```
  
**Deploy from source workflow:** Running `gcloud run deploy --source .` triggers these events:
- it zips your local directory
- it builds the container via Cloud Build
- it stores the image in Artifact Registry
- it deploys a live revision on Cloud Run