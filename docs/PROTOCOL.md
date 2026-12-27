# NodeFlow Interoperability Protocol

**Status:** Draft 0.1  
**Format version:** 1  
**Purpose:** make NodeFlow graphs readable by people, applications, and AI systems without requiring a specific editor.

## Public use
This protocol and the NodeFlow interchange schema are dedicated to the public domain under CC0 1.0 Universal. Anyone may copy, adapt, translate, and implement them, including commercially, without permission or attribution. https://creativecommons.org/publicdomain/zero/1.0/

## 1. Data model

A NodeFlow document is a directed graph made of nodes and connections. The recommended portable filename extension is `.nodeflow`; the file contents are UTF-8 JSON and may also be inspected or processed by generic JSON tools. Editors SHOULD accept both `.nodeflow` and legacy `.json` files when the document identifies itself with `format: "NodeFlow"`.

- Nodes contain concepts, tasks, requirements, questions, decisions, or other information.
- Connections describe explicit relationships between nodes.
- A connection's `from` value is its source; `to` is its destination.
- Layout values are presentation metadata, not implied logic.

The canonical machine-readable schema is [nodeflow.schema.json](../format/nodeflow.schema.json).

## 2. Interoperability requirements

A conforming reader:
1. MUST parse UTF-8 JSON.
2. MUST recognize documents with `format: "NodeFlow"`.
3. MUST preserve node IDs and connection endpoints.
4. MUST interpret `from -> to` as the arrow direction.
5. MUST NOT infer edges from visual proximity or array order.
6. MUST preserve branches, merges, cycles, and disconnected nodes.
7. SHOULD report references to missing node IDs.
8. SHOULD ignore unknown optional fields without discarding them when round-tripping.

A conforming writer:
1. MUST emit `format: "NodeFlow"`.
2. MUST emit a `schema_version`.
3. MUST use unique, non-empty node IDs.
4. MUST reference existing node IDs from connections.
5. SHOULD retain unknown fields when editing a document it did not create.

## 3. Standard semantic node types

The optional node field `type` describes the intended role of a node. Readers MUST preserve it and SHOULD use it to improve interpretation. Supported values:

| type | Meaning |
|---|---|
| `note` | General information or context. |
| `task` | An action or work item to perform. |
| `question` | A question that needs an answer. |
| `condition` | A condition, test, or decision point. |
| `result` | An outcome or expected result. |
| `error` | A problem, risk, or blocker. |
| `image` | A visual reference attached to the node. `image_data` contains the image bytes encoded as base64. |

If `type` is missing or unknown, readers MUST treat the node as a generic note while preserving the original value when possible. Node type alone does not define execution order or branching logic; connections and their labels remain authoritative. For `image` nodes, readers SHOULD decode the optional `image_data` base64 string and display it as the node's visual reference. The data is embedded so the JSON remains portable without a separate local file. The optional `group` field is a user-defined group name; nodes sharing the same non-empty group value belong to the same visual/logical group. Group membership does not create connections or imply execution order.

## 4. Connection semantics

| kind | Required interpretation |
|---|---|
| `normal` | Directed relationship from source to destination. |
| `optional` | Directed relationship that is conditional, optional, or not guaranteed. |
| `problem` | Directed relationship identifying a problem, warning, or issue. |
| `both` | Relationship is meaningful in both directions. |

A missing `kind` defaults to `normal`. The `label` is user-authored text and is part of the relationship meaning.

## 5. AI reading procedure

An AI system should:
1. Validate the top-level structure and schema version.
2. Build a node lookup by ID.
3. Build incoming and outgoing adjacency lists.
4. Detect roots, terminal nodes, branches, merges, cycles, and disconnected components.
5. Read each node's title and body text.
6. Read each connection's direction, label, and kind.
7. Summarize only what is explicit; mark inferences as inferences.
8. Ask a focused question if a missing relationship or unclear phrase blocks understanding.

## 6. Semantic boundaries

The following have no universal meaning unless the project explicitly defines them:
- Node colors
- Node positions and sizes
- Relative distance between nodes
- Visual ordering from left to right or top to bottom
- Node ID naming conventions

A project may define local conventions in a legend node or project metadata. Such conventions apply only to that document unless standardized later.

## 7. Versioning

The `schema_version` field versions the data structure and core semantics. Readers should support known versions and fail gracefully on unsupported future versions. Additive optional fields should not require a version bump unless they change interpretation.

## 8. Example interpretation

Given connections `A -> B`, `A -> C`, and `B -> D`, the graph expresses a branch from A to B and C, with B leading to D. It does not say whether B and C happen sequentially or in parallel unless node text or connection labels specify that.

## 9. Initial conformance tests

A reader should pass these cases:
- A linear chain is read in edge direction.
- A branch is preserved as multiple outgoing edges.
- A merge is preserved as multiple incoming edges.
- A cycle is reported, not flattened into a false sequence.
- A disconnected node remains visible in the summary.
- An orphan edge is reported without fabricating a missing node.
- Unknown optional properties do not invalidate the document.
