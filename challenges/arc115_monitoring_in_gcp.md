# Monitoring in Google Cloud: Challenge Lab

[https://www.skills.google/course_templates/747/labs/613029](https://www.skills.google/course_templates/747/labs/613029)

## Overview

As a junior cloud engineer, you are part of a team of people assigned to manage Google Cloud resources in your organization. One of your job requirements in this role is to use the **Cloud Logging** and **Cloud Monitoring services** to **monitor Apache Web Server activities** installed on a **virtual machine (VM)** instance.

For this challenge, you have been tasked with **installing** the **Cloud Monitoring** and **Cloud Logging agents** on the **VM** via **SSH**, create an **alert policy for Apache Web Server**, set **uptime checks** for the **VM**, configure a **dashboard**, and add a **log-based metric for the server** that's installed on the VM.

You need to:

- **Install** the **Cloud Monitoring** and **Cloud Logging agents**.
- Add an **uptime check** and **alert policy** for **Apache Web Server**.
- Create a **dashboard** and **chart** for the **VM** and **Apache Web Server** each.
- Create a **log-based metric**.

For this challenge lab, a **virtual machine (VM) instance** named `Instance Name` has been configured that has **Apache Web Server installed** for you to complete the tasks.


> [!NOTE]
> **SSH** (**Secure Shell**) is a **network protocol** that lets you **securely connect to and control a remote computer** (like a Linux virtual machine in Google Cloud) over an **encrypted command-line connection**. In practice, it acts as a **secure tunnel** between your terminal and the remote machine:
> - **Encrypted**: Everything you type (commands, passwords, output) is scrambled in transit so nobody on the network can eavesdrop.
> - **Key-based authentication**: Instead of just a password, SSH usually uses cryptographic key pairs (a public key on the VM and a private key on your machine/Cloud Shell) to prove your identity.
> - **Remote command execution**: Once connected, you can run commands directly on the VM as if you were sitting right in front of it—or pass a single command remotely
> ----------------------------------------------------------------------------
> **Apache** (officially the **Apache HTTP Server**) is one of the most widely used **free**, **open-source** web servers in the world. Its job is to **sit on a computer** (like the VM in your lab), **listen for incoming requests from browsers** or **tools** like `curl`, and s**end back the requested website files** (HTML, images, CSS, etc.) over **HTTP** or **HTTPS**.




## **Task 1. Install the Cloud Logging and Monitoring agents using Ops Agent**

> [!NOTE]
> With the Cloud Logging agent not yet installed, if you check for Apache Web Server logs in Cloud Logging, you will only see audit logs; no Apache Web Server logs (although Apache Web Server is configured on the VM instance). Similarly, if you try to check metrics for Apache Web Server in the Metric Explorer it will not show any data.

For this task, you need to **install** the **Cloud Logging** and **Cloud Monitoring agents**.

1. **Connect to the VM** instance `Instance Name` provisioned for you via **SSH** and **install the Ops agent**.
2. You must **modify** the **agent's core configuration file** (`/etc/google-cloud-ops-agent/config.yaml`) to explicitly **enable** the **built-in Apache integration** for both **metrics** and **logging**.
3. **Restart** the **agent service** after making your configuration adjustments and **send the traffic**.
4. To **verify that the agent is working as expected, run:**

```bash
sudo systemctl status google-cloud-ops-agent"*"
```

(verify that the components "**Logging/Agent**" and "**Metrics/Agent**" are running)


<details>
<summary> <strong>SOLUTION: CONFIGURATION SETUP</strong> </summary>

```bash
# --- Configuration ---
VM_NAME="apache-vm". # replace with the VM Instance Name provided by the lab
ALERT_EMAIL="YOUR_EMAIL@example.com"   # Replace with your lab/personal email
UPTIME_DISPLAY_NAME="Apache Uptime Check"
CHANNEL_DISPLAY_NAME="Apache Alert Channel"
POLICY_DISPLAY_NAME="Apache Network Traffic Alert"
DASHBOARD_DISPLAY_NAME="Apache & VM Monitoring Dashboard"
METRIC_NAME="apache_200_responses"

PROJECT_ID=$(gcloud config get-value project)
ZONE=$(gcloud compute instances list --filter="name=${VM_NAME}" --format="value(zone)")
INSTANCE_ID=$(gcloud compute instances describe "${VM_NAME}" --zone="${ZONE}" --format="value(id)")
EXTERNAL_IP=$(gcloud compute instances describe "${VM_NAME}" --zone="${ZONE}" --format="value(networkInterfaces[0].accessConfigs[0].natIP)")

echo "Project: ${PROJECT_ID} | Zone: ${ZONE} | VM: ${VM_NAME} (${EXTERNAL_IP})"
```


</details>

<details>
<summary> <strong>SOLUTION: TASK 1</strong> </summary>

```bash
# ---------------------------------------------------------
# Task 1: Install Ops Agent & configure Apache monitoring
# ---------------------------------------------------------

gcloud compute ssh "${VM_NAME}" --zone="${ZONE}" --command='
  set -e
  if ! dpkg -s google-cloud-ops-agent >/dev/null 2>&1; then
    curl -sSO https://dl.google.com/cloudagents/add-google-cloud-ops-agent-repo.sh
    sudo bash add-google-cloud-ops-agent-repo.sh --also-install
  fi

  sudo tee /etc/google-cloud-ops-agent/config.yaml > /dev/null <<EOF
logging:
  receivers:
    apache_access:
      type: apache_access
    apache_error:
      type: apache_error
  service:
    pipelines:
      apache_pipeline:
        receivers:
          - apache_access
          - apache_error
metrics:
  receivers:
    apache:
      type: apache
      collection_interval: 60s
  service:
    pipelines:
      apache_pipeline:
        receivers:
          - apache
EOF'
```
```bash
gcloud compute ssh "${VM_NAME}" --zone="${ZONE}" --command="sudo systemctl restart google-cloud-ops-agent && sudo systemctl status google-cloud-ops-agent --no-pager"
gcloud compute ssh "${VM_NAME}" --zone="${ZONE}" --command="sudo systemctl status google-cloud-ops-agent --no-pager"
```


</details>


## **Task 2. Add an uptime check for Apache Web Server on the VM**

For this task, you need to **verify** that your **VM** is **up and running**. To do this, **create** an **uptime check** with the **resource type** set to **URL**, using the **VM’s external IP address**.

> [!NOTE]
> The uptime check that you configure may take a while to become active. Continue with the lab, you can check the uptime results later.

<details>
<summary> <strong>SOLUTION: TASK 2</strong> </summary>

```bash
# ---------------------------------------------------------
# Task 2: Create an Uptime Check
# ---------------------------------------------------------
gcloud monitoring uptime create "${UPTIME_DISPLAY_NAME}" \
 --resource-type="uptime-url" \
 --resource-labels="host=${EXTERNAL_IP},project_id=${PROJECT_ID}" \
 --protocol="http" \
 --path="/" \
 --port="80" \
 --timeout="10"
```

</details>


## **Task 3. Add an alert policy for Apache Web Server**

1. Create an **alert policy** for **Apache Web Server traffic** that notifies you on your **personal email account** when the **traffic rate exceeds 3 KiB/s**.
2. Connect to the instance via SSH and run the following command to **generate the traffic**:

```bash
timeout 120 bash -c -- 'while true; do curl localhost | grep -oP "<title>.*</title>"; sleep .1s;done '
```

3. **Monitor** the **alert policy** that you just created once the traffic rate exceeds 3 KiB/s you should receive an alert on your email id.

> [!NOTE]
> If you do not receive an email immediately, try to increase the load on the VM by executing the command in step 2 again.

<details>
<summary> <strong>SOLUTION: TASK 3</strong> </summary>

```bash
# ---------------------------------------------------------
# Task 3: Create Notification Channel, Alert Policy & Traffic
# ---------------------------------------------------------
cat <<EOF > channel.json
{
  "type": "email",
  "displayName": "Apache Alert Channel",
  "labels": {
    "email_address": "${ALERT_EMAIL}"
  }
}
EOF

CHANNEL_NAME=$(gcloud alpha monitoring channels create \
  --channel-content-from-file="channel.json" \
  --format="value(name)")

echo "Created channel: ${CHANNEL_NAME}"

cat <<EOF > policy.json
{
  "displayName": "Apache Network Traffic Alert",
  "combiner": "OR",
  "conditions": [
    {
      "displayName": "VM Instance - Sent bytes > 3 KiB/s",
      "conditionThreshold": {
        "filter": "metric.type=\"compute.googleapis.com/instance/network/sent_bytes_count\" AND resource.type=\"gce_instance\" AND resource.labels.instance_id=\"${INSTANCE_ID}\"",
        "aggregations": [
          {
            "alignmentPeriod": "60s",
            "perSeriesAligner": "ALIGN_RATE"
          }
        ],
        "comparison": "COMPARISON_GT",
        "thresholdValue": 3072,
        "duration": "0s",
        "trigger": {
          "count": 1
        }
      }
    }
  ],
  "notificationChannels": [
    "${CHANNEL_NAME}"
  ],
  "enabled": true
}
EOF

gcloud alpha monitoring policies create --policy-from-file="policy.json"

gcloud alpha monitoring policies create --policy-from-file="policy.json"

echo ">>> Generating HTTP traffic from ${VM_NAME} (backgrounded for ~120s)..."
gcloud compute ssh "${VM_NAME}" --zone="${ZONE}" --command='nohup bash -c "timeout 120s bash -c '\''while true: do curl -s http://localhost > /dev/null; done '\''" >/dev/null 2>&1 &'
```

</details>

## **Task 4. Create a dashboard and charts for Apache Web Server on the VM**

For this task, you need to **create** a **dashboard** that's **configured with charts**.

1. Add the first **line chart** that has a **Resource metric filter**, **CPU load (1m)**, for the **VM**.
2. Add a second **line chart** that has a **Resource metric filter**, **Requests**, for **Apache Web Server**.

<details>
<summary> <strong>SOLUTION: TASK 4</strong> </summary>

```bash
# ---------------------------------------------------------
# Task 4: Create Custom Monitoring Dashboard
# ---------------------------------------------------------
cat <<EOF > dashboard.json
{
  "displayName": "${DASHBOARD_DISPLAY_NAME}",
  "gridLayout": {
    "columns": "2",
    "widgets": [
      {
        "title": "CPU load (1m)",
        "xyChart": {
          "dataSets": [
            {
              "timeSeriesQuery": {
                "timeSeriesFilter": {
                  "filter": "metric.type=\"agent.googleapis.com/cpu/load_1m\" AND resource.type=\"gce_instance\"",
                  "aggregation": {
                    "alignmentPeriod": "60s",
                    "perSeriesAligner": "ALIGN_MEAN"
                  }
                }
              },
              "plotType": "LINE"
            }
          ],
          "yAxis": {
            "label": "Load",
            "scale": "LINEAR"
          }
        }
      },
      {
        "title": "Apache Requests",
        "xyChart": {
          "dataSets": [
            {
              "timeSeriesQuery": {
                "timeSeriesFilter": {
                  "filter": "metric.type=\"workload.googleapis.com/apache.requests\" AND resource.type=\"gce_instance\"",
                  "aggregation": {
                    "alignmentPeriod": "60s",
                    "perSeriesAligner": "ALIGN_RATE"
                  }
                }
              },
              "plotType": "LINE"
            }
          ],
          "yAxis": {
            "label": "Requests/s",
            "scale": "LINEAR"
          }
        }
      }
    ]
  }
}
EOF

gcloud monitoring dashboards create --config-from-file="dashboard.json"
```

</details>

## **Task 5. Create a log-based metrics**

- Next, **create** a **log based metric** that **filters** for the following values:
    - **Resource Type** = `VM`
    - **Logname** = `apache-access`
    - **Text Payload** = `textPayload:"200"`
- **Explore** the **log-based metrics** by selecting the metric `VM Instance > Apache > Workload/apache.requests`.


<details>
<summary> <strong>SOLUTION: TASK 5</strong> </summary>

```bash
# ---------------------------------------------------------
# Task 5: Create Log-Based Metric
# ---------------------------------------------------------
gcloud logging metrics create "${METRIC_NAME}" \
 --description="Count of Apache HTTP 200 responses" \
 --log-filter='resource.type="gce_instance" AND logName:"apache-access" AND textPayload:"200"'
```

</details>



