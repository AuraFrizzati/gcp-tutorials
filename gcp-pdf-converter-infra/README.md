# GCP PDF Converter Infrastructure (Cloud Build + Config YAML + Bash)

This folder implements an idempotent Infrastructure-as-Code (IaC) pattern for the Cloud Run PDF Converter tutorial using **Cloud Build**, a **YAML config file**, and **Bash scripts**.

All resources (including **Artifact Registry**, **Cloud Run**, **Cloud Storage**, and **Cloud Build** execution) are pinned to **`europe-west2`** (London) to avoid cross-region egress fees and stray US resources.

## Folder Structure

```
gcp-pdf-converter-infra/
├── app/                   # FastAPI + LibreOffice app and Dockerfile
├── cicd/
│   ├── deploy.yaml        # Cloud Build pipeline: builds image & runs deploy.sh
│   └── destroy.yaml       # Cloud Build pipeline: runs destroy.sh
├── config/
│   └── dev.yaml           # Declarative resource names & region (europe-west2)
├── scripts/
│   ├── deploy.sh          # Idempotent create/update script
│   └── destroy.sh         # Tears down all resources inside the project
└── README.md
```

---

## 1. Create the GCP Project Manually

Because Cloud Build should **not** have billing permissions (principle of least privilege), create and link the project manually:

1. Go to the [Google Cloud Console](https://console.cloud.google.com/projectcreate) and create a new project (e.g., `pdf-conv-sandbox-001`).
2. Link your **Billing Account** to the new project.
3. Update `config/dev.yaml` so `project_id`, `upload_bucket`, and `processed_bucket` match your new Project ID.
4. Enable the required APIs in **Cloud Shell** (or your local terminal with `gcloud`):

```bash
export PROJECT_ID="gcp-pdf-converter-infra"

gcloud services enable \
    cloudbuild.googleapis.com \
    run.googleapis.com \
    artifactregistry.googleapis.com \
    pubsub.googleapis.com \
    storage.googleapis.com \
    iam.googleapis.com \
    cloudresourcemanager.googleapis.com \
    --project="${PROJECT_ID}"
```

---

## 2. Set Up Cloud Build Permissions

Before running the pipelines, give the Cloud Build service account permission to deploy Cloud Run, Pub/Sub, Storage, and IAM bindings **inside this project only** (no billing access):

> **Note:** Older projects use `${PROJECT_NUMBER}@cloudbuild.gserviceaccount.com`, while newer projects / regional builds default to `${PROJECT_NUMBER}-compute@developer.gserviceaccount.com`. Grant the roles below to whichever service account your Cloud Build runs as (if unsure, you can bind both or check your build log).

```bash
export PROJECT_NUMBER=$(gcloud projects describe $PROJECT_ID --format="value(projectNumber)")
export CB_SA="${PROJECT_NUMBER}-compute@developer.gserviceaccount.com"

gcloud projects add-iam-policy-binding $PROJECT_ID \
    --member="serviceAccount:${CB_SA}" \
    --role="roles/editor"

# Needed so deploy.sh can bind roles/run.invoker and roles/pubsub.publisher
gcloud projects add-iam-policy-binding $PROJECT_ID \
    --member="serviceAccount:${CB_SA}" \
    --role="roles/iam.securityAdmin"
```

---

## 3. Set Up Cloud Build Triggers

You can run the pipelines manually via `gcloud`, or wire them up to GitHub using **Cloud Build Triggers** in the **`europe-west2`** region.

### A. Connect GitHub (One-time per project)
1. Open **Cloud Build -> Repositories** in the GCP Console.
2. **Important:** Switch the region dropdown at the top to **`europe-west2`**.
3. Click **Connect Repository** and link `your-github-repository-address`.

### B. Create the Deploy Trigger
1. Go to **Cloud Build -> Triggers** (ensure region is **`europe-west2`**) and click **Create Trigger**.
2. **Name:** `deploy-pdf-converter`
3. **Event:** `Push to a branch` (e.g., `^main$`) — or `Manual invocation` if you prefer running it on demand.
4. **Included files filter:** `gcp-pdf-converter-infra/**` *(prevents changes in other tutorial folders from triggering a build)*.
5. **Configuration:** Select **Cloud Build configuration file (yaml or json)**.
6. **Location:** `gcp-pdf-converter-infra/cicd/deploy.yaml`
7. Click **Create**.

### C. Create the Destroy Trigger (Manual Only)
1. Click **Create Trigger**.
2. **Name:** `destroy-pdf-converter`
3. **Event:** Select **Manual invocation** (so you never destroy resources accidentally on a push).
4. **Configuration:** Select **Cloud Build configuration file (yaml or json)**.
5. **Location:** `gcp-pdf-converter-infra/cicd/destroy.yaml`
6. Click **Create**.


---

## 4. Running Manually via CLI (Alternative)

From the root of `gcp-tutorials`:

```bash
# Deploy everything in europe-west2
gcloud builds submit --region=europe-west2 --config=gcp-pdf-converter-infra/cicd/deploy.yaml

# Destroy all resources inside the project
gcloud builds submit --region=europe-west2 --config=gcp-pdf-converter-infra/cicd/destroy.yaml
```

---

## 5. Final Cleanup (Zero Cost)

1. Run the **`destroy-pdf-converter`** trigger (or `cicd/destroy.yaml`) to delete all buckets, Pub/Sub resources, Cloud Run services, and Artifact Registry images.
2. Go to **IAM & Admin -> Settings** in the GCP Console and click **Shut down** to delete the project manually.