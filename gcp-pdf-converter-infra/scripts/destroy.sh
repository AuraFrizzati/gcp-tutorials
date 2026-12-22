#!/usr/bin/env bash
set -euo pipefail

CONFIG="${1:-config/dev.yaml}"

PROJECT=$(yq '.project_id' "$CONFIG")
LOCATION=$(yq '.location' "$CONFIG")
REPO=$(yq '.artifact_registry.repo_name' "$CONFIG")
SERVICE=$(yq '.cloud_run.service_name' "$CONFIG")
INVOKER_SA_NAME=$(yq '.cloud_run.invoker_sa' "$CONFIG")
UPLOAD_BUCKET=$(yq '.storage.upload_bucket' "$CONFIG")
PROCESSED_BUCKET=$(yq '.storage.processed_bucket' "$CONFIG")
TOPIC=$(yq '.pubsub.topic' "$CONFIG")
SUB=$(yq '.pubsub.subscription' "$CONFIG")
INVOKER_SA="${INVOKER_SA_NAME}@${PROJECT}.iam.gserviceaccount.com"

echo "Destroying resources in ${PROJECT} (${LOCATION})..."

gcloud pubsub subscriptions delete "$SUB" --project="$PROJECT" --quiet 2>/dev/null || true
gcloud pubsub topics delete "$TOPIC" --project="$PROJECT" --quiet 2>/dev/null || true
gcloud run services delete "$SERVICE" --region="$LOCATION" --project="$PROJECT" --quiet 2>/dev/null || true
gcloud iam service-accounts delete "$INVOKER_SA" --project="$PROJECT" --quiet 2>/dev/null || true

for BKT in "$UPLOAD_BUCKET" "$PROCESSED_BUCKET"; do
  gcloud storage rm -r "gs://${BKT}" --project="$PROJECT" 2>/dev/null || true
done

gcloud artifacts repositories delete "$REPO" --location="$LOCATION" --project="$PROJECT" --quiet 2>/dev/null || true

echo "All resources destroyed. Safe to delete project ${PROJECT} manually if desired."