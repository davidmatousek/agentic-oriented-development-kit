# Full PRD Template

Used for Infrastructure PRDs and when `--full` is passed. The template selection rule is in `.claude/skills/aod-define/SKILL.md`. Write the PRD from the template below. Before writing Non-Functional Requirements, apply the type-conditional NFR rule in that file and leave out what it excludes. Replace `{NNN}` and `{topic}` with the feature's values, and `specs/{NNN}-{topic}` with the real specs directory when it has another name.

````markdown
# [Feature Name] - Product Requirements Document
**Created**: YYYY-MM-DD
**Author**: product-manager
**Reviewers**: [product-manager; architect when one reviews]
**Phase**: [Phase 1 / Phase 2 / etc.]
**Priority**: [P0 / P1 / P2]

## 📋 Executive Summary
### The One-Liner
[One sentence that a 10-year-old could understand]

### Problem Statement
[What problem are we solving? Who has this problem? How painful is it?]

### Proposed Solution
[High-level approach to solving the problem]

### Success Criteria
[How we'll know we succeeded: specific, measurable metrics]

### Timeline
Sized at Plan: see `specs/{NNN}-{topic}/feasibility-check.md`

## 🎯 Strategic Alignment
### Product Vision Alignment
**Reference**: [Link to docs/product/01_Product_Vision/product-vision.md]

[How does this feature support our product vision?]

### OKR Support
**Reference**: [Link to docs/product/06_OKRs/YYYY-QN.md]

**Objective**: [Which objective does this support?]
**Key Results**:
- [KR1]: [How this feature moves the needle]
- [KR2]: [Impact on this metric]

### Roadmap Fit
**Reference**: [Link to docs/product/03_Product_Roadmap/phase-N.md]

**Phase**: [Which phase is this in?]
**Week**: [Which week of the phase?]
**Dependencies**: [What must be complete first?]

## 🧑‍💼 Target Users & Personas
**Reference**: [Link to target-users.md in docs/product/01_Product_Vision/, when it exists]

### Primary Persona: [Persona Name]
- Role and experience: [Job title, technical level, domain expertise]
- Goals and pain points: [What they're trying to achieve; current challenges]

**Why This Matters to Them**: [Specific value this feature delivers to this persona]

### Secondary Persona: [Persona Name]
[Repeat the structure above]

## 📖 User Stories
Use the Job Story form: **When** [situation], **I want to** [action], **so I can** [outcome].

#### US-[ID]: [Story Title]
**When**: [Situation/context that triggers this need]
**I want to**: [What the user wants to do]
**So I can**: [The benefit/outcome they expect]

**Acceptance Criteria**:
- **Given** [context], **when** [action], **then** [outcome]
- **Given** [context], **when** [action], **then** [outcome]

**Priority**: [P0 / P1 / P2]

[Repeat for each user story]

## 🎨 User Experience Requirements
### Customer Journey Context
**Reference**: [Link to docs/product/04_Journey_Maps/]

**Journey Stage, Touchpoints, Emotions**: [Which stage? Where does the user interact? How should they feel, and what frustrations are we removing?]

### Key User Flows
#### Flow 1: [Flow Name]
1. User [starts at this state/page] and [performs this action]
2. System [responds with this]; user [sees this feedback]
3. User [achieves this outcome]

**Happy Path**: [Describe the ideal scenario]
**Edge Cases**: [What could go wrong? How do we handle it?]

[Repeat for each major flow]

### UI/UX Considerations
- **Information Architecture**: [How is information organized? What is the navigation structure?]
- **Progressive Disclosure**: [What do users see first? What is revealed with interaction?]
- **Error Prevention**: [How do we prevent mistakes? What validation happens when?]
- **Feedback Patterns**: [How do we communicate system state and respond to actions?]

## ⚙️ Functional Requirements
### Core Capabilities
#### Requirement 1: [Capability Name]
**Description**: [What this capability does]
**Inputs**: [What data/actions are required?]
**Processing**: [What happens in the system?]
**Outputs**: [What is the result?]

**Business Rules**: [Rules that constrain this capability]
**Edge Cases**: [Case]: [How we handle it]

[Repeat for each core capability]

### Data Requirements
**Data Model**:
```
Entity: [Name]
Fields:
  - [field_name]: [type] - [description]
Relationships:
  - [relationship description]
```

**Validation Rules**: [Field]: [Validation requirements]
**Data Lifecycle**: [When and how data is created, updated and deleted; how long it is kept]

### Integration Requirements
- **External Systems**: [System]: [What data is exchanged? Protocol?]
- **APIs**: [Endpoint]: [Purpose, inputs, outputs]
- **Events/Webhooks**: [Event]: [When triggered? Payload?]

## 🚀 Non-Functional Requirements
### Performance Requirements
- **Response Time**: API endpoints [< Xms at p95]; page load [< Xs for initial render]; search [< Xs]
- **Throughput**: [N concurrent users]; [N requests per second]; [N records/documents]
- **Scalability**: [Horizontal and vertical scaling; 6-month and 12-month growth projection]

### Reliability Requirements
- **Availability**: [Target uptime; acceptable downtime per month; maintenance windows]
- **Error Handling**: [Graceful degradation; retry and backoff; user feedback]
- **Data Integrity**: [ACID guarantees; backup frequency and retention; RTO and RPO]

### Security Requirements
- **Authentication**: [Method: JWT / OAuth / SAML; session timeout and refresh; MFA required or optional]
- **Authorization**: [Access control: RBAC / ABAC / ACL; who can do what; audit logging]
- **Data Protection**: [Encryption at rest and in transit; PII handling; GDPR / CCPA / SOC 2]

### Accessibility Requirements
- **WCAG Compliance**: [Level A / AA / AAA]
- **Screen Reader Support**: [Required? Which screen readers?]
- **Keyboard Navigation**: [Full keyboard access? Shortcuts?]
- **Color Contrast**: [Minimum contrast ratios]
- **Internationalization**: [Languages; date, time and currency formats; right-to-left support]

## 📊 Success Metrics
### Primary Metrics (Leading Indicators)
**Metric 1**: [Metric name]
- **Definition**: [How is it measured?]
- **Baseline → Target**: [Current state → goal state]
- **Timeline / Owner**: [When measured? Who tracks it?]

[Repeat for each metric]

### Secondary Metrics (Lagging Indicators)
[Same structure as above]

### User Satisfaction Metrics
- **NPS**: [Current score → target]
- **CSAT**: [Current score → target]
- **Feature Adoption**: [DAU target; WAU target; X% activation within Y days]

### Business Metrics
- **Revenue Impact**: [How does this drive revenue?]
- **Cost Savings**: [How does this reduce costs?]
- **Efficiency Gains**: [How does this improve productivity?]

## 🔍 Scope & Boundaries
### In Scope (MVP / Phase 1)
**Must Have (P0)**:
- ✅ [Feature]: [Why critical?]

**Should Have (P1)**:
- 🎯 [Feature]: [Why important?]

### Out of Scope (Future Phases)
**Could Have (P2)**, not in MVP:
- 🔮 [Feature]: [Deferred to Phase N because...]

**Won't Have**, explicitly excluded:
- ❌ [Feature]: [Why not?]

### Assumptions
- [Assumption about users, technology, or environment]

**Validation Needed**:
- [ ] [Assumption]: [How will we validate?]

### Constraints
**Technical Constraints**:
- [Constraint]: [Why? Impact?]

**Business Constraints**:
- Budget: [Any cost limits?]
- Timeline: [Hard deadlines?]
- Resources: [Team size? Availability?]

**External Dependencies**:
- [Dependency]: [What do we need from whom? When?]

## 🛣️ Timeline & Milestones
Sized at Plan: see `specs/{NNN}-{topic}/feasibility-check.md`

### Key Milestones
| Milestone | Target Date | Owner | Status |
|-----------|-------------|-------|--------|
| Design Mockups | YYYY-MM-DD | designer | 📋 Pending |
| Testing Complete | YYYY-MM-DD | tester | 📋 Pending |
| Production Deploy | YYYY-MM-DD | devops | 📋 Pending |
| User Validation | YYYY-MM-DD | product-manager | 📋 Pending |

Legend: ✅ Complete | 🟢 On Track | 🟡 In Review | 📋 Pending | 🔴 Blocked

## ⚠️ Risks & Dependencies
### Technical Risks
**Risk 1**: [Risk description]
- **Likelihood**: [High / Medium / Low]
- **Impact**: [High / Medium / Low]
- **Mitigation**: [How we reduce the risk]
- **Contingency**: [What if it happens?]

[Repeat for each risk]

### Business Risks
[Same structure as above]

### Dependencies
- **Internal**: [Team/Feature]: [What do we need? When? Who owns?]
- **External**: [Vendor/Partner]: [What do we need? When? Who owns?]

**Dependency Graph**:
```
[This Feature]
  ├─ Depends on: [Feature/Service]
  └─ Blocks: [Feature/Service]
```

## ❓ Open Questions
**Format**: [Question] - [Owner] - [Due Date] - [Status]

- [ ] **Product**: [User behavior, requirements, scope or priorities]
- [ ] **Technical**: [Architecture, implementation, performance or scalability]
- [ ] **Design**: [UX or visual design]
- [ ] **Business**: [Business model or pricing]

## 📚 References
### Product Documentation
Links to docs/product/: 01_Product_Vision/, 03_Product_Roadmap/, 04_Journey_Maps/, 05_User_Stories/, 06_OKRs/

### Technical Documentation
- Constitution (.aod/memory/constitution.md), architecture docs, API docs

### Research & Analysis
- Feature Research: [Link to specs/{NNN}-{topic}/research.md]
- User, competitive and market research: [Links]

### External Resources
- [Resource]: [Link]

## ✅ Approval & Sign-Off
### PRD Review Checklist
**Product Manager** (product-manager):
- [ ] Problem statement is clear and user-focused
- [ ] User stories have measurable acceptance criteria
- [ ] Success metrics are defined and measurable
- [ ] Scope is bounded, and fits any date the owner gave
- [ ] Risks and dependencies identified
- [ ] Aligns with product vision and OKRs

**Design** (if applicable):
- [ ] UX requirements are clear
- [ ] User flows are complete
- [ ] Accessibility requirements defined

## 📝 Version History
| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | YYYY-MM-DD | product-manager | Initial PRD |

## Appendix A: User Research Findings
[Interviews, surveys, analytics]

## Appendix B: Technical Spikes
[Results from technical feasibility investigations]

## Appendix C: Design Explorations
[Early mockups, wireframes, prototypes]
````
