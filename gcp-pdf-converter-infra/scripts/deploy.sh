#!/usr/bin/env bash
set -euo pipefail

CONFIG="${1:-config/dev.yaml}"

PROJECT=$(yq '.project_id' "$CONFIG")
LOCATION=$(yq '.location' "$CONFIG")
REPO=$(yq '.artifact_registry.repo_name' "$CONFIG")
IMAGE=$(yq '.artifact_registry.image_name' "$CONFIG")
SERVICE=$(yq '.cloud_run.service_name' "$CONFIG")
MEMORY=$(yq '.cloud_run.memory' "$CONFIG")
MAX_INST=$(yq '.cloud_run.max_instances' "$CONFIG")
INVOKER_SA_NAME=$(yq '.cloud_run.invoker_sa' "$CONFIG")
UPLOAD_BUCKET=$(yq '.storage.upload_bucket' "$CONFIG")
PROCESSED_BUCKET=$(yq '.storage.processed_bucket' "$CONFIG")
TOPIC=$(yq '.pubsub.topic' "$CONFIG")
SUB=$(yq '.pubsub.subscription' "$CONFIG")

IMAGE_URI="${LOCATION}-docker.pkg.dev/${PROJECT}/${REPO}/${IMAGE}:latest"
INVOKER_SA="${INVOKER_SA_NAME}@${PROJECT}.iam.gserviceaccount.com"

# --- 1. GCS Buckets ---
for BKT in "$UPLOAD_BUCKET" "$PROCESSED_BUCKET"; do
  if ! gcloud storage buckets describe "gs://${BKT}" --project="$PROJECT" >/dev/null 2>&1; then
    gcloud storage buckets create "gs://${BKT}" \
      --project="$PROJECT" \
      --location="$LOCATION" \
      --uniform-bucket-level-access
  fi
done

# --- 2. Pub/Sub Topic ---
if ! gcloud pubsub topics describe "$TOPIC" --project="$PROJECT" >/dev/null 2>&1; then
  gcloud pubsub topics create "$TOPIC" --project="$PROJECT"
fi

# --- 3. Grant GCS Service Agent Publish Permission ---
PROJECT_NUM=$(gcloud projects describe "$PROJECT" --format='value(projectNumber)')
GCS_SA="service-${PROJECT_NUM}@gs-project-accounts.iam.gserviceaccount.com"
gcloud pubsub topics add-iam-policy-binding "$TOPIC" \
  --project="$PROJECT" \
  --member="serviceAccount:${GCS_SA}" \
  --role="roles/pubsub.publisher" >/dev/null

# --- 4. GCS OBJECT_FINALIZE Notification ---
EXISTING_NOTIF=$(gcloud storage buckets notifications list "gs://${UPLOAD_BUCKET}" --project="$PROJECT" 2>/dev/null | grep "topics/${TOPIC}" || true)
if [ -z "$EXISTING_NOTIF" ]; then
  gcloud storage buckets notifications create "gs://${UPLOAD_BUCKET}" \
    --topic="$TOPIC" \
    --event-types=OBJECT_FINALIZE \
    --payload-format=json \
    --project="$PROJECT"
fi

# --- 5. Deploy Cloud Run Service ---
gcloud run deploy "$SERVICE" \
  --project="$PROJECT" \
  --image="$IMAGE_URI" \
  --region="$LOCATION" \
  --no-allow-unauthenticated \
  --memory="$MEMORY" \
  --max-instances="$MAX_INST" \
  --set-env-vars="PROCESSED_BUCKET=${PROCESSED_BUCKET}"

  # --- 6. Invoker Service Account & Pub/Sub Push Subscription ---
if ! gcloud iam service-accounts describe "$INVOKER_SA" --project="$PROJECT" >/dev/null 2>&1; then
  gcloud iam service-accounts create "$INVOKER_SA_NAME" \
    --project="$PROJECT" \
    --display-name="Cloud Run Pub/Sub Invoker"
  sleep 10
fi

gcloud run services add-iam-policy-binding "$SERVICE" \
  --project="$PROJECT" \
  --member="serviceAccount:${INVOKER_SA}" \
  --role="roles/run.invoker" \
  --region="$LOCATION" >/dev/null

SERVICE_URL=$(gcloud run services describe "$SERVICE" \
  --project="$PROJECT" \
  --region="$LOCATION" \
  --format="value(status.url)")

if ! gcloud pubsub subscriptions describe "$SUB" --project="$PROJECT" >/dev/null 2>&1; then
  gcloud pubsub subscriptions create "$SUB" \
    --project="$PROJECT" \
    --topic="$TOPIC" \
    --push-endpoint="$SERVICE_URL" \
    --push-auth-service-account="$INVOKER_SA"
fi