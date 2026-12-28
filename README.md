
<a id="top"></a>

<!-- ==================== HERO SECTION ==================== -->

<div align="center">

<img width="100%" src="https://capsule-render.vercel.app/api?type=waving&color=0:020617,25:312e81,50:7c3aed,75:0891b2,100:020617&height=320&section=header&text=AGENT%20LOCAL&fontSize=75&fontColor=ffffff&animation=fadeIn&fontAlignY=30&desc=Your%20AI.%20Your%20Memory.%20Your%20Device.&descSize=22&descAlignY=53"/>

<img src="https://readme-typing-svg.demolab.com?font=JetBrains+Mono&weight=600&size=21&pause=1000&color=A78BFA&center=true&vCenter=true&width=850&lines=100%25+On-Device+Artificial+Intelligence;No+Cloud.+No+Remote+AI+Servers.;Your+Personal+Knowledge.+Your+Control.;Intelligence+That+Never+Leaves+Your+Device."/>

<br/>

<img src="https://img.shields.io/badge/OFFLINE-FIRST-10B981?style=for-the-badge&logo=shield&logoColor=white"/>
<img src="https://img.shields.io/badge/GEMMA_3-1B-8B5CF6?style=for-the-badge&logo=google&logoColor=white"/>
<img src="https://img.shields.io/badge/FLUTTER-02569B?style=for-the-badge&logo=flutter&logoColor=white"/>
<img src="https://img.shields.io/badge/AES_256-GCM-06B6D4?style=for-the-badge&logo=letsencrypt&logoColor=white"/>
<img src="https://img.shields.io/badge/ANDROID-3DDC84?style=for-the-badge&logo=android&logoColor=white"/>
<img src="https://img.shields.io/badge/DATABASE-SQLCipher-3B82F6?style=for-the-badge"/>

<br/><br/>

# Your life is connected. Your AI memory should be too.

**A completely local, privacy-first personal AI assistant that transforms everyday digital information into intelligent, connected, searchable and encrypted personal memory.**

<br/>

<a href="#overview"><img src="https://img.shields.io/badge/EXPLORE_PRODUCT-7C3AED?style=for-the-badge&logo=rocket&logoColor=white"/></a>
<a href="#application-tabs"><img src="https://img.shields.io/badge/EXPLORE_APPLICATION-2563EB?style=for-the-badge&logo=flutter&logoColor=white"/></a>
<a href="#security"><img src="https://img.shields.io/badge/PRIVACY_AND_SECURITY-059669?style=for-the-badge&logo=shield&logoColor=white"/></a>
<a href="#quickstart"><img src="https://img.shields.io/badge/GET_STARTED-0891B2?style=for-the-badge&logo=gnubash&logoColor=white"/></a>

<br/><br/>

[Overview](#overview) •
[Privacy](#privacy-first) •
[Features](#features) •
[Application Tabs](#application-tabs) •
[AI Chat](#memory-retrieval) •
[Architecture](#architecture) •
[Developer Guide](#quickstart)

</div>

---

<a id="overview"></a>

<div align="center">

## Intelligence Without Compromise

*Personal intelligence should remain personal.*

</div>

Agent Local is a completely offline, on-device personal AI assistant built using Flutter, Google Gemma 3, MediaPipe, SQLCipher and a custom personal knowledge graph engine.

Every day, valuable personal information is distributed across conversations, notifications, documents, applications and notes. Traditional AI assistants often require users to repeatedly provide this information or transfer it to remote cloud infrastructure.

Agent Local takes a fundamentally different approach.

It transforms everyday information into persistent personal knowledge that can be searched, visualized, connected and retrieved by an AI assistant running directly on your device.

**Your information does not need to leave your device for AI inference, memory extraction, vector generation or knowledge retrieval.**

<table>
<tr>
<td align="center" width="25%">

### 🧠 1B

**Model Parameters**

Gemma 3

</td>
<td align="center" width="25%">

### ⚡ 2048

**Context Tokens**

Local Inference

</td>
<td align="center" width="25%">

### 🔮 256D

**Vector Dimensions**

Local Embeddings

</td>
<td align="center" width="25%">

### 🔐 256-bit

**Encryption**

AES-GCM

</td>
</tr>
<tr>
<td align="center">

### 100%

Offline Inference

</td>
<td align="center">

### 0

Cloud AI APIs

</td>
<td align="center">

### 6

Memory Interfaces

</td>
<td align="center">

### 1

Personal AI Engine

</td>
</tr>
</table>

---

## What Does Agent Local Actually Do?

Imagine receiving a notification containing the following information:

> Rahul is working on Project Alpha using Flutter. The project deadline is 15 January 2027.

Instead of allowing this information to disappear into notification history, Agent Local can transform it into structured, persistent personal memory.

```mermaid
flowchart LR
    A["📱 Everyday Information"] --> B["🔐 Local Encryption"]
    B --> C["🧠 On-Device AI"]
    C --> D["🕸️ Connected Knowledge"]
    D --> E["💬 Personal AI Answers"]

    classDef input fill:#164E63,stroke:#22D3EE,color:#FFFFFF
    classDef security fill:#064E3B,stroke:#34D399,color:#FFFFFF
    classDef ai fill:#4C1D95,stroke:#A78BFA,color:#FFFFFF
    classDef output fill:#1E3A8A,stroke:#60A5FA,color:#FFFFFF

    class A input
    class B security
    class C ai
    class D,E output
```

The assistant can identify people, projects, technologies, deadlines, organizations and relationships, while preserving this information inside encrypted local storage.

Later, you can simply ask your personal AI:

<table>
<tr>
<td width="25%">

**👤 You**

</td>
<td>

Who is working on Project Alpha?

</td>
</tr>
<tr>
<td>

**🧠 Agent Local**

</td>
<td>

Rahul is working on Project Alpha.

</td>
</tr>
<tr>
<td>

**👤 You**

</td>
<td>

What technology is the project using?

</td>
</tr>
<tr>
<td>

**🧠 Agent Local**

</td>
<td>

Project Alpha uses Flutter.

</td>
</tr>
<tr>
<td>

**👤 You**

</td>
<td>

When is the project deadline?

</td>
</tr>
<tr>
<td>

**🧠 Agent Local**

</td>
<td>

The project deadline is **15 January 2027**.

</td>
</tr>
<tr>
<td>

**👤 You**

</td>
<td>

What is Rahul's salary?

</td>
</tr>
<tr>
<td>

**🧠 Agent Local**

</td>
<td>

Information not available in memory.

</td>
</tr>
</table>

*Illustrative examples of the intended memory-grounded behavior.*

---

<a id="privacy-first"></a>

<div align="center">

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:020617,50:064E3B,100:020617&height=110&text=PRIVACY%20BY%20DESIGN&fontSize=38&fontColor=FFFFFF"/>

## 🔐 Your Device Is Your Personal AI Server

**No remote inference. No cloud memory database. No external AI API dependency.**

<img src="https://img.shields.io/badge/AI_PROCESSING-100%25_LOCAL-059669?style=for-the-badge"/>
<img src="https://img.shields.io/badge/DATA_STORAGE-ON_DEVICE-0891B2?style=for-the-badge"/>
<img src="https://img.shields.io/badge/CLOUD_AI_APIs-ZERO-7C3AED?style=for-the-badge"/>

</div>

Privacy is not an optional mode in Agent Local. It is the foundation of the application's architecture.

The AI model, knowledge extraction pipeline, memory database, vector engine and retrieval system are designed to operate directly within the user's device.

```mermaid
flowchart TB

    subgraph DEVICE["🔐 YOUR DEVICE — LOCAL PRIVACY BOUNDARY"]

        direction TB

        A["📱 Notifications"]
        B["📄 Local Documents"]
        C["✍️ Personal Notes"]

        A --> D["User-Controlled Filtering"]
        B --> E["AES-256-GCM Encryption"]
        C --> E
        D --> E

        E --> F["Encrypted Source Storage"]

        F --> G["Gemma 3 · Local Inference"]
        F --> H["Local Vector Embedder"]

        G --> I["Entities · Relationships · Facts"]
        H --> J["256D Vector Memory"]

        I --> K[("SQLCipher Encrypted Database")]
        J --> K

        K --> L["Interactive Knowledge Graph"]
        K --> M["Personal AI Chat"]
        K --> N["Memory Management"]

    end

    classDef input fill:#164E63,stroke:#22D3EE,color:#FFFFFF
    classDef privacy fill:#064E3B,stroke:#34D399,color:#FFFFFF
    classDef ai fill:#4C1D95,stroke:#A78BFA,color:#FFFFFF
    classDef memory fill:#1E3A8A,stroke:#60A5FA,color:#FFFFFF

    class A,B,C input
    class D,E,F,K privacy
    class G,H ai
    class I,J,L,M,N memory

    style DEVICE fill:#020617,stroke:#10B981,stroke-width:3px,color:#FFFFFF
```

<table>
<tr>
<td width="50%" valign="top">

### 🧠 Local Intelligence

- AI inference runs on your device.
- No remote inference server is required.
- No external AI API is required.
- Knowledge extraction happens locally.
- Responses are generated locally.
- Installed inference works without internet.

</td>
<td width="50%" valign="top">

### 🔐 Encrypted Personal Memory

- AES-256-GCM file encryption.
- SQLCipher encrypted database.
- Independent encryption keys.
- Secure master key storage.
- Authenticated encryption.
- Encrypted pipeline logs.

</td>
</tr>
<tr>
<td valign="top">

### 🎛️ User-Controlled Information

- Enable or disable notification sources.
- Configure application-specific rules.
- Exclude sensitive words and phrases.
- Inspect stored information.
- Edit personal knowledge.
- Delete unwanted memory.

</td>
<td valign="top">

### 🛡️ No Cloud AI Dependency

- No cloud vector database.
- No remote knowledge graph server.
- No remote embedding generation.
- No external LLM processing.
- No internet requirement for installed inference.

</td>
</tr>
</table>

### Cloud-Based AI vs Agent Local

| Capability | Conventional Cloud AI | Agent Local |
|:---|:---|:---|
| AI inference | Remote infrastructure | On-device |
| Personal memory | May use cloud storage | Encrypted local database |
| Knowledge extraction | Often remote | Local Gemma 3 |
| Embedding generation | Often external API | Pure Dart local engine |
| Internet for inference | Generally required | Not required after installation |
| Knowledge management | Provider dependent | Direct user controls |
| Resource monitoring | Limited local visibility | Live RAM and CPU telemetry |

> [!IMPORTANT]
> Agent Local is designed to perform AI inference, knowledge extraction, memory processing, encryption and retrieval locally. No cloud AI backend is required.

> [!NOTE]
> Local processing and encryption protect personal information, but device security, notification permissions, key management and application integrity remain important. Externally hosted README graphics are documentation assets, not dependencies of the local AI engine.

---

<a id="features"></a>

<div align="center">

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:020617,50:312E81,100:164E63&height=100&text=EXPLORE%20THE%20INTELLIGENCE%20ENGINE&fontSize=30&fontColor=FFFFFF"/>

## ✨ Everything You Need for a Private Personal AI Experience

</div>

<table>
<tr>
<td width="50%" valign="top">

<img src="https://img.shields.io/badge/01-ON_DEVICE_AI-7C3AED?style=for-the-badge&logo=google&logoColor=white"/>

### 🧠 On-Device Intelligence

Run Google Gemma 3 directly on your mobile processor using MediaPipe.

- Local LLM inference
- Streaming responses
- CPU-based execution
- No external AI APIs
- Isolated inference sessions

[Explore AI Engine →](#ai-engine)

</td>
<td width="50%" valign="top">

<img src="https://img.shields.io/badge/02-PRIVACY_ENGINE-059669?style=for-the-badge&logo=shield&logoColor=white"/>

### 🔐 Privacy by Design

Protect personal information with authenticated encryption and encrypted database storage.

- AES-256-GCM
- SQLCipher
- Secure key storage
- Independent encryption keys
- Encrypted pipeline logs

[Explore Security →](#security)

</td>
</tr>
<tr>
<td valign="top">

<img src="https://img.shields.io/badge/03-KNOWLEDGE_GRAPH-8B5CF6?style=for-the-badge&logo=neo4j&logoColor=white"/>

### 🕸️ Connected Intelligence

Transform unstructured information into meaningful relationships.

- Entity extraction
- Relationship mapping
- Fact management
- Interactive graph visualization
- Force-directed node layout

[Explore Knowledge Graph →](#knowledge-graph)

</td>
<td valign="top">

<img src="https://img.shields.io/badge/04-SMART_CAPTURE-F59E0B?style=for-the-badge&logo=android&logoColor=white"/>

### 🔔 Intelligent Notification Capture

Convert selected Android notifications into useful personal memory.

- App-specific monitoring
- Custom exclusion rules
- AND / OR filtering
- Automatic synchronization
- Promotional noise filtering

[Explore Notification Engine →](#notification-engine)

</td>
</tr>
<tr>
<td valign="top">

<img src="https://img.shields.io/badge/05-VECTOR_MEMORY-0891B2?style=for-the-badge&logo=databricks&logoColor=white"/>

### 🔮 Local Vector Memory

Retrieve relevant information using lightweight feature-hashing vectors.

- 256-dimensional embeddings
- Overlapping text chunks
- Cosine similarity
- Keyword fallback
- Hybrid memory retrieval

[Explore Embeddings →](#vector-embeddings)

</td>
<td valign="top">

<img src="https://img.shields.io/badge/06-LIVE_TELEMETRY-EC4899?style=for-the-badge&logo=speedtest&logoColor=white"/>

### 📊 Real-Time Device Monitoring

Understand how the AI engine affects device resources.

- Live RAM monitoring
- Live CPU monitoring
- Dual radial gauges
- Color-coded utilization
- Detailed memory statistics

[Explore Telemetry →](#telemetry)

</td>
</tr>
</table>

---

<a id="application-tabs"></a>

<div align="center">

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:020617,50:164E63,100:312E81&height=100&text=KNOWLEDGE%20AND%20FILES&fontSize=32&fontColor=FFFFFF"/>

## Six Interfaces. One Connected Memory System.

[Graph](#graph-tab) •
[Files](#files-tab) •
[Facts](#facts-tab) •
[Embeddings](#embeddings-tab) •
[Entities](#entities-tab) •
[Apps](#apps-tab)

</div>

```mermaid
flowchart TB

    A["Agent Local Application"]

    A --> B["AI Chat"]
    A --> C["Knowledge & Files"]

    C --> D["Graph"]
    C --> E["Files"]
    C --> F["Facts"]
    C --> G["Embeddings"]
    C --> H["Entities"]
    C --> I["Apps"]

    D --> D1["Visual Knowledge"]
    E --> E1["Source Management"]
    F --> F1["Atomic Statements"]
    G --> G1["Vector Memory"]
    H --> H1["Entity Directory"]
    I --> I1["Notification Controls"]

    classDef rootStyle fill:#312E81,stroke:#A78BFA,color:#FFFFFF
    classDef graphStyle fill:#6D28D9,stroke:#C4B5FD,color:#FFFFFF
    classDef filesStyle fill:#0E7490,stroke:#67E8F9,color:#FFFFFF
    classDef factsStyle fill:#047857,stroke:#6EE7B7,color:#FFFFFF
    classDef vectorStyle fill:#1D4ED8,stroke:#93C5FD,color:#FFFFFF
    classDef entitiesStyle fill:#BE185D,stroke:#F9A8D4,color:#FFFFFF
    classDef appsStyle fill:#B45309,stroke:#FCD34D,color:#FFFFFF

    class A,B,C rootStyle
    class D,D1 graphStyle
    class E,E1 filesStyle
    class F,F1 factsStyle
    class G,G1 vectorStyle
    class H,H1 entitiesStyle
    class I,I1 appsStyle
```

<table>
<tr>
<td width="33%" valign="top">

### 🕸️ Graph

Visualize and manage connected personal knowledge.

[Explore Graph →](#graph-tab)

</td>
<td width="33%" valign="top">

### 📁 Files

Import, edit, encrypt and process local information.

[Explore Files →](#files-tab)

</td>
<td width="33%" valign="top">

### 💎 Facts

Inspect atomic statements associated with entities.

[Explore Facts →](#facts-tab)

</td>
</tr>
<tr>
<td valign="top">

### 🔮 Embeddings

Manage searchable local text vectors.

[Explore Embeddings →](#embeddings-tab)

</td>
<td valign="top">

### 👤 Entities

Create and manage structured knowledge entities.

[Explore Entities →](#entities-tab)

</td>
<td valign="top">

### 📱 Apps

Configure monitored applications and exclusion rules.

[Explore Apps →](#apps-tab)

</td>
</tr>
</table>

---

<a id="graph-tab"></a>

## 01 — Graph Tab

<img src="https://img.shields.io/badge/01-GRAPH_EXPLORER-7C3AED?style=for-the-badge&logo=neo4j&logoColor=white"/>

The Graph tab is the primary visual interface for exploring connected personal memory.

It transforms personal information into a visual network of people, projects, organizations, technologies, locations, dates and meaningful relationships.

*An interactive Neo4j-inspired graph running entirely inside Flutter, without requiring a Neo4j server or WebView.*

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryTextColor':'#FFFFFF','lineColor':'#94A3B8','fontFamily':'Arial'}}}%%
graph LR

    R(("Rahul"))
    A(("Project Alpha"))
    B(("Project Beta"))
    C(("Company"))
    F(("Flutter"))
    D(("Dart"))
    G(("Gemma 3"))
    S(("SQLCipher"))
    M(("Mumbai"))
    T(("15 Jan 2027"))
    P(("Project Manager"))
    AI(("Agent Local"))
    E(("AES-256-GCM"))

    R -->|works on| A
    R -->|works on| B
    R -->|works at| C
    R -->|reports to| P
    R -->|uses| F

    C -->|located in| M
    C -->|develops| AI

    A -->|deadline| T
    A -->|built with| F

    AI -->|powered by| G
    AI -->|built with| F
    AI -->|stores memory in| S
    AI -->|encrypted using| E

    F -->|uses language| D
    P -->|manages| A
    P -->|manages| B

    classDef person fill:#6D28D9,stroke:#C4B5FD,color:#FFFFFF,stroke-width:3px
    classDef project fill:#0E7490,stroke:#67E8F9,color:#FFFFFF,stroke-width:3px
    classDef company fill:#1D4ED8,stroke:#93C5FD,color:#FFFFFF,stroke-width:3px
    classDef tech fill:#047857,stroke:#6EE7B7,color:#FFFFFF,stroke-width:3px
    classDef location fill:#B45309,stroke:#FCD34D,color:#FFFFFF,stroke-width:3px
    classDef date fill:#BE185D,stroke:#F9A8D4,color:#FFFFFF,stroke-width:3px
    classDef product fill:#4338CA,stroke:#A5B4FC,color:#FFFFFF,stroke-width:4px

    class R,P person
    class A,B project
    class C company
    class F,D,G,S,E tech
    class M location
    class T date
    class AI product
```

<div align="center">

<img src="https://img.shields.io/badge/●_PERSON-8B5CF6?style=flat-square"/>
<img src="https://img.shields.io/badge/●_PROJECT-06B6D4?style=flat-square"/>
<img src="https://img.shields.io/badge/●_ORGANIZATION-3B82F6?style=flat-square"/>
<img src="https://img.shields.io/badge/●_TECHNOLOGY-10B981?style=flat-square"/>
<img src="https://img.shields.io/badge/●_LOCATION-F59E0B?style=flat-square"/>
<img src="https://img.shields.io/badge/●_DATE-EC4899?style=flat-square"/>

*Illustrative knowledge network. All nodes and relationships represent example data.*

</div>

### Interactive Graph Capabilities

<table>
<tr>
<td width="33%" valign="top">

### 🖱️ Drag Nodes

Move individual entities freely across the graph canvas.

</td>
<td width="33%" valign="top">

### 🔍 Pinch & Zoom

Zoom into individual relationships or explore the complete network.

</td>
<td width="33%" valign="top">

### 🧭 Pan Canvas

Navigate large knowledge networks using touch gestures.

</td>
</tr>
<tr>
<td valign="top">

### 🎯 Node Inspector

Tap an entity to inspect its facts, type and relationships.

</td>
<td valign="top">

### 🔎 Smart Search

Search entity names, entity types and relationship labels.

</td>
<td valign="top">

### 🎛️ Multi-Type Filters

Select multiple entity categories to isolate relevant knowledge.

</td>
</tr>
<tr>
<td valign="top">

### ➕ Linked Nodes

Create a new entity directly from an existing graph node.

</td>
<td valign="top">

### ✏️ Edit Knowledge

Modify entity names, types and relationship labels.

</td>
<td valign="top">

### 🗑️ Delete Knowledge

Remove unwanted entities and relationships.

</td>
</tr>
</table>

| Interface Component | Function |
|:---|:---|
| Graph canvas | Displays entities and relationships |
| Search | Finds nodes and edge labels |
| Type filter | Selects multiple entity categories |
| Node selection | Opens entity inspector |
| Edge selection | Opens relationship information |
| Linked node action | Creates connected knowledge |
| Edit | Updates existing knowledge |
| Delete | Removes selected knowledge |

<details>
<summary><b>Explore Graph Interaction Lifecycle</b></summary>

<br/>

```mermaid
stateDiagram-v2

    [*] --> GraphReady

    GraphReady --> NodeSelected: Tap node
    GraphReady --> EdgeSelected: Tap edge
    GraphReady --> Dragging: Drag node
    GraphReady --> Navigating: Pan or zoom
    GraphReady --> Filtering: Apply filter

    NodeSelected --> InspectFacts
    NodeSelected --> InspectRelationships
    NodeSelected --> EditEntity
    NodeSelected --> AddLinkedNode
    NodeSelected --> DeleteEntity

    EdgeSelected --> EditRelationship
    EdgeSelected --> DeleteRelationship

    Dragging --> GraphReady
    Navigating --> GraphReady
    Filtering --> GraphReady
    InspectFacts --> GraphReady
    InspectRelationships --> GraphReady
    EditEntity --> GraphReady
    AddLinkedNode --> GraphReady
    DeleteEntity --> GraphReady
    EditRelationship --> GraphReady
    DeleteRelationship --> GraphReady
```

</details>

> [!NOTE]
> The GitHub diagram is a visual representation of the knowledge graph. Dragging, zooming, editing and live node inspection are implemented inside the Agent Local Flutter application.

[Return to application tabs](#application-tabs)

---

<a id="files-tab"></a>

## 02 — Files Tab

<img src="https://img.shields.io/badge/02-ENCRYPTED_FILES-0891B2?style=for-the-badge&logo=files&logoColor=white"/>

The Files tab manages incoming personal information before it is converted into structured knowledge or vector memory.

It acts as an encrypted personal information inbox, allowing users to decide how their information should be processed.

### Supported Sources

- Android notifications
- Imported `.txt` documents
- Imported `.md` documents
- Manually written notes

### Illustrative File Interface

| File | Source | Status |
|:---|:---|:---|
| 🔒 `WhatsApp_20261227_205135_123.txt` | WhatsApp | Pending |
| 🔒 `Project_Alpha.txt` | Document | Pending |
| 🔒 `Personal_Notes.txt` | Manual note | Pending |

### Available File Actions

| View | Edit | To KG | Embed | Delete |
|:---:|:---:|:---:|:---:|:---:|
| Read | Modify | Extract knowledge | Generate vectors | Remove |

```mermaid
flowchart TD

    A["Pending File"] --> B{"User Action"}

    B --> C["View"]
    B --> D["Edit"]
    B --> E["To KG"]
    B --> F["Embed"]
    B --> G["Delete"]

    E --> H{"Extraction Mode"}
    H --> I["Automatic LLM"]
    H --> J["Manual Entry"]

    I --> K[("Knowledge Database")]
    J --> K
    F --> L[("Vector Database")]

    K --> M["Remove Processed Source"]
    L --> M

    classDef action fill:#164E63,stroke:#22D3EE,color:#FFFFFF
    classDef storage fill:#064E3B,stroke:#34D399,color:#FFFFFF

    class B,C,D,E,F,G,H,I,J action
    class K,L,M storage
```

The Files tab sorts incoming files newest first and supports automatic processing when enabled.

> [!IMPORTANT]
> Files are encrypted locally. Knowledge extraction and embedding generation take place on the device without transferring file contents to an external AI service.

[Return to application tabs](#application-tabs)

---

<a id="facts-tab"></a>

## 03 — Facts Tab

<img src="https://img.shields.io/badge/03-PERSONAL_FACTS-059669?style=for-the-badge"/>

The Facts tab presents explicit factual statements extracted from personal information.

Facts allow Agent Local to retrieve specific information without reconstructing every answer from graph relationships.

<table>
<tr>
<td width="50%">

### 👤 Rahul

**Attribute:** Role

Software Engineer

</td>
<td width="50%">

### 🚀 Project Alpha

**Attribute:** Deadline

15 January 2027

</td>
</tr>
<tr>
<td>

### 🏢 Company

**Attribute:** Location

Mumbai

</td>
<td>

### 🧠 Agent Local

**Attribute:** AI Model

Gemma 3 1B

</td>
</tr>
</table>

### Fact Deduplication

```mermaid
flowchart LR

    A["Entity"] --> D["Normalize"]
    B["Attribute"] --> D
    C["Value"] --> D

    D --> E["SHA-256 Hash"]
    E --> F{"Existing Hash?"}

    F -->|Yes| G["Skip Duplicate"]
    F -->|No| H["Save Fact"]

    classDef hash fill:#4C1D95,stroke:#A78BFA,color:#FFFFFF
    classDef save fill:#064E3B,stroke:#34D399,color:#FFFFFF

    class D,E,F hash
    class H save
```

Facts provide explicit information for grounded AI responses and can be inspected or deleted individually.

[Return to application tabs](#application-tabs)

---

<a id="embeddings-tab"></a>

## 04 — Embeddings Tab

<img src="https://img.shields.io/badge/04-VECTOR_MEMORY-2563EB?style=for-the-badge"/>
<img src="https://img.shields.io/badge/VECTOR_SIZE-256D-7C3AED?style=for-the-badge"/>
<img src="https://img.shields.io/badge/PROCESSING-100%25_LOCAL-059669?style=for-the-badge"/>

The Embeddings tab manages locally generated numerical representations of personal text.

Agent Local uses lightweight feature-hashing vectors that do not require an additional neural embedding model or an external embedding API.

### Illustrative Vector Memory

```mermaid
xychart-beta
    title "Example Feature-Hashing Vector Components"
    x-axis ["1","2","3","4","5","6","7","8","9","10","11","12"]
    y-axis "Vector weight" -0.5 --> 0.5
    bar [0.32,-0.15,0.21,0.08,-0.32,0.4,0.12,-0.25,0.31,-0.1,0.05,0.27]
```

*Illustrative values from 12 components of a hypothetical 256-dimensional vector.*

### Vector Generation

```mermaid
flowchart LR

    A["Personal Text"] --> B["Overlapping Chunks"]

    B --> C["Word Unigrams"]
    B --> D["Character Trigrams"]
    B --> E["Word Bigrams"]

    C --> F["Signed Feature Hashing"]
    D --> F
    E --> F

    F --> G["256 Dimensions"]
    G --> H["L2 Normalization"]
    H --> I[("SQLCipher")]

    classDef input fill:#164E63,stroke:#22D3EE,color:#FFFFFF
    classDef vector fill:#4C1D95,stroke:#A78BFA,color:#FFFFFF
    classDef storage fill:#064E3B,stroke:#34D399,color:#FFFFFF

    class A,B input
    class C,D,E,F,G,H vector
    class I storage
```

### Available Operations

- View individual text chunks.
- Edit stored text.
- Recalculate vectors after editing.
- Delete individual embeddings.
- Long-press to select multiple chunks.
- Convert selected embeddings into knowledge graph entities.
- Automatically convert chunks into structured knowledge when enabled.

<details>
<summary><b>Explore Embedding-to-Knowledge Lifecycle</b></summary>

<br/>

```mermaid
sequenceDiagram

    participant U as User
    participant E as Embeddings Tab
    participant K as KgService
    participant L as Gemma 3
    participant D as SQLCipher

    U->>E: Select multiple chunks
    U->>E: Add to KG
    E->>K: Group chunks by source file
    K->>L: Open persistent file session

    loop Process each chunk
        K->>L: Extract structured knowledge
        L-->>K: Entities, relationships, facts
        K->>K: Validate and deduplicate
        K->>D: Save knowledge
        K->>D: Remove successfully processed chunk
    end

    K->>L: Close file session
    K-->>E: Update memory interface
```

</details>

[Return to application tabs](#application-tabs)

---

<a id="entities-tab"></a>

## 05 — Entities Tab

<img src="https://img.shields.io/badge/05-ENTITY_DIRECTORY-DB2777?style=for-the-badge"/>

The Entities tab provides a structured directory of identifiable objects in personal memory.

It allows users to inspect and manage the people, projects, technologies, organizations and other objects remembered by Agent Local.

| Entity | Classification | Example Knowledge |
|:---|:---|:---|
| 🟣 Rahul | Person | Software Engineer |
| 🔵 Project Alpha | Project | Project deadline |
| 🟢 Flutter | Technology | UI framework |
| 🔵 Company | Organization | Workplace |
| 🟠 Mumbai | Location | Company location |
| 🩷 15 January 2027 | Date | Project deadline |

### Entity Management Architecture

```mermaid
flowchart TD

    A["Entity Directory"] --> B["Select Entity"]
    B --> C["Entity Information"]
    B --> D["Connected Relationships"]
    B --> E["Associated Facts"]
    B --> F["Edit Entity"]
    B --> G["Delete Entity"]

    F --> H["Normalize Updated Name"]
    H --> I[("Encrypted Database")]
    G --> I

    I --> J["Refresh Knowledge Interface"]

    classDef purple fill:#4C1D95,stroke:#A78BFA,color:#FFFFFF
    classDef green fill:#064E3B,stroke:#34D399,color:#FFFFFF

    class A,B,C,D,E,F,G,H purple
    class I,J green
```

### Entity Classification System

| Entity Category | Example | Suggested Visual Color |
|:---|:---|:---|
| Person | Rahul | 🟣 Purple |
| Family / Relative | Brother | 🩷 Pink |
| Project | Project Alpha | 🔵 Cyan |
| Organization | Company | 🔵 Blue |
| Institution | University | 🟦 Indigo |
| Location | Mumbai | 🟠 Orange |
| City | New Delhi | 🟡 Amber |
| Technology | Flutter | 🟢 Emerald |
| Date / Time | 15 January 2027 | 🩷 Magenta |
| Money / Currency | INR | 🟢 Lime |
| Measurement | 256 dimensions | 🔵 Teal |
| Role / Job | Software Engineer | 🟣 Violet |
| Subject / Topic | Artificial Intelligence | 🟦 Indigo |
| Event / Meeting | Project Review | 🟠 Orange |
| Product / Device | Agent Local | 🔵 Blue |
| Concept | Privacy | 🟣 Purple |
| Custom Type | User-defined category | 🎨 Dynamic palette |

The colors illustrate the README's classification theme. The application assigns colors using its native graph renderer, with deterministic fallback colors for custom entity types.

[Return to application tabs](#application-tabs)

---

<a id="apps-tab"></a>

## 06 — Apps Tab

<img src="https://img.shields.io/badge/06-SMART_NOTIFICATION_CAPTURE-F59E0B?style=for-the-badge&logo=android&logoColor=white"/>

The Apps tab gives users control over which applications contribute information to their personal AI memory.

<div align="center">

<img src="https://img.shields.io/badge/WhatsApp-25D366?style=for-the-badge&logo=whatsapp&logoColor=white"/>
<img src="https://img.shields.io/badge/Instagram-E4405F?style=for-the-badge&logo=instagram&logoColor=white"/>
<img src="https://img.shields.io/badge/Gmail-EA4335?style=for-the-badge&logo=gmail&logoColor=white"/>
<img src="https://img.shields.io/badge/Messages-0284C7?style=for-the-badge&logo=android&logoColor=white"/>
<img src="https://img.shields.io/badge/UPI-6366F1?style=for-the-badge&logo=googlepay&logoColor=white"/>

</div>

### Application Management

| Control | Description |
|:---|:---|
| Notification permission | Enable Android notification access |
| App toggles | Enable or disable individual applications |
| Select All | Enable all listed applications |
| Deselect All | Disable all listed applications |
| Sync | Retrieve queued notifications |
| Excluded words | Filter unwanted words and phrases |
| AND / OR rules | Configure compound filtering conditions |
| Rule scope | Apply rules globally or per application |

### Smart Filter Logic

```mermaid
flowchart TD

    A["Notification"] --> B{"App Enabled?"}

    B -->|No| X["Discard"]
    B -->|Yes| C{"Excluded Word?"}

    C -->|Yes| X
    C -->|No| D{"Compound Rule Match?"}

    D -->|Yes| X
    D -->|No| E{"Promo or OTP?"}

    E -->|Yes| X
    E -->|No| F{"Payment Message?"}

    F -->|Yes| K["Keep"]
    F -->|No| G{"Personal Mention?"}

    G -->|Yes| K
    G -->|No| H{"Public Social Noise?"}

    H -->|Yes| X
    H -->|No| K

    K --> L["Encrypt"]
    L --> M["Pending Files"]

    classDef reject fill:#7F1D1D,stroke:#F87171,color:#FFFFFF
    classDef accept fill:#064E3B,stroke:#34D399,color:#FFFFFF
    classDef decision fill:#312E81,stroke:#818CF8,color:#FFFFFF

    class X reject
    class K,L,M accept
    class B,C,D,E,F,G,H decision
```

### Compound Exclusion Example

```text
EMI AND payment OR money
```

Equivalent logical grouping:

```text
(EMI AND payment) OR money
```

The filtering engine evaluates `AND` before `OR`.

When synchronization runs, existing pending files can also be checked against active exclusion rules and matching files removed.

> [!IMPORTANT]
> Notification capture depends on user-granted Android permissions, enabled applications and information exposed by Android. Notification filtering, encryption and subsequent memory processing occur locally.

[Return to application tabs](#application-tabs)

---
