import base64
import json
import logging
import os
import subprocess
from pathlib import Path    

from fastapi import FastAPI, Request, Response
from google.cloud import storage

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

app = FastAPI()
storage_client = storage.Client()

PROCESSED_BUCKET = os.environ.get("PROCESSED_BUCKET", "")

@app.post("/")
async def handle_pubsub(request: Request):
    """Receives HTTP POST requests (including Pub/Sub push messages)."""
    try:
        envelope = await request.json()
    except Exception:
        # Exception for empty test POST requests
        logger.info("No JSON body received")
        return Response(content="OK", status_code=200)
    
    if not envelope or "message" not in envelope:
        logger.info("Request did not contain a Pub/Sub message.")
        return Response(content="OK", status_code=200)
    
    try:
        pubsub_message = envelope["message"]
        data = base64.b64decode(pubsub_message["data"]).decode("utf-8")
        event = json.loads(data)

        src_bucket_name = event["bucket"]
        src_blob_name = event["name"]
        logger.info(f"Processing gs://{src_bucket_name}/{src_blob_name}")

        dest_bucket_name = PROCESSED_BUCKET or src_bucket_name.replace("-upload", "-processed")

        # Download the file to /tmp
        tmp_dir = Path("/tmp")
        input_path = tmp_dir / Path(src_blob_name).name
        src_bucket = storage_client.bucket(src_bucket_name)
        src_blob = src_bucket.blob(src_blob_name)
        src_blob.download_to_filename(str(input_path))

        # Convert to pdf using LibreOffice
        subprocess.run(
            [
                "libreoffice",
                "--headless",
                "--convert-to", "pdf",
                "--outdir",
                str(tmp_dir),
                str(input_path)
            ],
            check=True
        )

        pdf_path = tmp_dir / f"{input_path.stem}.pdf"

        # Upload converted PDF to destination bucket
        dest_bucket = storage_client.bucket(dest_bucket_name)
        dest_blob_name = f"{Path(src_blob_name).stem}.pdf"
        dest_blob = dest_bucket.blob(dest_blob_name)
        dest_blob.upload_from_filename(str(pdf_path))

        logger.info(f"Uploaded gs://{dest_bucket_name}/{dest_blob_name}")

        # Delete the original file from the upload bucket
        src_blob.delete()
        logger.info(f"Deleted gs://{src_bucket_name}/{src_blob_name}")

        # Clean up /tmp (Cloud Run stores /tmp in memory)
        input_path.unlink(missing_ok=True)
        pdf_path.unlink(missing_ok=True)

        return Response(content="OK", status_code=200)

    except Exception as e:
        logger.exception(f"Error processing file: {e}")
        # Returning 500 tells Pub/Sub to retry the message
        return Response(content=f"Error: {e}", status_code=500)


