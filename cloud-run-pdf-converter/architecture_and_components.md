# Architecture and components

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
