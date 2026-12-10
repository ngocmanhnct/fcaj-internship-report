---
title: "Event 2"
date: 2026-11-28
weight: 2
chapter: false
pre: " <b> 4.2. </b> "
---

# AWS re:Invent 2026 Watch & Build Party – Ho Chi Minh City

### Event details

+ **Date:** 09:00–12:00, Saturday, 05/12/2026
+ **Location:** Floor 26, Bitexco Financial Tower, Ho Chi Minh City (in person)
+ **Organizer:** AWS Student Builder Group HUFLIT
+ **Role:** Attendee and Build Time contestant

### Purpose of the event

A quick look at the Kiro announcements from AWS re:Invent 2026, followed by a hands-on session where attendees build a full-stack app with Kiro using an AI-SDLC approach. The event was open to everyone interested in technology and friendly to beginners.

### Agenda

+ 09:00: Opening
+ 09:10: Watch Party, highlights of the Kiro session at AWS re:Invent 2026
+ 09:25: Talk: Kiro and AI-SDLC
+ 09:45: Build Fullstack App challenge announced
+ 09:55: Build Time, a 90-minute mini-hackathon with Kiro
+ 11:25: Lucky Spin
+ 11:40: Awards and closing

### Key takeaways

In Build Time, I used Kiro with the AgentWorks workflow to build a full-stack web shop in 90 minutes for Take Ownership, a store selling refurbished laptops, phones and tablets. I competed together with Huỳnh Gia Định.

+ **AgentWorks workflow:** Kiro analyses the requirements and writes a plan before coding and testing. Each step's documents live in `agentworks-docs/` (requirements, execution plan, audit log).
+ **Result:** a store with search, filters by category and grade, sorting, cart and checkout; admin pages for products and orders; an overview page; order lookup by phone number; and a battery filter as our own proposed feature. Stack: React + Vite, FastAPI, SQLite; tests with Vitest, pytest and Playwright.
+ **Problems during the contest:** Bedrock throttled requests while the whole room was running; the app built but showed a blank page because TypeScript types were imported without `type` while `verbatimModuleSyntax` was on; the e2e test first shared the database with the real app, so it had to move to its own database and ports.
+ **Contest repo:** [https://github.com/ngocmanhnct/take-ownership](https://github.com/ngocmanhnct/take-ownership)

### Lessons learned and how I apply them

+ Writing requirements and a plan before coding keeps an AI agent closer to scope, but I still have to check its output: Kiro reported a product comparison feature that was not in the code, so the work has to be checked against the code before submitting.
+ Reading the exact error line makes fixes fast: the blank page needed only 8 import lines changed.
+ Tests must stay away from real data, with their own database and ports for e2e tests.
+ Commit small working pieces instead of one large commit at the end.
+ I will apply this in future projects: write requirements and a plan before letting AI write code, and always verify the result myself.

### Check-in photo

![Event 2 check-in photo](/images/4-EventParticipated/4.2-Event2/checkin.jpg)

Giveaway I received at the event: an AWS water bottle.

![AWS water bottle from the event](/images/4-EventParticipated/4.2-Event2/qua-tang.jpg)
