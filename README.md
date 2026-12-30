<div align="center">

## 🚀 Complete Source Code & Android App

[![Typing SVG](https://readme-typing-svg.demolab.com?font=Fira+Code&size=22&pause=1000&color=FC6D26&center=true&vCenter=true&width=600&lines=Explore+the+Complete+Source+Code;Download+the+Android+Application;Access+the+Local+AI+Repository)](https://gitlab.com/hemanthreddykunduru0701/local-ai)

[![View Source Code](https://img.shields.io/badge/View%20Source%20Code-GitLab-FC6D26?style=for-the-badge&logo=gitlab&logoColor=white)](https://gitlab.com/hemanthreddykunduru0701/local-ai)

[![Download Android App](https://img.shields.io/badge/Download%20Android%20App-APK-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://gitlab.com/hemanthreddykunduru0701/local-ai/-/raw/main/build/app/outputs/apk/release/app-release.apk)

</div>

<a id="top"></a>

<!-- ==================== HERO SECTION ==================== -->

<div align="center">
<img width="100%" src="https://capsule-render.vercel.app/api?type=waving&color=0:020617,25:312e81,50:7c3aed,75:0891b2,100:020617&height=280&section=header&text=AGENT%20LOCAL&fontSize=75&fontColor=ffffff&animation=fadeIn&fontAlignY=38&desc=Your%20AI.%20Your%20Memory.%20Your%20Device.&descSize=20&descAlignY=60"/>
<img src="https://readme-typing-svg.demolab.com?font=JetBrains+Mono&weight=600&size=20&pause=1000&color=A78BFA&center=true&vCenter=true&width=750&lines=Your+life+is+connected.;Your+AI+memory+should+be+too.;Private+by+design.;Intelligence+stays+with+you." alt="Tagline"/>
<br/>

<img src="https://img.shields.io/badge/OFFLINE-FIRST-10B981?style=for-the-badge&logo=shield&logoColor=white"/>
<img src="https://img.shields.io/badge/GEMMA_3-1B-8B5CF6?style=for-the-badge&logo=google&logoColor=white"/>
<img src="https://img.shields.io/badge/FLUTTER-02569B?style=for-the-badge&logo=flutter&logoColor=white"/>
<img src="https://img.shields.io/badge/AES_256-GCM-06B6D4?style=for-the-badge&logo=letsencrypt&logoColor=white"/>
<img src="https://img.shields.io/badge/ANDROID-3DDC84?style=for-the-badge&logo=android&logoColor=white"/>

<br/><br/>


## ✨ Explore the Intelligence Engine

Everything you need for a private personal AI experience.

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

[Explore Telemetry →](#live-telemetry)

</td>
</tr>
</table>

<!-- ==================== PART 2: ARCHITECTURE ==================== -->

<a id="architecture"></a>

<div align="center">

# 🏗️ System Architecture

*From everyday information to intelligent personal memory.*

</div>

```mermaid
%%{init: {'theme':'base','themeVariables':{'background':'#0F172A','primaryColor':'#312E81','primaryTextColor':'#FFFFFF','primaryBorderColor':'#818CF8','lineColor':'#94A3B8','secondaryColor':'#064E3B','tertiaryColor':'#164E63'}}}%%
flowchart TD

    subgraph INPUT["01 · INFORMATION SOURCES"]
        A["📱 Android Notifications"]
        B["📄 Local Documents"]
        C["✍️ Manual Notes"]
    end

    subgraph SECURITY["02 · PRIVACY GATEWAY"]
        D["Smart Filter Engine"]
        E["AES-256-GCM Encryption"]
        F["Secure Pending Storage"]
    end

    subgraph INTELLIGENCE["03 · INTELLIGENCE ENGINE"]
        G["Gemma 3 · 1B"]
        H["Knowledge Extractor"]
        I["Local Vector Embedder"]
    end

    subgraph MEMORY["04 · PERSONAL MEMORY"]
        J[("SQLCipher Database")]
        K["Entities"]
        L["Relationships"]
        M["Facts"]
        N["256D Embeddings"]
    end

    subgraph EXPERIENCE["05 · USER EXPERIENCE"]
        O["AI Chat"]
        P["Knowledge Graph"]
        Q["Memory Manager"]
        R["Live Telemetry"]
    end

    A --> D
    B --> E
    C --> E
    D --> E --> F
    F --> G --> H
    F --> I
    H --> J
    I --> J
    J --> K
    J --> L
    J --> M
    J --> N
    J --> O
    J --> P
    J --> Q
    G --> O
    R -.-> O

    classDef input fill:#164E63,stroke:#22D3EE,color:#FFFFFF
    classDef security fill:#064E3B,stroke:#34D399,color:#FFFFFF
    classDef ai fill:#4C1D95,stroke:#A78BFA,color:#FFFFFF
    classDef memory fill:#1E3A8A,stroke:#60A5FA,color:#FFFFFF
    classDef ui fill:#831843,stroke:#F472B6,color:#FFFFFF

    class A,B,C input
    class D,E,F security
    class G,H,I ai
    class J,K,L,M,N memory
    class O,P,Q,R ui
```

### Architecture Layers

| Layer | Responsibility | Technology |
|:---|:---|:---|
| 📱 Presentation | Chat, graph, files and settings | Flutter |
| 🔗 Platform Bridge | Native Android communication | MethodChannel |
| 🛡️ Security | Encryption and key management | AES-256-GCM |
| 🧠 Intelligence | Local language model inference | Gemma 3 |
| 🔮 Retrieval | Vector and graph search | Pure Dart |
| 💾 Persistence | Encrypted structured memory | SQLCipher |
| 📊 Monitoring | Device resource statistics | Android APIs |

---

<a id="components"></a>

## Complete Component Architecture

```mermaid
flowchart TB

    subgraph UI["FLUTTER PRESENTATION"]
        CHAT["Chat Screen"]
        KG["Knowledge and Files"]
        MD["Markdown Renderer"]
        GAUGE["System Usage Gauge"]
    end

    subgraph CORE["CORE SERVICES"]
        KS["KgService"]
        NS["NotificationCaptureService"]
        SM["MemoryStorageManager"]
        ES["EncryptionService"]
        LE["LocalEmbedder"]
        KE["KnowledgeExtractor"]
    end

    subgraph NATIVE["ANDROID NATIVE"]
        NLS["NotificationListenerService"]
        PM["PackageManager"]
        AM["ActivityManager"]
        PROC["CPU Statistics"]
    end

    subgraph BRIDGE["PLATFORM CHANNELS"]
        NC["agent_local/notifications"]
        SC["agent_local/system_stats"]
    end

    subgraph AI["LOCAL AI RUNTIME"]
        EDGE["Flutter Edge AI"]
        MP["MediaPipe"]
        MODEL["Gemma 3 1B IT"]
    end

    subgraph DATA["ENCRYPTED STORAGE"]
        DB[("SQLCipher")]
        FILES["Encrypted Files"]
        LOGS["Encrypted Logs"]
        KEY["KeyStore / Keychain"]
    end

    CHAT --> KS
    CHAT --> MD
    KG --> KS
    KG --> NS
    KS --> LE
    KS --> KE
    KS --> EDGE
    EDGE --> MP --> MODEL
    NLS --> NC
    PM --> NC
    NC --> NS
    AM --> SC
    PROC --> SC
    SC --> GAUGE
    NS --> SM
    SM --> ES
    ES --> KEY
    ES --> FILES
    SM --> LOGS
    KS --> DB

    classDef purple fill:#4C1D95,stroke:#A78BFA,color:#fff
    classDef cyan fill:#164E63,stroke:#22D3EE,color:#fff
    classDef green fill:#064E3B,stroke:#34D399,color:#fff
    classDef blue fill:#1E3A8A,stroke:#60A5FA,color:#fff

    class CHAT,KG,MD,GAUGE cyan
    class KS,NS,SM,ES,LE,KE blue
    class EDGE,MP,MODEL purple
    class DB,FILES,LOGS,KEY green
```

<a id="ai-engine"></a>

<div align="center">

# 🧠 On-Device AI Engine

<img src="https://img.shields.io/badge/Google-Gemma_3-4285F4?style=for-the-badge&logo=google&logoColor=white"/>
<img src="https://img.shields.io/badge/Runtime-MediaPipe-8B5CF6?style=for-the-badge"/>
<img src="https://img.shields.io/badge/Backend-CPU-06B6D4?style=for-the-badge"/>

</div>

Agent Local uses an instruction-tuned Gemma 3 model packaged as a MediaPipe `.task` bundle.

The model executes locally using the mobile CPU, eliminating the requirement for a remote inference endpoint.

### Model Specifications

| Property | Configuration |
|:---|:---|
| Model | Google Gemma 3 1B IT |
| Parameters | 1 Billion |
| Quantization | Q8 |
| Context Window | 2,048 tokens |
| Model Size | Approximately 1.07 GB |
| Runtime | MediaPipe LLM Inference |
| Backend | CPU |
| Output | Streaming tokens |
| Recommended RAM | 6 GB or higher |
| Model Format | `.task` |

### Model Asset

```text
Gemma3-1B-IT_multi-prefill-seq_q8_ekv2048.task
```

### Model Initialization Lifecycle

```mermaid
sequenceDiagram
    autonumber

    participant U as User
    participant A as Flutter Application
    participant S as Internal Storage
    participant M as MediaPipe Runtime
    participant L as Gemma 3

    U->>A: Launch Agent Local
    A->>S: Check installed model

    alt First launch
        A->>S: Copy bundled model asset
        S-->>A: Model installed
    else Existing installation
        S-->>A: Model available
    end

    A->>M: Initialize CPU backend
    M->>L: Load quantized model
    L-->>A: Model ready

    U->>A: Submit prompt
    A->>L: Add query context

    loop Token generation
        L-->>A: Stream generated token
        A-->>U: Update response
    end
```

### Inference Session Strategy

```mermaid
flowchart LR

    A["User Request"] --> B{"Request Type"}

    B -->|"General Chat"| C["Main Chat Session"]
    B -->|"Memory Query"| D["Isolated Session"]
    B -->|"File Extraction"| E["Persistent File Session"]

    C --> F["Gemma 3"]
    D --> F
    E --> F

    F --> G["Streamed Response"]

    classDef input fill:#164E63,stroke:#22D3EE,color:#fff
    classDef session fill:#312E81,stroke:#818CF8,color:#fff
    classDef model fill:#581C87,stroke:#C084FC,color:#fff
    classDef output fill:#064E3B,stroke:#34D399,color:#fff

    class A,B input
    class C,D,E session
    class F model
    class G output
```

### Runtime Optimizations

- One-time model installation from bundled application assets.
- Persistent LLM sessions during multi-chunk file processing.
- Isolated chat sessions for memory-grounded responses.
- CPU execution to reduce GPU memory-related failures.
- Streaming response generation.
- Escaped newline normalization.
- Chunk-based knowledge extraction.
- User-controlled cancellation of long-running extraction tasks.

<a id="graph-experience"></a>

<div align="center">

## 🕸️ Explore Your Personal Knowledge Universe

*An interactive Neo4j-inspired graph running entirely inside Flutter.*

</div>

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
</div>

*Illustrative knowledge network. All nodes and relationships represent example data.*
## Interactive Graph Capabilities

- 🖱️ `Drag Nodes` — Move individual entities freely across the graph canvas.
- 🔍 `Pinch & Zoom` — Zoom into individual relationships or explore the complete network.
- 🧭 `Pan Canvas` — Navigate large knowledge networks using touch gestures.
- 🎯 `Node Inspector` — Tap an entity to inspect its facts, type and relationships.
- 🔎 `Smart Search` — Search entity names, entity types and relationship labels.
- 🎛️ `Multi-Type Filters` — Select multiple entity categories to isolate relevant knowledge.
- ➕ `Linked Nodes` — Create a new entity directly from an existing graph node.
- ✏️ `Edit Knowledge` — Modify entity names, types and relationship labels.
- 🗑️ `Delete Knowledge` — Remove unwanted entities and relationships.
---

<a id="entity-types"></a>

## 🎨 Entity Classification System

Agent Local supports a flexible entity classification system with dedicated visual colors and deterministic fallback colors for custom entity types.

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

The colors above illustrate the README's classification theme. The application assigns colors through its native graph renderer.

### Entity Data Model

```mermaid
classDiagram

    class MemoryEntity {
        int id
        String name
        String normalizedName
        String entityType
        String sourceEventId
        String createdAt
        String updatedAt
    }

    class MemoryRelationship {
        int id
        int subjectId
        String predicate
        int objectId
        double confidence
        String sourceEventId
        String timestamp
    }

    class MemoryFact {
        int id
        int entityId
        String attribute
        String value
        String statement
        String sourceEventId
        String contentHash
    }

    class MemoryEmbedding {
        int id
        String sourceEventId
        String filename
        int chunkIndex
        String content
        String vectorJson
        String contentHash
    }

    MemoryEntity "1" --> "*" MemoryRelationship : subject
    MemoryEntity "1" --> "*" MemoryRelationship : object
    MemoryEntity "1" --> "*" MemoryFact : describes
```
---

<a id="extraction"></a>

## 🧠 How Information Becomes Knowledge

Consider the following illustrative notification:

> Rahul is working on Project Alpha using Flutter. The project deadline is 15 January 2027.

Agent Local can process this information into structured personal knowledge.

```mermaid
flowchart TD

    A["Incoming WhatsApp Notification"]

    A --> B["Notification Filter"]
    B --> C["AES-256-GCM Encryption"]
    C --> D["Pending Source File"]
    D --> E["Decrypt for Local Processing"]
    E --> F["Gemma 3 Knowledge Extraction"]

    F --> G["Extract Entities"]
    F --> H["Extract Relationships"]
    F --> I["Extract Facts"]

    G --> G1["Rahul"]
    G --> G2["Project Alpha"]
    G --> G3["Flutter"]
    G --> G4["15 January 2027"]

    H --> H1["Rahul works on Project Alpha"]
    H --> H2["Project Alpha uses Flutter"]

    I --> I1["Project Alpha deadline: 15 Jan 2027"]

    G1 --> J[("Encrypted Knowledge Database")]
    G2 --> J
    G3 --> J
    G4 --> J
    H1 --> J
    H2 --> J
    I1 --> J

    J --> K["Interactive Graph"]
    J --> L["Personal AI Chat"]

    classDef source fill:#164E63,stroke:#22D3EE,color:#FFFFFF
    classDef ai fill:#4C1D95,stroke:#A78BFA,color:#FFFFFF
    classDef memory fill:#064E3B,stroke:#34D399,color:#FFFFFF

    class A,B,C,D,E source
    class F,G,H,I ai
    class G1,G2,G3,G4,H1,H2,I1,J,K,L memory
```

### Resulting Knowledge

```mermaid
graph TD

    A(("Rahul"))
    B(("Project Alpha"))
    C(("Flutter"))
    D(("15 Jan 2027"))

    A -->|works on| B
    B -->|uses| C
    B -->|deadline| D

    classDef person fill:#7C3AED,stroke:#C4B5FD,color:#FFFFFF
    classDef project fill:#0891B2,stroke:#67E8F9,color:#FFFFFF
    classDef tech fill:#059669,stroke:#6EE7B7,color:#FFFFFF
    classDef date fill:#DB2777,stroke:#F9A8D4,color:#FFFFFF

    class A person
    class B project
    class C tech
    class D date
```

### Structured Extraction Output

```json
{
  "entities": [
    { "name": "Rahul", "type": "person" },
    { "name": "Project Alpha", "type": "project" },
    { "name": "Flutter", "type": "technology" },
    { "name": "15 January 2027", "type": "date" }
  ],
  "relationships": [
    { "subject": "Rahul", "predicate": "works on", "object": "Project Alpha" },
    { "subject": "Project Alpha", "predicate": "uses", "object": "Flutter" }
  ],
  "facts": [
    {
      "entity": "Project Alpha",
      "attribute": "deadline",
      "value": "15 January 2027",
      "statement": "Project Alpha is due on 15 January 2027."
    }
  ]
}
```

### Knowledge Extraction Pipeline

```mermaid
flowchart TD

    A["Encrypted Source File"] --> B["Decrypt"]
    B --> C["Split into Overlapping Chunks"]
    C --> D["Open Persistent LLM Session"]
    D --> E["Few-Shot Extraction Prompt"]
    E --> F["Gemma 3 Inference"]
    F --> G["Structured JSON"]
    G --> H["JSON Repair"]
    H --> I["Noise Filtering"]
    I --> J["Deduplication"]

    J --> K["Entities"]
    J --> L["Relationships"]
    J --> M["Facts"]

    K --> N[("SQLCipher")]
    L --> N
    M --> N

    N --> O["Interactive Knowledge Graph"]

    classDef input fill:#164E63,stroke:#22D3EE,color:#fff
    classDef ai fill:#4C1D95,stroke:#A78BFA,color:#fff
    classDef output fill:#064E3B,stroke:#34D399,color:#fff

    class A,B,C input
    class D,E,F,G,H,I,J ai
    class K,L,M,N,O output
```

### Example Structured Knowledge

```json
{
  "entities": [
    { "name": "Rahul", "type": "person" },
    { "name": "Project Alpha", "type": "project" }
  ],
  "relationships": [
    { "subject": "Rahul", "predicate": "works on", "object": "Project Alpha" }
  ],
  "facts": [
    {
      "entity": "Project Alpha",
      "attribute": "deadline",
      "value": "15 January 2027",
      "statement": "Project Alpha is due on 15 January 2027."
    }
  ]
}
```

### Knowledge Extraction Modes

<table>
<tr>
<td width="50%" valign="top">

### 🤖 Automatic Extraction

Gemma 3 extracts structured knowledge from unstructured text.

- Few-shot prompting
- JSON validation
- Pronoun filtering
- Relationship deduplication
- Nickname identification
- Persistent file sessions

</td>
<td width="50%" valign="top">

### ✍️ Manual Extraction

Users can directly create structured personal memory.

- Define entities
- Select entity types
- Create relationships
- Set relationship direction
- Add associated facts
- Edit existing knowledge

</td>
</tr>
</table>

---

<a id="graph-physics"></a>

## ⚛️ Graph Visualization & Physics Engine

<img src="https://img.shields.io/badge/RENDERER-CustomPainter-02569B?style=for-the-badge&logo=flutter&logoColor=white"/>
<img src="https://img.shields.io/badge/ALGORITHM-Fruchterman_Reingold-7C3AED?style=for-the-badge"/>
<img src="https://img.shields.io/badge/WEBVIEW-NOT_REQUIRED-059669?style=for-the-badge"/>

The graph is implemented using Flutter's native `CustomPainter` and a bounded force-directed layout inspired by the Fruchterman-Reingold algorithm.

### Layout Architecture

```mermaid
flowchart TD

    A["Load Entities and Relationships"]
    A --> B["Seeded Pseudo-Random Placement"]
    B --> C["Calculate Circular Boundary"]
    C --> D["Calculate Node Repulsion"]
    D --> E["Calculate Edge Attraction"]
    E --> F["Update Node Positions"]
    F --> G["Clamp Nodes Within Boundary"]
    G --> H{"Layout Settled?"}

    H -->|No| D
    H -->|Yes| I["Render with CustomPainter"]

    I --> J["User Interaction"]

    J --> K["Drag Node"]
    J --> L["Pan Canvas"]
    J --> M["Pinch Zoom"]
    J --> N["Select Entity"]

    K --> I
    L --> I
    M --> I
    N --> O["Entity Inspector"]

    classDef physics fill:#4C1D95,stroke:#A78BFA,color:#FFFFFF
    classDef render fill:#164E63,stroke:#22D3EE,color:#FFFFFF
    classDef interaction fill:#064E3B,stroke:#34D399,color:#FFFFFF

    class B,C,D,E,F,G,H physics
    class A,I render
    class J,K,L,M,N,O interaction
```

### Dynamic Circular Layout

The graph's circular boundary expands according to the number of entities.

$$
R(n)=\max(260,\ 140+140\sqrt{n})
$$

Where:

- `n` represents the number of graph nodes.
- `R` represents the calculated circular layout radius.

This allows the graph to grow as more personal knowledge is accumulated.

### Force-Directed Layout Principles

Connected nodes attract each other, while individual nodes repel each other to reduce overlap.

The conventional Fruchterman-Reingold force equations are:

$$
F_a(d)=\frac{d^2}{k}
$$

$$
F_r(d)=\frac{k^2}{d}
$$

Where:

- `d` is the distance between nodes.
- `k` is the ideal node separation.
- `Fa` is the attractive force.
- `Fr` is the repulsive force.

These equations explain the underlying layout principle; the application uses a bounded implementation.

### Visualization Responsibilities

| Component | Responsibility |
|:---|:---|
| `CustomPainter` | Native canvas rendering |
| Force-directed layout | Organic node positioning |
| Circular boundary | Controls graph distribution |
| Gesture handling | Pan, zoom and drag |
| Hit testing | Node and edge selection |
| Entity colors | Visual classification |
| Search | Locate relevant knowledge |
| Multi-type filtering | Reduce graph complexity |
| Inspector | Display selected knowledge |

---

<a id="relationships"></a>
<a id="knowledge-graph"></a>
## 🔗 Relationship Management

Relationships are directed connections between two entities.

```mermaid
graph LR

    A(("Rahul")) -->|"works on"| B(("Project Alpha"))
    B -->|"uses"| C(("Flutter"))
    C -->|"uses language"| D(("Dart"))

    classDef purple fill:#6D28D9,stroke:#C4B5FD,color:#FFFFFF
    classDef cyan fill:#0E7490,stroke:#67E8F9,color:#FFFFFF
    classDef green fill:#047857,stroke:#6EE7B7,color:#FFFFFF

    class A purple
    class B cyan
    class C,D green
```

### Supported Relationship Operations

- Create a relationship between entities.
- Add a new linked entity.
- Rename an existing relationship.
- Reverse relationship direction.
- Delete an existing relationship.
- Inspect connected nodes.
- Search by relationship label.

### Relationship Validation

```mermaid
flowchart LR

    A["Extracted Relationship"] --> B{"Valid Entities?"}
    B -->|No| X["Reject"]
    B -->|Yes| C{"Self Loop?"}
    C -->|Yes| X
    C -->|No| D{"Duplicate?"}
    D -->|Yes| E["Avoid Duplicate"]
    D -->|No| F["Save Relationship"]
    F --> G[("SQLCipher")]

    classDef reject fill:#7F1D1D,stroke:#F87171,color:#FFFFFF
    classDef valid fill:#064E3B,stroke:#34D399,color:#FFFFFF

    class X reject
    class F,G valid
```

Relationships are deduplicated using the subject, predicate and object combination.

---

<a id="identity"></a>

## 🪪 Identity Resolution & Nickname Intelligence

Personal conversations frequently use nicknames instead of formal names.

The knowledge extraction prompt supports explicit nickname relationships.

```mermaid
graph LR

    A(("Chintu")) -->|"nickname of"| B(("Rahul"))
    B -->|"works on"| C(("Project Alpha"))
    B -->|"works at"| D(("Company"))

    classDef person fill:#7C3AED,stroke:#C4B5FD,color:#FFFFFF
    classDef project fill:#0891B2,stroke:#67E8F9,color:#FFFFFF
    classDef company fill:#2563EB,stroke:#93C5FD,color:#FFFFFF

    class A,B person
    class C project
    class D company
```

This helps preserve connections between informal names and known personal identities.

The extraction process also removes generic or meaningless entities such as:

`it` · `he` · `she` · `they` · `text` · `file` · `note` · `information`
---

<a id="vector-embeddings"></a>

<div align="center">

# 🔮 Local Vector Intelligence

<img src="https://img.shields.io/badge/Dimensions-256-7C3AED?style=for-the-badge"/>
<img src="https://img.shields.io/badge/Search-Cosine_Similarity-0891B2?style=for-the-badge"/>
<img src="https://img.shields.io/badge/Implementation-Pure_Dart-02569B?style=for-the-badge&logo=dart&logoColor=white"/>

</div>

Agent Local includes a lightweight local embedding engine that converts text into numerical feature vectors without requiring an additional neural embedding model.

### Vector Generation Pipeline

```mermaid
flowchart LR

    A["Raw Text"] --> B["Text Chunking"]

    B --> C["Word Unigrams"]
    B --> D["Character Trigrams"]
    B --> E["Word Bigrams"]

    C --> F["Signed Feature Hashing"]
    D --> F
    E --> F

    F --> G["256D Vector"]
    G --> H["L2 Normalization"]
    H --> I[("Encrypted Vector Storage")]

    classDef cyan fill:#164E63,stroke:#22D3EE,color:#fff
    classDef purple fill:#4C1D95,stroke:#A78BFA,color:#fff
    classDef green fill:#064E3B,stroke:#34D399,color:#fff

    class A,B cyan
    class C,D,E,F,G,H purple
    class I green
```

### Embedding Configuration

| Parameter | Value |
|:---|:---|
| Vector Dimensions | 256 |
| Chunk Size | 420–512 characters |
| Chunk Overlap | 60–64 characters |
| Unigram Weight | 1.0 |
| Character Trigram Weight | 0.35 |
| Word Bigram Weight | 0.65 |
| Similarity Function | Cosine similarity |
| Minimum Score | 0.22 |
| Normalization | L2 |
| Additional Model | Not required |

### Cosine Similarity

The similarity between a query vector and a stored memory vector is calculated using:

$$
\text{similarity}(A,B)=
\frac{A\cdot B}{\|A\|\|B\|}
$$

### Retrieval Workflow

```mermaid
flowchart TD

    A["User Query"] --> B["Generate Query Vector"]
    B --> C["Compare Stored Vectors"]
    C --> D["Cosine Similarity"]
    D --> E{"Score >= 0.22?"}

    E -->|Yes| F["Relevant Memory"]
    E -->|No| G["Keyword Fallback"]

    G --> H{"Keyword Match?"}
    H -->|Yes| F
    H -->|No| I["No Relevant Memory"]

    F --> J["Build Memory Context"]
    J --> K["Gemma 3 Response"]

    classDef ai fill:#4C1D95,stroke:#A78BFA,color:#fff
    classDef success fill:#064E3B,stroke:#34D399,color:#fff
    classDef warning fill:#78350F,stroke:#FBBF24,color:#fff

    class B,C,D,E,G,H ai
    class F,J,K success
    class I warning
```

> [!NOTE]
> Feature-hashing embeddings are optimized for lightweight lexical and phrase matching. They are less effective at understanding pure synonyms than neural semantic embedding models.


---

<a id="hybrid-chat"></a>

## 💬 Hybrid Memory-Grounded Chat

Agent Local combines knowledge graph retrieval and vector-based search to provide context-aware personal answers.

```mermaid
flowchart TD

    A["User Question"] --> B{"Casual Greeting?"}

    B -->|Yes| C["Main LLM Session"]
    B -->|No| D["Hybrid Memory Search"]

    D --> E["Entity Search"]
    D --> F["Fact Search"]
    D --> G["Relationship Search"]
    D --> H["Vector Search"]

    E --> I["Context Assembly"]
    F --> I
    G --> I
    H --> I

    I --> J{"Known Entity with Missing Strict Field?"}

    J -->|Yes| K["Information not available in memory"]
    J -->|No| L{"Relevant Context Found?"}

    L -->|Yes| M["Isolated LLM Session"]
    L -->|No| C

    M --> N["Gemma 3"]
    C --> N

    N --> O["Stream Response"]
    O --> P["Markdown and Mermaid Rendering"]

    classDef search fill:#164E63,stroke:#22D3EE,color:#fff
    classDef ai fill:#4C1D95,stroke:#A78BFA,color:#fff
    classDef output fill:#064E3B,stroke:#34D399,color:#fff
    classDef warning fill:#78350F,stroke:#FBBF24,color:#fff

    class D,E,F,G,H,I search
    class C,M,N ai
    class O,P output
    class K warning
```

### Example Interaction

| User | Agent Local |
|:---|:---|
| Who is working on Project Alpha? | Rahul is working on Project Alpha. |
| When is the project deadline? | 15 January 2027. |
| What is Rahul's salary? | Information not available in memory. |

These are illustrative examples of memory-grounded behavior.

### Response Rendering

- GitHub Flavored Markdown
- Headings and structured lists
- Tables
- Code blocks
- Native Mermaid diagrams
- Fullscreen diagram visualization
- Streaming text
- Automatic newline normalization

---

<a id="memory-retrieval"></a>

<div align="center">

## 💬 From Connected Knowledge to Intelligent Answers

*The knowledge graph is not just a visualization. It is a personal AI retrieval system.*

</div>

```mermaid
sequenceDiagram

    autonumber

    participant U as User
    participant C as Chat Interface
    participant K as Knowledge Service
    participant D as Encrypted Database
    participant V as Vector Search
    participant L as Gemma 3

    U->>C: When is Project Alpha due?
    C->>K: Retrieve relevant memory

    par Structured Knowledge
        K->>D: Search entities
        D-->>K: Project Alpha
        K->>D: Search facts and relationships
        D-->>K: Deadline information
    and Vector Retrieval
        K->>V: Generate query vector
        V->>D: Search stored embeddings
        D-->>V: Relevant chunks
        V-->>K: Matching context
    end

    K->>K: Assemble clean memory context
    K->>L: Open isolated chat session
    K->>L: Submit question and memory
    L-->>C: Project Alpha is due on 15 January 2027.
    C-->>U: Render streamed response
```

### Illustrative Personal AI Conversation

<table>
<tr>
<td width="25%" valign="top">

**👤 You**

</td>
<td>

Who is working on Project Alpha?

</td>
</tr>
<tr>
<td valign="top">

**🧠 Agent Local**

</td>
<td>

Rahul is working on Project Alpha.

</td>
</tr>
<tr>
<td valign="top">

**👤 You**

</td>
<td>

What technology is the project using?

</td>
</tr>
<tr>
<td valign="top">

**🧠 Agent Local**

</td>
<td>

Project Alpha uses Flutter.

</td>
</tr>
<tr>
<td valign="top">

**👤 You**

</td>
<td>

When is the project deadline?

</td>
</tr>
<tr>
<td valign="top">

**🧠 Agent Local**

</td>
<td>

The project deadline is **15 January 2027**.

</td>
</tr>
<tr>
<td valign="top">

**👤 You**

</td>
<td>

What is Rahul's salary?

</td>
</tr>
<tr>
<td valign="top">

**🧠 Agent Local**

</td>
<td>

Information not available in memory.

</td>
</tr>
</table>

These responses illustrate the intended memory-grounding behavior rather than verified model output.

---

<a id="lifecycle"></a>

## 🧩 Complete Knowledge Intelligence Lifecycle

```mermaid
flowchart TB

    A["Everyday Digital Information"]

    A --> B["Notifications"]
    A --> C["Documents"]
    A --> D["Manual Notes"]

    B --> E["Filtering"]
    E --> F["Encrypted Source Storage"]
    C --> F
    D --> F

    F --> G["Local Processing"]

    G --> H["Gemma 3"]
    G --> I["Local Embedder"]

    H --> J["Entities"]
    H --> K["Relationships"]
    H --> L["Facts"]

    I --> M["256D Embeddings"]

    J --> N[("Encrypted Personal Memory")]
    K --> N
    L --> N
    M --> N

    N --> O["Interactive Knowledge Graph"]
    N --> P["Facts and Entities"]
    N --> Q["Hybrid Retrieval"]

    Q --> R["Isolated LLM Session"]
    R --> S["Grounded AI Response"]

    classDef input fill:#164E63,stroke:#22D3EE,color:#FFFFFF
    classDef security fill:#064E3B,stroke:#34D399,color:#FFFFFF
    classDef ai fill:#4C1D95,stroke:#A78BFA,color:#FFFFFF
    classDef memory fill:#1E3A8A,stroke:#60A5FA,color:#FFFFFF
    classDef output fill:#831843,stroke:#F472B6,color:#FFFFFF

    class A,B,C,D input
    class E,F security
    class G,H,I,R ai
    class J,K,L,M,N memory
    class O,P,Q,S output
```

<div align="center">
</div>

<a id="application-tabs"></a>

<div align="center">

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:020617,50:164E63,100:312E81&height=100&text=KNOWLEDGE%20AND%20FILES&fontSize=32&fontColor=FFFFFF" />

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

---

<a id="graph-tab"></a>

## 01 — Graph Tab

<img src="https://img.shields.io/badge/01-GRAPH_EXPLORER-7C3AED?style=for-the-badge&logo=neo4j&logoColor=white"/>

The Graph tab is the primary visual interface for exploring connected personal memory.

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

### Graph Interaction Lifecycle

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

[Return to application tabs](#application-tabs)

---

<a id="files-tab"></a>

## 02 — Files Tab

<img src="https://img.shields.io/badge/02-ENCRYPTED_FILES-0891B2?style=for-the-badge&logo=files&logoColor=white"/>

The Files tab manages incoming personal information before it is converted into structured knowledge or vector memory.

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

[Return to application tabs](#application-tabs)

---

<a id="facts-tab"></a>

## 03 — Facts Tab

<img src="https://img.shields.io/badge/03-PERSONAL_FACTS-059669?style=for-the-badge"/>

The Facts tab presents explicit factual statements extracted from personal information.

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

The Embeddings tab manages locally generated numerical representations of personal text.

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

### Embedding-to-Knowledge Lifecycle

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

[Return to application tabs](#application-tabs)

---

<a id="entities-tab"></a>

## 05 — Entities Tab

<img src="https://img.shields.io/badge/05-ENTITY_DIRECTORY-DB2777?style=for-the-badge"/>

The Entities tab provides a structured directory of identifiable objects in personal memory.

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

[Return to application tabs](#application-tabs)

---

<a id="apps-tab"></a>
<a id="notification-engine"></a>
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

[Return to application tabs](#application-tabs)

---
<a id="live-telemetry"></a>
# 📊 Live System Telemetry

*Understand your device while intelligence runs locally.*

</div>

The system usage gauge provides real-time visibility into device resource consumption during model loading, chat inference and knowledge extraction.

```mermaid
flowchart LR

    A["ActivityManager"] --> C["Native Statistics"]
    B["/proc/stat"] --> C

    C --> D["System Stats Channel"]
    D --> E["2-second Polling"]

    E --> F["RAM Outer Ring"]
    E --> G["CPU Inner Ring"]

    F --> H["Live Radial Gauge"]
    G --> H

    classDef cyan fill:#164E63,stroke:#22D3EE,color:#fff
    classDef green fill:#064E3B,stroke:#34D399,color:#fff

    class A,B,C,D,E cyan
    class F,G,H green
```

### Utilization Thresholds

| Indicator | Utilization | Status |
|:---:|:---:|:---|
| 🟢 | Below 50% | Normal |
| 🟠 | 50–75% | Moderate |
| 🔴 | Above 75% | High |

### Telemetry Implementation

| Metric | Source |
|:---|:---|
| RAM | Android `ActivityManager.MemoryInfo` |
| CPU | `/proc/stat` delta |
| CPU Fallback | Process CPU time normalized by core count |
| Refresh Interval | 2 seconds |
| Gauge Style | Dual concentric 270-degree radial gauge |
| Detailed View | Used and total memory |

---
```mermaid
mindmap
  root((Performance))
    Model Runtime
      Q8 Quantization
      CPU Backend
      2048 Token Context
    Memory Pipeline
      Overlapping Chunks
      Persistent Sessions
      Deduplication
    Storage
      Encrypted Database
      Temporary File Cleanup
    Retrieval
      Feature Hashing
      Cosine Similarity
      Keyword Fallback
    User Experience
      Streaming Responses
      Cancel Controls
      Live Telemetry
```
## 🧪 Testing & Quality Assurance

```mermaid
flowchart TD

    A["Agent Local Testing"] --> B["Unit Tests"]
    A --> C["Widget Tests"]
    A --> D["Recommended Device Tests"]

    B --> E["Encryption"]
    B --> F["Storage"]
    B --> G["Embeddings"]
    B --> H["Knowledge Extraction"]
    B --> I["Notification Rules"]

    C --> J["Application Widget"]
    C --> K["Markdown Renderer"]

    D --> L["Model Loading"]
    D --> M["Notification Permissions"]
    D --> N["Memory Pressure"]
    D --> O["Offline Operation"]

    classDef purple fill:#4C1D95,stroke:#A78BFA,color:#fff
    classDef cyan fill:#164E63,stroke:#22D3EE,color:#fff
    classDef green fill:#064E3B,stroke:#34D399,color:#fff

    class A purple
    class B,C,D cyan
    class E,F,G,H,I,J,K,L,M,N,O green
```

### Recommended Validation Checklist

- [ ] Verify encryption and decryption round-trip.
- [ ] Verify tampered encrypted data is rejected.
- [ ] Verify database persistence after restart.
- [ ] Verify entity and fact deduplication.
- [ ] Verify notification AND/OR precedence.
- [ ] Verify application-specific notification rules.
- [ ] Verify vector search and keyword fallback.
- [ ] Verify long-file processing cancellation.
- [ ] Verify Markdown and Mermaid rendering.
- [ ] Verify model loading under memory pressure.
- [ ] Verify inference with internet disabled.
- [ ] Verify notification permission revocation.
<br/>
<br/>
<br/>
<div align="center">

<img src="https://readme-typing-svg.demolab.com?font=JetBrains+Mono&weight=600&size=20&duration=3000&pause=1000&color=A78BFA&center=true&vCenter=true&width=750&lines=Your+AI.+Your+Rules.;Private+by+Design.;Intelligence+Without+Boundaries.;The+Future+of+AI+is+Personal." alt="Agent Local Philosophy"/>

<br/>

# AGENT LOCAL

### Intelligence stays with you.

**Built for a world where personal intelligence stays personal.**

<br/>

<img src="https://img.shields.io/badge/MADE_WITH-FLUTTER-02569B?style=for-the-badge&logo=flutter&logoColor=white"/>
<img src="https://img.shields.io/badge/POWERED_BY-GEMMA_3-7C3AED?style=for-the-badge&logo=google&logoColor=white"/>
<img src="https://img.shields.io/badge/BUILT_FOR-PRIVACY-059669?style=for-the-badge&logo=shield&logoColor=white"/>

<br/><br/>

<a href="#top">
<img src="https://img.shields.io/badge/↑_BACK_TO_TOP-312E81?style=for-the-badge"/>
</a>
<img width="100%" src="https://capsule-render.vercel.app/api?type=waving&color=0:020617,25:312e81,50:7c3aed,75:0891b2,100:020617&height=130&section=footer"/>
