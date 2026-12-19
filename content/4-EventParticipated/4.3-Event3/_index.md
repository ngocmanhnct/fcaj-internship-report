---
title: "Event 3"
date: 2026-11-28
weight: 3
chapter: false
pre: " <b> 4.3. </b> "
---

# The Software Factory: What Will Future Engineers Do When AI Writes the Code?

### Event details

+ **Date:** 09:00, Saturday, 19/12/2026 (a 3-hour workshop)
+ **Location:** AWS office, Floor 26, Bitexco Financial Tower, Ho Chi Minh City (in person)
+ **Organizers:** DurrowJones and First Cloud AI Journey (FCAJ)
+ **Role:** Attendee

### Purpose of the event

A session for IT students on one question: when AI agents take over most of the programming, which core skills do engineers need? It moved from AI-assisted coding and agentic development to the Software Factory model, followed by Q&A and networking at the AWS office.

### Speakers

+ **Mr. Anurag (Anu)**, CEO of DurrowJones
+ **Mr. Nguyễn Hoài Nhân**, AI Engineering Lead

### Key takeaways

The question running through the workshop: when AI writes almost all the code, what is left for engineers to do? It opened with two controversial questions: should code no longer be written by humans, and should it no longer be reviewed by humans?

**1. Agents write the code; verification is the bottleneck**

+ The bottleneck moved from infrastructure (before 2001) to people (2001–2022), and now to trust and governance, because AI produces code faster than people can review it.
+ Engineers work in the outer harness around the agent: CLAUDE.md, Skills, MCP, Hooks, Governance. The two inner layers (the model and Claude Code) are built by Anthropic.
+ Instead of writing prompt after prompt, design the loop (Goal, Act, Observe, Adjust, Stop) with a concrete goal, give the right context at the right time, and pick the right model for each job.
+ Risks: the speed gap, security gap, compliance gap, cost gap, comprehension debt, intent debt, and above all "cognitive surrender" (no longer thinking and believing everything the AI says).

**2. Five trade-offs** (there is no universal answer; each project picks its own balance)

+ Speed vs quality: code written fast but hard to maintain is not necessarily fast.
+ Autonomy vs control: the more autonomous the AI, the less people see; who decides the boundary?
+ Generation vs verification: generating code is cheap, verifying it is expensive; the writer should not be the only checker.
+ Power vs safety: PostHog once built 44 fixed tools, then let the agent write its own code in a sandbox instead.
+ Productivity vs learning: if AI does the entry-level work, how do juniors learn judgement?

**3. The Software Factory**

+ A factory moves most manual steps into safe infrastructure: work comes from a queue, each agent has an isolated environment, and verification runs before human review.
+ The competitive advantage shifts from the code already written to the factory that produces code (an idea from Guillermo Rauch, Vercel).
+ StrongDM: people write specs and scenarios, agents iterate until it works, under two rules: "no human writes code, no human reviews code". DurrowJones adds Rule 3: the business must approve.
+ The DurrowJones factory (already launched for some European customers) runs interview, triage, plan, test-driven, build, review, UAT, release and production, with five human-approved gates (product owner, architect, developer, product owner, release manager).
+ The level of autonomy depends on the project: custom, rule-heavy, high-risk applications keep many gates; standard, low-risk applications get more autonomy. Start with many gates and remove them only once the results are trusted.

**4. The next generation of engineers:** three skills, illustrated with a single-item refund ($20 out of a $60 order)

+ **Systems thinking:** see that a refund touches payments, inventory, the ledger and notifications; record decisions as ADRs ("a refund is a new record, the old one is not edited").
+ **Engineering judgement:** 12 green tests do not mean done; validation showed only 2 of 4 acceptance criteria were proven (an order with a 10% discount was refunded $20 instead of $18). The checker must not be the agent that wrote the code.
+ **System ownership:** leave an as-built note, a decision log and a runbook, so a 2 a.m. incident does not need the author on the phone.

### Lessons learned and how I apply them

Tomorrow's engineers may write less code, but they have to decide more: what needs to be built, how it should be built, and they are accountable for what is delivered.

### Check-in photo

![Event 3 check-in photo](/images/4-EventParticipated/4.3-Event3/checkin.jpg)

*Taken at the AWS office on the morning of 19/12/2026; the faces of the people sitting behind are blurred.*
