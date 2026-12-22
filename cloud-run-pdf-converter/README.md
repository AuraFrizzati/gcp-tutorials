# Build a Serverless PDF Converter on Google Cloud Run with Python and FastAPI

![Cloud Run PDF Converter Architecture](assets/banner_cr_pdf_converter.jpeg)

- This tutorial was adapted from Google Skills: [Build a Serverless App with Cloud Run that Creates PDF Files](https://www.skills.google/paths/19/course_templates/741/labs/592444). A change I decided to make was using **Python FastAPI** rather than Node.js to create the application to package within the container image run via Cloud Run.

- Converting uploaded documents (like `.docx` or `.odt`) into PDFs automatically is a  **serverless** use case. Instead of maintaining a virtual machine running **LibreOffice** 24/7, you can package LibreOffice inside a **Docker container**, deploy it to **Cloud Run**, and trigger it automatically whenever a file lands in **Cloud Storage**.

- Because Cloud Run scales to zero when idle, you only pay for the few seconds it takes to convert each file.

## Video Walkthrough
[![How Event Driven Serverless Pipelines Work (Google Cloud Run + Pub/Sub)](https://markdown-videos-api.jorgenkh.no/youtube/bQxBsD1YPfw)](https://youtu.be/bQxBsD1YPfw)
### Objectives

- Convert a Python Fast API application to a container
- Build containers with Cloud Build
- Create a Cloud Run service that converts .docx files to PDF files in the cloud
- Use event processing with Cloud Storage

### Which GCP products are used

- Cloud Run (to run the app that converts a .docx file into a .pdf)
- Cloud Build (to build the container image)
- Artifact Registry (to store the container image)
- Cloud Storage (two buckets)
- Pub/Sub (topic + push notification)

### Architecture Overview

```text
[Upload Bucket] --(OBJECT_FINALIZE)--> [Pub/Sub Topic] --(Push Subscription)--> [Cloud Run (FastAPI + LibreOffice)] --> [Processed Bucket]
```

1. A user uploads a document to the **upload** Cloud Storage bucket.
2. Cloud Storage fires an `OBJECT_FINALIZE` event to a **Pub/Sub** topic.
3. A **Pub/Sub push subscription** sends an authenticated HTTP `POST` request to **Cloud Run**.
4. The **FastAPI** app downloads the file to `/tmp`, runs LibreOffice in headless mode to convert it to PDF, uploads the result to the **processed** bucket, and cleans up `/tmp`.

For more details about the architecture and the resources used see [architecture_and_components](architecture_and_components.md) 

---

## Prerequisites

* A Google Cloud project with billing enabled (the free tier easily covers small experiments).
* The `gcloud` CLI installed and authenticated (or use **Cloud Shell** in the Google Cloud Console). It is recommended to use gcloud rather than the console UI to better learn the commands and be more in control of the infrastructure's configuration. You can also use **Cloud Shell** in alternative if more convenient (no need to install gcloud CLI locally).

Set a few **shell variables** first so the rest of the commands are copy-pasteable:

```bash
export PROJECT_ID=$(gcloud config get-value project)
export PROJECT_NUMBER=$(gcloud projects describe $PROJECT_ID --format="value(projectNumber)")
export REGION="europe-west2"
export UPLOAD_BUCKET="${PROJECT_ID}-upload"
export PROCESSED_BUCKET="${PROJECT_ID}-processed"
export SERVICE_NAME="pdf-converter"
export TOPIC_NAME="new-doc"
export SUB_NAME="pdf-conv-sub"
export INVOKER_SA="pubsub-cloud-run-invoker"
export DLT_TOPIC="${TOPIC_NAME}-dlt"
export DLT_SUB="${SUB_NAME}-dlt-sub"
export REPO_NAME="pdf-converter-repo"
export IMAGE_URI="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}/${SERVICE_NAME}:latest"
```

Enable the required APIs:

```bash
gcloud services enable \
  run.googleapis.com \
  cloudbuild.googleapis.com \
  artifactregistry.googleapis.com \
  pubsub.googleapis.com \
  storage.googleapis.com
```

---

## Step 1: Create the Application Files

Create a new directory for the project (`cloud-run-pdf-converter`) and add three files:

- `requirements.txt`
- `main.py`
- `Dockerfile`


## Step 2: Build and Deploy to Cloud Run

Create a Docker repository specifically in europe-west2

```bash
gcloud artifacts repositories create ${REPO_NAME} \
  --repository-format=docker \
  --location=${REGION} \
  --description="Docker repository for Cloud Run PDF converter"
```

Build the container image with Cloud Build:

```bash
gcloud builds submit \
  --region=${REGION} \
  --tag ${IMAGE_URI}
```

Deploy it to Cloud Run with authentication required (`--no-allow-unauthenticated`) and enough memory for LibreOffice (`1Gi`):

```bash
gcloud run deploy ${SERVICE_NAME} \
  --image ${IMAGE_URI} \
  --region ${REGION} \
  --no-allow-unauthenticated \
  --memory=1Gi \
  --max-instances=1 \
  --set-env-vars="PROCESSED_BUCKET=${PROCESSED_BUCKET}"
```

Save the deployed service URL for later:

```bash
export SERVICE_URL=$(gcloud run services describe ${SERVICE_NAME} \
  --region ${REGION} \
  --format="value(status.url)")

echo $SERVICE_URL
```

### Quick Smoke Test

Verify that unauthenticated requests are blocked:

```bash
curl -X POST $SERVICE_URL
```

Then verify an authenticated request returns `OK`:

```bash
curl -X POST -H "Authorization: Bearer $(gcloud auth print-identity-token)" $SERVICE_URL
```

---

## Step 3: Create Cloud Storage Buckets and Pub/Sub Notification

Create the two buckets:

```bash
gcloud storage buckets create gs://${UPLOAD_BUCKET} --location=${REGION}
gcloud storage buckets create gs://${PROCESSED_BUCKET} --location=${REGION}
```

Configure the upload bucket to publish a JSON message to a Pub/Sub topic whenever a new file finishes uploading (`OBJECT_FINALIZE`). This command automatically creates the topic if it does not exist:

```bash
gcloud storage buckets notifications create \
  -t ${TOPIC_NAME} \
  -f json \
  -e OBJECT_FINALIZE \
  gs://${UPLOAD_BUCKET}
```

---

## Step 4: Configure IAM and the Pub/Sub Push Subscription

Create a dedicated service account for Pub/Sub to invoke Cloud Run:

```bash
gcloud iam service-accounts create ${INVOKER_SA} \
  --display-name "Cloud Run Pub/Sub Invoker"
```

Grant it permission to invoke your Cloud Run service:

```bash
gcloud run services add-iam-policy-binding ${SERVICE_NAME} \
  --member="serviceAccount:${INVOKER_SA}@${PROJECT_ID}.iam.gserviceaccount.com" \
  --role="roles/run.invoker" \
  --region=${REGION}
```

Allow the Pub/Sub service agent to generate authentication tokens:

```bash
gcloud beta services identity create \
  --service=pubsub.googleapis.com \
  --project=${PROJECT_ID}

gcloud projects add-iam-policy-binding ${PROJECT_ID} \
  --member="serviceAccount:service-${PROJECT_NUMBER}@gcp-sa-pubsub.iam.gserviceaccount.com" \
  --role="roles/iam.serviceAccountTokenCreator"
```

Create the push subscription pointing at your Cloud Run URL:

```bash
gcloud pubsub subscriptions create ${SUB_NAME} \
  --topic=${TOPIC_NAME} \
  --push-endpoint=${SERVICE_URL} \
  --push-auth-service-account=${INVOKER_SA}@${PROJECT_ID}.iam.gserviceaccount.com \
  --ack-deadline=600
  --max-delivery-attempts=5
```

Create a dead-letter topic and a pull subscription to inspect failures

```bash
gcloud pubsub topics create ${DLT_TOPIC}

# Attach a pull subscription so dead-lettered messages aren't dropped
gcloud pubsub subscriptions create ${DLT_SUB} --topic=${DLT_TOPIC} 
```

Grant the Pub/Sub service agent the required permissions. 
- Pub/Sub needs permission to publish failed messages to the DLT and acknowledge them on your main subscription:

```bash
export PUBSUB_SA="service-${PROJECT_NUMBER}@gcp-sa-pubsub.iam.gserviceaccount.com"

# Allow Pub/Sub to publish to the dead-letter topic
gcloud pubsub topics add-iam-policy-binding ${DLT_TOPIC} \
  --member="serviceAccount:${PUBSUB_SA}" \
  --role="roles/pubsub.publisher"

# Allow Pub/Sub to acknowledge messages on the main subscription
gcloud pubsub subscriptions add-iam-policy-binding ${SUB_NAME} \
  --member="serviceAccount:${PUBSUB_SA}" \
  --role="roles/pubsub.subscriber"
```

Attach the dead-letter policy to your existing push subscription


---

## Step 5: Test the Pipeline End-to-End

Upload a `.docx`, `.odt`, or `.txt` file to your upload bucket:

```bash
gcloud storage cp sample.docx gs://${UPLOAD_BUCKET}/
```

Wait a few seconds, then check the processed bucket:

```bash
gcloud storage ls gs://${PROCESSED_BUCKET}/
```

You should see `sample.pdf`. If anything goes wrong, inspect the Cloud Run logs:

```bash
gcloud run services logs read ${SERVICE_NAME} --region=${REGION} --limit=20
```

---

## Bonus: Replay the message from the DLT (Dead Letter topic)

Grab the message body from the DLT subscription and publish it back to new-doc

```bash
MSG_DATA=$(gcloud pubsub subscriptions pull pdf-conv-sub-dlt-sub \
  --limit=1 \
  --format="value(message.data)" \
  --project=gcp-tutorials-518120)

gcloud pubsub topics publish new-doc \
  --message="$MSG_DATA" \
  --project=gcp-tutorials-518120
  ```

---

## Cleanup

To avoid leaving unused resources in your project, delete the subscription, topic, Cloud Run service, and buckets when you are done:

```bash
gcloud pubsub subscriptions delete ${SUB_NAME}
gcloud pubsub topics delete ${TOPIC_NAME}
gcloud run services delete ${SERVICE_NAME} --region=${REGION}
gcloud storage rm -r gs://${UPLOAD_BUCKET} gs://${PROCESSED_BUCKET}
```

