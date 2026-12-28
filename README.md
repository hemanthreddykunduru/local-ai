# Agent Local — Complete Technical & Architecture Report

> **100% Offline, On-Device Personal AI Assistant**  
> Built with **Flutter**, **Gemma 3 1B (MediaPipe `.task`)**, **SQLCipher**, **AES-256-GCM**, an interactive **Neo4j-style Knowledge Graph**, **local vector embeddings**, **Android notification capture with AND/OR filters**, and a **live RAM/CPU radial gauge**.

---

## Table of Contents

1. [Executive Overview & Offline-First Architecture](#1-executive-overview--offline-first-architecture)
2. [How the Mobile Phone Runs the LLM](#2-how-the-mobile-phone-runs-the-llm)
3. [Encrypted File Storage & Lifecycle](#3-encrypted-file-storage--lifecycle)
4. [Knowledge Graph (KG): What, How & Why](#4-knowledge-graph-kg-what-how--why)
5. [Facts: What, How & Why](#5-facts-what-how--why)
6. [Embeddings: What, How & Why](#6-embeddings-what-how--why)
7. [Entities & Relationships: How They Are Generated & Why](#7-entities--relationships-how-they-are-generated--why)
8. [Apps Tab, Notification Capture & Filter Engine](#8-apps-tab-notification-capture--filter-engine)
9. [Complete Technology Stack (Why, How & Use)](#9-complete-technology-stack-why-how--use)
10. [Live RAM & CPU Usage Gauge](#10-live-ram--cpu-usage-gauge)
11. [End-to-End Flow & Chat Grounding](#11-end-to-end-flow--chat-grounding)
12. [Specs, Constraints & Platform Matrix](#12-specs-constraints--platform-matrix)
13. [Project File Map](#13-project-file-map)

---

## 1. Executive Overview & Offline-First Architecture

**Agent Local** is a privacy-first personal AI assistant that runs **entirely on the mobile processor**. After installation, it requires **no internet connection, no cloud API, no backend server, and no external database**.

### What Runs Offline
- **LLM inference** (Gemma 3 1B on CPU)
- **Notification capture & filtering** (Android `NotificationListenerService`)
- **File encryption / decryption** (AES-256-GCM)
- **Local database encryption** (SQLCipher AES-256)
- **Entity, relationship & fact extraction** (LLM or Manual)
- **Local text chunking & vector embeddings** (256-dim pure-Dart embedder)
- **Hybrid KG + Embedding search**
- **Interactive Neo4j-style graph visualization** (`CustomPainter` + force-directed layout)
- **Markdown & Mermaid diagram rendering** (native Flutter widgets, no WebView)
- **RAM & CPU monitoring** (Android `ActivityManager` + `/proc/stat`)

```mermaid
flowchart TD
    subgraph Sources["Data Sources (On Device)"]
        N["Android Notifications\n(WhatsApp, Instagram, SMS, Gmail, UPI)"]
        F["User Files\n(.txt / .md via FilePicker)"]
        M["Manual Notes\n(In-App Dialog)"]
    end

    subgraph Security["Security & Filtering Layer"]
        AF["Apps Tab Toggles\n& Filter Engine\n(AND/OR + Excluded Words)"]
        ENC["AES-256-GCM Encryption\n(Key in Android KeyStore)"]
    end

    subgraph Storage["Private Encrypted Storage (PersonalAI/)"]
        P["data/pending/\n<Source>_<Timestamp>.txt"]
        DB[("database/personal_memory.db\n(SQLCipher AES-256)")]
    end

    subgraph Processing["On-Device AI Pipeline"]
        EMB["LocalEmbedder\n(Chunking + 256-dim Vectors)"]
        LLM["Gemma 3 1B IT\n(MediaPipe CPU)"]
        VAL["KnowledgeExtractor\n(JSON Validation & Noise Filter)"]
    end

    subgraph UI["Flutter UI"]
        CHAT["Chat Screen\n(Markdown + Mermaid)"]
        KGV["Knowledge & Files\n(Graph, Files, Facts, Embeddings, Entities, Apps)"]
        GAUGE["RAM / CPU Radial Gauge"]
    end

    N --> AF --> ENC
    F --> ENC
    M --> ENC
    ENC --> P

    P --> EMB --> DB
    P --> LLM --> VAL --> DB
    EMB --> LLM

    DB --> CHAT
    DB --> KGV
    LLM --> CHAT
    GAUGE -. "live 2s poll" .-> CHAT
    GAUGE -. "live 2s poll" .-> KGV
```

---

## 1A. Complete System Architecture Diagram

```mermaid
flowchart TB
    subgraph DeviceOS["Android Native Layer"]
        NLS["PersonalNotificationListener.kt\n(NotificationListenerService)"]
        AM["ActivityManager & /proc/stat\n(RAM / CPU Telemetry)"]
        PM["PackageManager\n(Installed Apps List)"]
        KS["Android KeyStore / iOS Keychain\n(256-bit Master Key)"]
    end

    subgraph Bridge["Platform Channels (MainActivity.kt)"]
        MC1["MethodChannel:\nagent_local/notifications"]
        MC2["MethodChannel:\nagent_local/system_stats"]
    end

    subgraph Config["Config & Preferences Layer"]
        NF["notification_filter.dart\n(Monitored Apps, Promo/Public/Mention/\nPayment Keywords, ExclusionRule AND/OR)"]
        PR["prompt_rules.dart\n(Markdown & Mermaid Auto Rules)"]
        SP["SharedPreferences\n(Toggles, Enabled Apps, Custom Filters)"]
    end

    subgraph Services["Core Services Layer"]
        ENC["EncryptionService\n(AES-256-GCM + SHA-256 Key Derivation)"]
        SM["MemoryStorageManager\n(PersonalAI/ pending, processed, failed, logs)"]
        NS["NotificationCaptureService\n(Sync, Filter & Prune Pending Files)"]
        EMB["LocalEmbedder\n(Chunker + 256-dim Vectors + Cosine Search)"]
        EXT["KnowledgeExtractor\n(Few-Shot JSON Prompt, Validation, Noise Filter)"]
        KGS["KgService\n(Persistent File Thread, Cancel, Hybrid Search)"]
    end

    subgraph Storage["Encrypted Local Storage"]
        TXT["data/pending/*.txt\n(<Source>_<Timestamp>.txt, ENC1)"]
        DB[("personal_memory.db\nSQLCipher AES-256\n(sources, entities, relationships, facts, embeddings)")]
        LOG["logs/pipeline.log\n(AES-256-GCM per line)"]
    end

    subgraph AI["On-Device LLM Runtime (100% Offline)"]
        EDGE["flutter_edge_ai +\nflutter_edge_ai_mediapipe 1.4.0"]
        MODEL["Gemma3-1B-IT_multi-prefill-seq_q8_ekv2048.task\n(CPU Backend, 2048-token window)"]
    end

    subgraph UI["Flutter Presentation Layer"]
        MAIN["main.dart\n(Chat Screen + AppBar)"]
        MD["MarkdownResponseView\n(GFM + Native Mermaid)"]
        GAUGE["SystemUsageGauge\n(Dual 270° Radial RAM/CPU)"]
        KGSCR["KnowledgeGraphScreen\n(6 Tabs: Graph | Files | Facts | Embeddings | Entities | Apps)"]
        NEO["Neo4jGraphView\n(Organic Circular Force Layout,\nDrag, Search, Multi-Type Filter, CRUD)"]
    end

    NLS --> MC1
    PM --> MC1
    AM --> MC2
    MC1 --> NS
    MC2 --> GAUGE
    KS --> ENC

    NF --> NS
    SP --> NS
    SP --> KGSCR
    PR --> MAIN

    ENC --> SM
    ENC --> DB
    NS --> SM
    SM --> TXT
    SM --> LOG
    KGS --> SM
    KGS --> DB
    KGS --> EMB
    KGS --> EXT
    KGS --> EDGE
    EDGE --> MODEL

    MAIN --> KGS
    MAIN --> EDGE
    MAIN --> MD
    MAIN --> GAUGE
    KGSCR --> KGS
    KGSCR --> NS
    KGSCR --> NEO
    KGSCR --> GAUGE
```

---

## 1B. Complete Application Flow Diagram

```mermaid
flowchart TD
    START([App Launch]) --> INIT_KEY["Load / Create 256-bit Master Key\n(KeyStore / Keychain)"]
    INIT_KEY --> INIT_FS["Create PersonalAI/ Folders\n& Open SQLCipher DB v2"]
    INIT_FS --> SYNC_START["Sync Queued Non-Promo Notifications"]
    SYNC_START --> INIT_LLM{"Model Already Installed\nin Internal Storage?"}
    INIT_LLM -- No --> COPY["One-Time Copy .task from APK\n(~1.07 GB)"]
    INIT_LLM -- Yes --> LOAD["Load Gemma 3 1B on CPU\n(maxTokens: 2048)"]
    COPY --> LOAD
    LOAD --> READY([Ready - Offline])

    READY --> BRANCH{User Action}

    %% Chat Branch
    BRANCH -- "Send Chat Prompt" --> GREET{"Greeting / Casual?"}
    GREET -- Yes --> MAIN_LLM["Send to Gemma 3 1B"]
    GREET -- No --> HYBRID["Hybrid Search:\nKG Entities + Facts + Rels + Embeddings"]
    HYBRID --> STRICT{"Known Entity +\nMissing Strict Field?"}
    STRICT -- Yes --> FALLBACK["Return: 'Information not available in memory.'"]
    STRICT -- No --> MATCH{"Memory Context\nFound?"}
    MATCH -- Yes --> TEMP_LLM["Attach Clean Context ->\nTemp Isolated LLM Session"]
    MATCH -- No --> RULE["Apply Prompt Rules\n(Markdown / Mermaid)"] --> MAIN_LLM
    TEMP_LLM --> RENDER["Normalize \\n ->\nStream Markdown & Mermaid"]
    MAIN_LLM --> RENDER

    %% Files & Notifications Branch
    BRANCH -- "Open Knowledge & Files" --> TABS{Select Tab}

    TABS -- "Apps Tab" --> APPS["Toggle Monitored / Installed Apps\nEdit Excluded Words & AND/OR Rules"]
    APPS -- "Tap Sync" --> PRUNE["Pull New Notifications\n& Prune Matching Pending Files"]
    PRUNE --> PENDING["data/pending/\n<Source>_<Timestamp>.txt"]

    TABS -- "Files Tab" --> ADD_FILE["Import .txt/.md, Write Note,\nor Live 4s Notification Sync"]
    ADD_FILE --> PENDING
    PENDING --> AUTO_E{"Auto-Process\nUploads ON?"}
    AUTO_E -- Yes --> EMB_SAVE["Chunk Text -> 256-dim Vectors\n-> Save to SQLCipher -> Delete File"]
    AUTO_E -- No --> FILE_ACT["Tap / Long-Press File:\nView | Edit | To KG | Embed | Delete"]
    FILE_ACT -- "Embed" --> EMB_SAVE
    FILE_ACT -- "To KG (Manual)" --> KG_SAVE["Save to SQLCipher -> Delete File"]
    FILE_ACT -- "To KG (LLM)" --> THREAD["Open ONE LLM Thread per File\nExtract Chunk 1 -> Chunk 2 -> ... -> Validate JSON"]
    THREAD -- "Done / Cancel" --> KG_SAVE

    %% Embeddings Branch
    TABS -- "Embeddings Tab" --> EMB_TAB["View / Edit / Delete /\nLong-Press Multi-Select Chunks"]
    EMB_SAVE --> AUTO_K{"Auto-Chunk\nto KG ON?"}
    AUTO_K -- Yes --> THREAD_EMB["Group Chunks by File ->\nOne LLM Thread per File -> Save KG -> Delete Chunks"]
    EMB_TAB -- "Add to KG (Cancelable)" --> THREAD_EMB
    THREAD_EMB --> KG_VIEW

    %% Graph / Facts / Entities Branch
    TABS -- "Graph / Facts / Entities" --> KG_VIEW["Neo4j Circular Organic Graph\nPan, Zoom, Drag, Search, Multi-Type Filter\nAdd Linked Node | Edit | Delete"]
    KG_SAVE --> KG_VIEW
```

---

## 2. How the Mobile Phone Runs the LLM

### Model Specifications
| Property | Value |
|---|---|
| **Model File** | `Gemma3-1B-IT_multi-prefill-seq_q8_ekv2048.task` |
| **Architecture** | Gemma 3, 1 Billion Parameters, Instruction-Tuned |
| **Quantization** | `q8` (8-bit quantized weights, ~1.07 GB on disk) |
| **Context Window** | `ekv2048` (2,048 tokens total: prompt + context + output) |
| **Runtime** | Google MediaPipe LLM Inference (`tasks-genai` via `flutter_edge_ai_mediapipe: 1.4.0`) |
| **Compute Backend** | `PreferredBackend.cpu` (forced on mobile to prevent GPU OOM crashes, especially on iOS) |
| **APK Packaging** | `androidResources { noCompress += "task" }` (avoids double-compression and speeds up reading) |

### Startup & Execution Lifecycle

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant FS as Internal Storage
    participant MP as MediaPipe Engine (CPU)
    participant User as User

    App->>FS: Check FlutterEdgeAi.isModelInstalled()
    alt First Launch Only
        App->>FS: Copy 1.07 GB .task from APK assets
        Note over App,FS: One-time copy (~1-2 min)
    else Subsequent Launches
        Note over App,FS: Skips copy immediately
    end
    App->>MP: getActiveModel(maxTokens: 2048, cpu)
    MP-->>App: Model ready in RAM
    User->>App: Send prompt
    App->>MP: addQueryChunk(prompt)
    MP-->>App: Stream tokens via generateChatResponseAsync()
    App-->>User: Render live Markdown / Mermaid
```

### Key Optimizations Used
1. **One-Time Asset Copy**: Checks `isModelInstalled(kModelFilename)` before calling `installModel().fromAsset(...)` so subsequent launches skip copying the 1.07 GB file.
2. **Persistent LLM Thread per File**: During chunked KG extraction, `_runInFileSession` opens **one** `model.openChat()` thread per file and feeds `chunk 1 → chunk 2 → ... → chunk N` sequentially inside that same thread. This lets the model retain context across chunks, saves CPU cycles, and reduces missed relationships/hallucinations. The thread closes and resets only after all chunks of that file finish.
3. **Isolated Chat Sessions for KG Grounding**: KG-grounded questions use a temporary `openChat()` session so earlier unrelated chat turns never contaminate factual answers.
4. **Escaped Newline Normalization**: Gemma 3 1B occasionally outputs literal `\n` or `\\n` characters. `MarkdownResponseView._normalizeText()` converts them to real newlines so headings, lists, and ```` ```mermaid ```` diagrams render properly.

---

## 3. Encrypted File Storage & Lifecycle

### Directory Structure (Private App Storage)
```text
PersonalAI/
├── data/
│   ├── pending/      # Incoming encrypted .txt files: <Source>_<YYYYMMDD_HHMMSS_mmm>.txt
│   ├── processed/    # Reserved lifecycle folder
│   └── failed/       # Files that failed validation/extraction (kept for retry)
├── database/
│   └── personal_memory.db   # SQLCipher AES-256 encrypted SQLite DB
├── models/           # Reserved model directory
└── logs/             # Encrypted pipeline.log (AES-256-GCM per line)
```

### How Encryption Works
- **Master Key**: 256-bit random key generated via `Random.secure()` and stored in **Android KeyStore / iOS Keychain** using `flutter_secure_storage`.
- **Key Separation**: Two distinct 256-bit keys are derived via SHA-256 domain separation:
  - File encryption key: `SHA-256("personal-ai-file-v1:" || masterKey)`
  - Database password: `Base64URL(SHA-256("personal-ai-db-v1:" || masterKey))`
- **File Cipher**: **AES-256-GCM** with a fresh random 96-bit nonce per encryption.
  - Format on disk: `ENC1:<base64(nonce[12] + ciphertext + mac[16])>`
  - Both encrypted content and integrity are protected — tampering is rejected automatically.

### File Naming & Sorting
- Every new file is named **`<Source>_<YYYYMMDD_HHMMSS_mmm>.txt`** (for example: `WhatsApp_20261227_205135_123.txt`).
- The **Files** tab sorts **newest first** (most recent at the top, older at the bottom).
- Logical plain-text format (encrypted at rest):
  ```text
  Event ID: EVT_20261227_205135_123
  Timestamp: 2026-12-27T20:51:35+05:30
  Source: WhatsApp

  Rahul is working on Project Alpha.
  ```

### Why Files Are Deleted After Processing
Once a file is successfully processed into either **Knowledge Graph** or **Embeddings**, the temporary `.txt` file is automatically deleted from `pending/`. This saves device storage and avoids re-ingesting duplicate raw data.

---

## 4. Knowledge Graph (KG): What, How & Why

### Why a Knowledge Graph?
A small 1B on-device LLM has limited memory and can easily forget or hallucinate personal details. A **Knowledge Graph** stores structured, deduplicated, queryable knowledge (`Entity —[relationship]→ Entity`) in an encrypted local SQLite database so answers stay grounded, accurate, and fast to retrieve.

### Database Schema (`personal_memory.db` — SQLCipher v2)

```mermaid
erDiagram
    SOURCES {
        text event_id PK
        text filename
        text source
        text timestamp
        text status
        text error_message
        text content_hash
        text created_at
        text processed_at
    }
    ENTITIES {
        int id PK
        text name
        text normalized_name UK
        text entity_type
        text source_event_id
        text created_at
        text updated_at
    }
    RELATIONSHIPS {
        int id PK
        int subject_id FK
        text predicate
        int object_id FK
        real confidence
        text source_event_id
        text timestamp
    }
    FACTS {
        int id PK
        int entity_id FK
        text attribute
        text value
        text statement
        text source_event_id
        text source_name
        text timestamp
        text content_hash UK
    }
    EMBEDDINGS {
        int id PK
        text source_event_id
        text source_name
        text filename
        int chunk_index
        text content
        text vector_json
        text content_hash UK
        text timestamp
    }

    ENTITIES ||--o{ RELATIONSHIPS : "subject_id"
    ENTITIES ||--o{ RELATIONSHIPS : "object_id"
    ENTITIES ||--o{ FACTS : "entity_id"
```

### Interactive Neo4j-Style Graph Viewer
Implemented in `lib/widgets/neo4j_graph_view.dart` using native Flutter `CustomPainter` (no WebView):
- **Dynamic Circular Organic Layout**: Uses a seeded pseudo-random scatter inside a circle whose radius/circumference grows automatically with the number of nodes (`circleRadius = max(260, 140 + sqrt(n) * 140)`), settled with a bounded Fruchterman-Reingold force-directed layout clamped to the circle.
- **Direct Gestures**: Pinch to zoom, pan across the canvas, drag any individual node freely, tap any node or edge to inspect.
- **Full CRUD**:
  - Add a **linked node + relationship** from any selected node (with arrow direction toggle).
  - **Edit** or **delete** nodes.
  - **Edit** (rename/swap direction) or **delete** relationships.
- **Search & Multi-Select Type Filters**: Search across both node names/types and relationship labels; filter by multiple entity types simultaneously with checkmarks + **Clear filter**.
- **Color-Coded Entity Types**: Distinct colors for `person`, `family`/`relative`, `project`, `organization`/`institution`/`company`/`school`/`university`/`office`, `location`/`place`/`state`/`country`, `city`, `technology`/`tool`/`software`, `date`/`time`/`deadline`, `money`/`currency`/`salary`, `measurement`/`unit`/`metric`, `role`/`job`, `subject`/`topic`, `event`/`meeting`, `product`/`device`, `concept`, plus a deterministic 10-color palette fallback for custom types.

---

## 5. Facts: What, How & Why

- **What**: Atomic natural-language statements linked to an entity (`entity`, `attribute`, `value`, `statement`).
- **How**: Extracted alongside entities and relationships (via LLM or Manual KG entry) and deduplicated by `SHA-256(normalized_entity | attribute | value)`.
- **Why**: Gives the LLM clear, complete sentences to read during retrieval (e.g., *"The deadline for Project Alpha is 15 January 2027."*) rather than forcing it to reconstruct meaning only from graph edges.
- **Management**: Viewable and deletable individually in the **Facts** tab and inside the selected node's inspector card.

---

## 6. Embeddings: What, How & Why

### Why Local Embeddings?
Not every piece of text is best stored immediately as KG triples. Chunking files into vector embeddings gives:
1. **Instant ingestion** (no LLM inference needed to save a file).
2. **Semantic/lexical recall** for free-form notes, paragraphs, and conversations.
3. **Controlled KG extraction** — users can inspect, edit, delete, or long-press multi-select chunks and send them to the KG one file-thread at a time.

### How `LocalEmbedder` Works
Implemented in `lib/memory/local_embedder.dart` (100% pure Dart, zero extra model download):
1. **Text Chunking**: Splits long text into overlapping chunks (`maxChars: 420–512`, `overlapChars: 60–64`) along paragraph/space boundaries so sentences aren't cut in half.
2. **256-Dimensional Signed Feature Hashing**:
   - Unigrams (weight `1.0`)
   - Character trigrams for words ≥ 4 chars (weight `0.35`, handles partial/morphological matches)
   - Adjacent word bigrams (weight `0.65`, captures phrases like `"project alpha"`)
   - L2-normalized to unit length for cosine similarity.
3. **Search**: Computes cosine similarity (`minScore: 0.22`), with a keyword-overlap fallback if vector score is below threshold.
4. **Chunk Lifecycle**:
   - Chunks are stored encrypted inside SQLCipher (`embeddings` table).
   - Users can **edit** (recomputes vector + hash automatically) or **delete** any chunk.
   - Turning on **Automatically chunk to KG** (or tapping **Add to KG** on selected chunks) extracts chunks into the KG using one persistent LLM thread per file, then **automatically deletes** each uploaded chunk from `embeddings`.

---

## 7. Entities & Relationships: How They Are Generated & Why

### Two Extraction Modes
When processing a file to the Knowledge Graph, the user chooses:
1. **Use LLM** (automatic extraction via Gemma 3 1B)
2. **Manual** (direct form: Entity 1 + type, Relationship, Entity 2 + type, optional fact)

### Chunk-by-Chunk Persistent Extraction Flow

```mermaid
flowchart LR
    F["Encrypted File\n(> 512 chars?)"] --> C["Split into Chunks\n(512 chars, 64 overlap)"]
    C --> S["Open ONE LLM Thread\n(model.openChat)"]
    S --> C1["Chunk 1\nFew-Shot JSON Prompt"]
    C1 --> V1["Validate & Filter\n(Remove noise/pronouns)"]
    V1 --> DB["Save to SQLCipher"]
    C1 -. "same thread context" .-> C2["Chunk 2\nFew-Shot JSON Prompt"]
    C2 --> V2["Validate & Filter"]
    V2 --> DB
    C2 --> CLOSE["Close & Reset Thread\nDelete File/Chunk"]
```

### Prompt Quality & Noise Guards (`knowledge_extractor.dart`)
- Uses a **few-shot JSON example** tuned for Gemma 3 1B.
- Keeps entity names short (1–4 words) and predicates short (1–3 words).
- **Nickname ↔ Real Name Tagging**: Instructs the LLM that if a sender header uses a nickname and the message/reply uses a real name (e.g., sender `"Chintu"`, reply `"Hi Rahul"`), it emits `Chintu -- "nickname of" --> Rahul`.
- **Automatic Validation & Cleanup**:
  - Strips markdown code fences and trailing commas.
  - Filters out pronouns and generic garbage words (`it`, `he`, `she`, `they`, `text`, `file`, `note`, `information`, `user`, etc.).
  - Rejects self-loop relationships (`subject == object`).
  - Deduplicates entities (`normalized_name`), relationships (`subject_id, predicate, object_id`), and facts (`content_hash`).

---

## 8. Apps Tab, Notification Capture & Filter Engine

### Architecture
- **Android Native**: `PersonalNotificationListener.kt` (`NotificationListenerService`) reads incoming and replied messages from `Notification.EXTRA_MESSAGES` (`MessagingStyle`).
- **Bridge**: `MainActivity.kt` exposes `MethodChannel("agent_local/notifications")`:
  - `isPermissionGranted`
  - `openPermissionSettings`
  - `getPendingNotifications`
  - `getInstalledApps` (lists every launchable app installed on the phone)
- **Live Sync**: When **Knowledge & Files** is open, a 4-second timer pulls new notifications automatically and reflects them live in the **Files** tab.

### Multi-Layer Filtering Pipeline (`lib/config/notification_filter.dart`)

```mermaid
flowchart TD
    IN["Incoming Notification"] --> A{"App Enabled in\nApps Tab?"}
    A -- No --> DROP["Drop"]
    A -- Yes --> B{"Matches Custom\nExcluded Words?"}
    B -- Yes --> DROP
    B -- No --> C{"Matches Compound\nAND / OR Rules\nfor This App?"}
    C -- Yes --> DROP
    C -- No --> D{"Promo / Marketing /\nOTP Keyword?"}
    D -- Yes --> DROP
    D -- No --> E{"Payment Send/Receive\nKeyword?"}
    E -- Yes --> KEEP["Encrypt & Save\nto pending/"]
    E -- No --> F{"Personal Mention\n(@, replied, tagged, DM)?"}
    F -- Yes --> KEEP
    F -- No --> G{"Public Social Noise\n(reel, live, trending)?"}
    G -- Yes --> DROP
    G -- No --> KEEP
```

### Filter Features in the `Apps` Tab
- **Notification Capture Card**: Shows permission state with **Allow** / **Sync**.
- **Expandable `Exclude Words / Phrases` Card** (`ExpansionTile` with down/up arrow):
  - **Single Word / Phrase Chips**: Add words dynamically; shown as LinkedIn-style chips with `×` to remove and tap to edit.
  - **Compound `AND / OR` Rules**: Build rules like `EMI AND payment OR money` (`AND` has higher precedence than `OR`) and scope each rule to **All Apps** or specific apps.
- **Sync Pruning**: Tapping **Sync** checks all existing pending `.txt` files against your active excluded words and `AND / OR` rules, automatically deleting any files that match.
- **Full Installed App List**: Merges default monitored apps (WhatsApp, Instagram, SMS/Messages, Gmail, Payments/UPI) with all installed launchable apps on the device, with individual toggles and **Select All / Deselect All**.

---

## 9. Complete Technology Stack (Why, How & Use)

| Technology / Package | Why We Use It | How It Is Used |
|---|---|---|
| **Flutter / Dart** | Single codebase for mobile, web & desktop UI | All screens, widgets, business logic & tests |
| **`flutter_edge_ai` + `flutter_edge_ai_mediapipe: 1.4.0`** | Keeps direct support for MediaPipe `.task` LLM bundles offline | Loads & streams Gemma 3 1B on Android/iOS CPU |
| **`sqflite_sqlcipher`** | Full database-level AES-256 encryption at rest | Stores `entities`, `relationships`, `facts`, `sources`, `embeddings` |
| **`flutter_secure_storage`** | Hardware-backed key storage (KeyStore / Keychain) | Stores the 256-bit master encryption key |
| **`cryptography` + `crypto`** | Modern authenticated encryption & hashing | AES-256-GCM file/log encryption + SHA-256 deduplication |
| **`path_provider` + `path`** | Safe private app storage paths | Manages `PersonalAI/data/`, `database/`, `models/`, `logs/` |
| **`file_picker`** | Native OS file selection without broad storage permissions | Imports user `.txt` and `.md` files into encrypted storage |
| **`shared_preferences`** | Fast lightweight key-value persistence | Saves toggles, enabled apps, excluded words & AND/OR rules |
| **`flutter_markdown_plus` + `markdown`** | Native offline rich-text formatting | Renders headings, bold, lists, tables, code blocks |
| **`mermaid_flutter`** | Native offline diagram rendering (no WebView) | Renders ```` ```mermaid ```` diagrams in chat responses with fullscreen view |
| **Custom `CustomPainter`** | Zero-overhead native 60fps canvas rendering | Powers `Neo4jGraphView` and `SystemUsageGauge` |
| **Android `NotificationListenerService`** | Official OS API for reading message & reply notifications | Captures incoming & replied notifications offline |

---

## 10. Live RAM & CPU Usage Gauge

Implemented in `lib/widgets/system_usage_gauge.dart` + `MainActivity.kt` (`MethodChannel("agent_local/system_stats")`):
- **Placement**: Shown in the AppBar of **both** the main chat screen (between **Agent Local** and the KG icon) and the **Knowledge & Files** screen.
- **Visual Style**: Compact dual concentric 270° radial gauge:
  - **Outer ring**: RAM usage (`R:%`) from Android `ActivityManager.MemoryInfo`
  - **Inner ring**: CPU usage (`C:%`) from `/proc/stat` delta (fallback to `Process.getElapsedCpuTime()` normalized by core count)
- **Color Thresholds**:
  - **Green**: `< 50%`
  - **Orange**: `50% – 75%`
  - **Red**: `> 75%` (up to `100%`)
- **Why**: Gives real-time visibility into device load while loading the 1.07 GB model or running chunk-by-chunk KG extraction. Tapping opens a dialog with exact `used / total MB`.

---

## 11. End-to-End Flow & Chat Grounding

```mermaid
flowchart TD
    Q["User Question"] --> G{"Greeting / Casual?\n(Hi, Hello, Thanks, etc.)"}
    G -- Yes --> DIRECT["Send directly to Gemma 3 1B\n(Natural short reply)"]
    G -- No --> RET["Hybrid Search\n(KG Entities + Facts + Rels + Embeddings)"]
    RET --> MISS{"Known entity + strict\nmissing field (salary,\nphone, email, etc.)?"}
    MISS -- Yes --> SAFE["Return:\n'Information not available in memory.'"]
    MISS -- No --> HAS{"Any KG / Embedding\nmatches?"}
    HAS -- Yes --> CTX["Attach clean Memory Context\n(No filenames or event IDs)"]
    CTX --> LLM_TEMP["Isolated Temp LLM Session"]
    HAS -- No --> RULES["Apply Prompt Rules\n(Markdown / Mermaid if relevant)"]
    RULES --> LLM_MAIN["Main LLM Chat Session"]
    LLM_TEMP --> OUT["Streamed Markdown / Mermaid UI"]
    LLM_MAIN --> OUT
```

- **Prompt Rules (`lib/config/prompt_rules.dart`)**: Triggered automatically behind the scenes based on keywords (e.g., `diagram` → Mermaid code block; `explain` / `compare` → Markdown headings & bullets). Casual `"Hi"` gets a short natural reply.
- **No Internal Metadata Leakage**: File names, event IDs, and source chips are stripped from the LLM context and chat UI.

---

## 12. Specs, Constraints & Platform Matrix

### Hardware & Performance Constraints
- **Storage**: ~1.07 GB bundled model (`q8`). Switching to a `q4` variant cuts storage roughly in half (~550 MB).
- **RAM**: **6 GB+ RAM** recommended on mobile (4 GB works tightly with OS memory pressure).
- **CPU Speed**: Token generation runs on CPU (`PreferredBackend.cpu`). Long files use chunking + persistent thread reuse + Cancel buttons to keep CPU/battery manageable.
- **Context Window**: 2,048 tokens total (`ekv2048`).
- **Model Scale**: 1B parameters — great for concise Q&A and short clean chunks; complex text benefits from few-shot prompting, chunking, validation filters, and Manual KG entry.
- **Embeddings**: Feature-hashing 256-dim vectors (fast, zero extra storage, great lexical/phrase matching; weaker on pure synonyms than neural embedding models).

### Platform Support Matrix
| Feature | Android | iOS | Windows / Linux |
|---|---|---|---|
| **UI, Markdown, Mermaid, KG Viewer** | ✅ Ready | ✅ Ready | ✅ Ready |
| **AES-256-GCM File Encryption & Embeddings** | ✅ Ready | ✅ Ready | ✅ Ready |
| **LLM (`.task` via `flutter_edge_ai_mediapipe: 1.4.0`)** | ✅ Ready | ⚠️ Needs Mac `Podfile` (`iOS 16.0+`, static) | ❌ Needs `flutter_edge_ai_litertlm` (`.litertlm`) |
| **Encrypted DB (`sqflite_sqlcipher`)** | ✅ Ready | ✅ Ready | ❌ Needs desktop SQLite FFI backend |
| **Notification Capture & RAM/CPU Gauge** | ✅ Ready | ❌ OS-restricted | ❌ Desktop-specific API needed |

---

## 13. Project File Map

| File | Responsibility |
|---|---|
| `lib/main.dart` | App entry point, model loading, KG-grounded chat, Markdown/Mermaid streaming, AppBar gauge |
| `lib/config/prompt_rules.dart` | Editable automatic prompt rules (Mermaid diagram & Markdown triggers) |
| `lib/config/notification_filter.dart` | Editable monitored apps list, promo/public/mention/payment filters, `ExclusionRule` (`AND`/`OR`) |
| `lib/memory/encryption_service.dart` | KeyStore/Keychain master key, AES-256-GCM encrypt/decrypt, SQLCipher password derivation |
| `lib/memory/storage_manager.dart` | `PersonalAI/` folder structure, `<Source>_<Timestamp>.txt` naming, newest-first sorting, encrypted logs |
| `lib/memory/memory_database.dart` | SQLCipher schema v2 (`sources`, `entities`, `relationships`, `facts`, `embeddings`) + full CRUD |
| `lib/memory/local_embedder.dart` | Pure-Dart chunker, 256-dim feature-hashing embedder, cosine similarity search |
| `lib/memory/knowledge_extractor.dart` | Few-shot JSON prompt (with `nickname of` support), JSON repair & noise filtering |
| `lib/memory/kg_service.dart` | Chunked KG pipeline with persistent LLM thread per file, cancel support, hybrid search & grounding |
| `lib/memory/notification_service.dart` | Android notification bridge, installed apps query, filter persistence & existing-file pruning |
| `lib/memory/models.dart` | Shared data models (`MemoryEntity`, `MemoryRelationship`, `MemoryFact`, `MemoryEmbedding`, etc.) |
| `lib/widgets/knowledge_graph_screen.dart` | 6-tab UI (**Graph**, **Files**, **Facts**, **Embeddings**, **Entities**, **Apps**), long-press multi-select, auto toggles, cancel controls |
| `lib/widgets/neo4j_graph_view.dart` | Dynamic circular organic Neo4j-style graph, node dragging, search, multi-type filters, edit/delete/add-linked |
| `lib/widgets/markdown_response_view.dart` | Escaped `\n` normalization, GitHub Flavored Markdown & native Mermaid renderer with fullscreen |
| `lib/widgets/system_usage_gauge.dart` | Compact concentric RAM/CPU radial gauge (Green/Orange/Red thresholds) |
| `android/.../MainActivity.kt` | MethodChannels for notifications, installed apps, and live RAM/CPU stats |
| `android/.../PersonalNotificationListener.kt` | Android `NotificationListenerService` capturing incoming & replied messages with allowlist & promo filter |
| `test/memory_pipeline_test.dart` | Unit tests for encryption, storage, sorting, extractor, Mermaid, embedder, and `ExclusionRule` |
| `test/widget_test.dart` | Widget tests for `AgentLocalApp` and `MarkdownResponseView` |
