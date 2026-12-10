---
title: "Event 1"
date: 2026-11-28
weight: 1
chapter: false
pre: " <b> 4.1. </b> "
---

# First Cloud AI Journey Meetup

### Event details

+ **Date:** 09:00–12:00, Saturday, 24/10/2026
+ **Location:** Floor 26, Bitexco Financial Tower, 02 Hai Trieu St., Saigon Ward, Ho Chi Minh City (in person)
+ **Organizer:** AWS Study Group / First Cloud AI Journey (FCAJ) Community
+ **Role:** Attendee

### Purpose of the event

A meetup of the FCAJ community where engineers and AWS Community Builders shared how they use AWS in real projects: voice AI, sharing resources across accounts, automated security testing and running AI agents.

### Speakers

+ Kiet Tran – Revve AI
+ Long Huynh – Styl Solution
+ Thinh Nguyen – Styl Solution
+ Xuan An – Leader, AWS Student Builder Group HCMUTE
+ Khoa Kieu – Tech Lead, ACB
+ Nghi Danh – AWS Community Builder

### Key takeaways

1. **Hear, Think, Speak: Building a Vietnamese voice-AI contact center on AWS** (Kiet Tran – Revve AI): presented a low-latency voice AI architecture, with a live demo of an AI voice agent conducting a Vietnamese screening interview for a Cloud Engineer role.
2. **AWS Resource Access Manager** (Long Huynh – Styl Solution): explained how to safely share resources across AWS Organization accounts by combining IAM policies with Service Control Policies (SCPs).
3. **AWS Pentest with AWS Continuum / Security Agent** (Thinh Nguyen – Styl Solution): demonstrated early infrastructure security checks, reviewing Terraform code directly on GitLab/GitHub pull requests and running automated pentesting with Security Agent on SIT/UAT environments before deployment.
4. **Amazon Bedrock AgentCore** (Xuan An – Leader, AWS Student Builder Group HCMUTE): covered running AI agents in production with Agent Runtime (microVMs) and tiered memory: synchronous short-term and asynchronous long-term.
5. **Kiro Crew** (Khoa Kieu – Tech Lead, ACB, and Nghi Danh – AWS Community Builder): showcased running AI agents 24/7 for code review and system checks, generating Artifacts, managing the context window (Auto Compact at 70–90%, breaking down context), and setting Guardrails to prevent infrastructure deletion or secret leaks.

### Lessons learned and how I apply them

+ **Voice AI (Session 1):** learned practical techniques for reducing latency in real-time voice processing on AWS.
+ **Multi-account IAM and RAM (Session 2):** because this session went deep into enterprise IAM and AWS Organization governance, I did not absorb as much from it yet and need to solidify core IAM concepts first.
+ **Automated security (Session 3):** gained awareness of how automated cloud security and pentesting pipelines catch misconfigurations early at the pull request and SIT/UAT stages.
+ **Discovering Amazon Bedrock (Session 4):** this session introduced me to Amazon Bedrock and gave me a clear picture of how AgentCore manages runtime isolation and memory.
+ **A new way to use AI (Session 5):** discovered a practical workflow for applying AI agents in software engineering and operations, especially managing context windows, cleaning old memories and enforcing security guardrails.

**Applying it to my workshop:** my workshop uses Amazon Bedrock (Knowledge Bases and Guardrails) for an internal document Q&A assistant, masks ID card and phone numbers with Guardrails, and gives each component its own least-privilege IAM role.

### Check-in photo

![Event 1 check-in photo](/images/4-EventParticipated/4.1-Event1/checkin.jpg)
