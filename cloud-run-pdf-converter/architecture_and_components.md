# Architecture and components

## Architecture diagram

```mermaid
flowchart LR
    %% Styling
    classDef storage fill:#e3f2fd,stroke:#1565c0,stroke-width:2px,color:#0d47a1
    classDef messaging fill:#fff3e0,stroke:#e65100,stroke-width:2px,color:#e65100
    classDef compute fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px,color:#1b5e20
    classDef security fill:#f3e5f5,stroke:#6a1b9a,stroke-width:2px,stroke-dasharray: 5 5,color:#4a148c
    classDef cicd fill:#eceff1,stroke:#455a64,stroke-width:2px,color:#263238

    %% Nodes
    User([User / Client])
    
    subgraph Storage ["Cloud Storage"]
        UploadBucket[(Upload Bucket\nRaw Docs)]:::storage
        ProcessedBucket[(Processed Bucket\nOutput PDFs)]:::storage
    end

    subgraph Messaging ["Pub/Sub"]
        MainTopic((Topic:\nnew-doc)):::messaging
        Sub[Push Subscription\npdf-conv-sub]:::messaging
        DLT((Dead-Letter Topic\nFailed Events)):::messaging
    end

    subgraph Security ["IAM & Auth"]
        SA[Service Account:\npubsub-cloud-run-invoker\nroles/run.invoker]:::security
    end

    subgraph CICD ["Build & Registry"]
        CB[Cloud Build]:::cicd
        AR[(Artifact Registry\nDocker Image)]:::cicd
    end

    subgraph Compute ["Cloud Run"]
        CR[Service: pdf-converter\nLibreOffice / App Container]:::compute
    end

    %% Flow
    User -->|1. Upload file| UploadBucket
    UploadBucket -->|2. Object Finalize Event| MainTopic
    MainTopic -->|3. Route message| Sub
    Sub -.->|4. Authenticates via OIDC| SA
    Sub -->|5. Authenticated HTTP POST| CR
    
    %% Failure Path
    Sub -.->|Max retries exceeded| DLT

    %% Processing Path
    CR -->|6. Download file & convert to PDF| UploadBucket
    CR -->|7. Save PDF| ProcessedBucket
    CR -->|8. Delete original file| UploadBucket

    %% Deployment Path
    CB -->|Build & push| AR
    AR -->|Deploy revision| CR

```

## Services' Breakdown

- **Cloud storage** (**input/output buckets**): it stores the incoming documents (`.docx`) in an Upload Bucket  and the converted `.pdf` files in a separate processed bucket. Separating the buckets prevents infinite notification loops where writing the output pdfs re-triggers the converter
- **Cloud Pub/Sub** (Topic, Push Subscription, Dead letter Topic):
    - **Topic**: receives an event notification automatically whenever a new object is finalised in the upload bucket
    - **Push Subscription**: forwards the event metadata as an HTTP `POST` request to the Cloud Run endpoint
    - **Dead Letter Topic (DLT)**: captures messages that repeatedly fail delivery or processing (e.g. a corrupted file that crashes the conversion container), so they don't block the queue or retry indefinitely
- **IAM** & **Service Accounts**: keeps the Cloud Run service private (no unauthenticated public access). A dedicated service account is granted `roles/run.invoker` on the Cloud Run service, allowing the Pub/Sub push subscription to generate and attach a signed OIDC token to its requests.
    - **OIDC token**: the ID token issued by OpenID Connect (OIDC), a JSON Web Token (JWT) that proves a user (or workload) authenticated and carries identity claims 
- **Cloud Build** & **Artifact Registry**: packages the application code and system dependencies (like LibreOffice for headless document conversion) into a Docker container image and stores it in Artifact Registry
- **Cloud Run**: runs the serverless container. On each Pub/Sub push, it downloads the source file to /tmp (in-memory filesystem), converts it into pdf, uploads the result to the processed bucket and deletes the original file from the upload bucket
