# Monitoring in Google Cloud: Challenge Lab

[https://www.skills.google/course_templates/747/labs/613029](https://www.skills.google/course_templates/747/labs/613029)

## Overview

As a junior cloud engineer, you are part of a team of people assigned to manage Google Cloud resources in your organization. One of your job requirements in this role is to use the **Cloud Logging** and **Cloud Monitoring services** to **monitor Apache Web Server activities** installed on a **virtual machine (VM)** instance.

For this challenge, you have been tasked with **installing** the **Cloud Monitoring** and **Cloud Logging agents** on the **VM** via **SSH**, create an **alert policy for Apache Web Server**, set **uptime checks** for the **VM**, configure a **dashboard**, and add a **log-based metric for the server** that's installed on the VM.

You need to:

- **Install** the **Cloud Monitoring** and **Cloud Logging agents**.
- Add an **uptime check** and **alert policy** for Apache Web Server.
Create a dashboard and chart for the VM and Apache Web Server each.
Create a log-based metric.
For this challenge lab, a virtual machine (VM) instance named Instance Name has been configured that has Apache Web Server installed for you to complete the tasks.


> [!NOTE]
> **SSH** (**Secure Shell**) is a **network protocol** that lets you **securely connect to and control a remote computer** (like a Linux virtual machine in Google Cloud) over an **encrypted command-line connection**. In practice, it acts as a **secure tunnel** between your terminal and the remote machine:
> - **Encrypted**: Everything you type (commands, passwords, output) is scrambled in transit so nobody on the network can eavesdrop.
> - **Key-based authentication**: Instead of just a password, SSH usually uses cryptographic key pairs (a public key on the VM and a private key on your machine/Cloud Shell) to prove your identity.
> - **Remote command execution**: Once connected, you can run commands directly on the VM as if you were sitting right in front of it—or pass a single command remotely
> ----------------------------------------------------------------------------
> **Apache** (officially the **Apache HTTP Server**) is one of the most widely used **free**, **open-source** web servers in the world. Its job is to **sit on a computer** (like the VM in your lab), **listen for incoming requests from browsers** or **tools** like `curl`, and s**end back the requested website files** (HTML, images, CSS, etc.) over **HTTP** or **HTTPS**.