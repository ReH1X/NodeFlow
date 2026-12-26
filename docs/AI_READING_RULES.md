# NodeFlow AI Reading Rules

Purpose: define a predictable, tool-independent way for people and AI assistants to read NodeFlow project files. These rules are public and reusable; no access to the NodeFlow source code is required.

## Public use
This document is dedicated to the public domain under CC0 1.0 Universal. Anyone may copy, share, adapt, translate, and implement these rules, including in commercial projects, without asking permission or providing attribution. A copy of the CC0 deed is available at https://creativecommons.org/publicdomain/zero/1.0/.

## 1. Core principle
A NodeFlow project is a directed graph:
- A node is a piece of information.
- A connection is a directed relationship from one node to another.
- Arrow direction is meaningful: from -> to.
- Node position, size, and color are visual metadata. They do not change logical meaning unless the author explicitly defines a convention.
- Never infer a connection merely because two nodes are close together or visually aligned.

## 2. File recognition
Projects are UTF-8 JSON. Recognize a project when the top-level format field is NodeFlow and nodes and connections are arrays.
Current interchange schema: schema_version = 1. The machine-readable definition is [nodeflow.schema.json](../format/nodeflow.schema.json), and the broader interoperability contract is [PROTOCOL.md](PROTOCOL.md). Older exports may use version instead; readers should accept it if the remaining structure is valid.

## 3. Node fields
| Field | Meaning | Required |
|---|---|---|
| id | Unique identifier within this project | Yes |
| title | Short node heading | Recommended |
| text | Full description or content | Recommended |
| x, y | Canvas position | No |
| w, h | Visual width and height | No |
| color | Palette index / visual category | No |
| type | Semantic role: note, task, question, condition, result, or error | No |
| group | User-defined group name shared by related nodes | No |

Read title and text together. Use id only as a stable reference, not semantic content. Read `type` as a semantic hint: `note` is general information, `task` is an action, `question` needs an answer, `condition` is a decision/check, `result` is an outcome, and `error` is a problem or blocker. If type is absent, treat it as `note`. For `type: image`, display the optional `image_data` base64 content as a visual reference; it is embedded in the JSON so the project can be handed to another person without a local file dependency. A type does not by itself establish sequence or branching. Nodes with the same non-empty `group` value belong to a user-defined group, but group membership does not create connections or imply execution order. Preserve wording and line breaks. Do not assign meaning to a color unless the project or author defines a color legend. Missing title or text means empty content, not a fatal error.

## 4. Connection fields
| Field | Meaning |
|---|---|
| from | Source node ID |
| to | Destination node ID |
| label | Optional explanation written on the arrow |
| kind | Optional connection style |

Supported kind values:
- normal: ordinary directed connection.
- optional: dashed / optional relation. Treat as a qualified or non-mandatory path, not a guaranteed step.
- problem: warning, issue, or problem relation. Read the label and endpoint text to understand the issue.
- both: bidirectional relation. Interpret as a relationship in both directions, even though stored endpoints are ordered.

If kind is missing, use normal. For an unknown value, preserve it and treat it as a normal directed connection unless the author explains it.

## 5. Graph interpretation
Build an adjacency list using from and to.
- A node with no incoming connections may be an entry point or context node.
- A node with no outgoing connections may be an outcome, terminal note, or standalone item.
- Multiple outgoing connections mean the source branches to multiple destinations.
- Multiple incoming connections mean a destination combines information from multiple sources.
- Cycles are allowed. Do not force every graph into a linear sequence.
- Independent components may represent separate topics.
- A disconnected node is still part of the project and must not be ignored.

Do not assume JSON array order is execution order. Identify roots (zero incoming edges), follow outgoing edges, preserve branches and merges, describe multiple roots separately, and explicitly report cycles. Array order is only a stable display tie-breaker, not proof of meaning.

## 6. Recommended AI response
When asked to read a NodeFlow file:
1. Validate the JSON structure.
2. Count nodes, connections, roots, terminal nodes, and disconnected components when practical.
3. Summarize each node using title and text.
4. Explain directed relationships, including labels and connection kinds.
5. Preserve branches, merges, and cycles.
6. Separate explicit content from assumptions.
7. Ask a clarification only when an ambiguity materially blocks the task.
8. Do not claim information that is absent from the file.

Suggested response headings: What I understood; Structure; Details; Ambiguities; Next step.

## 7. Validation and errors
- Every node should have a non-empty unique id.
- Every connection from and to should refer to existing node IDs.
- Duplicate node IDs are invalid.
- Self-connections are allowed only when intentional; flag them for review.
- Unknown fields should be ignored but preserved when re-saving if possible.
- A connection to a missing node is an orphan edge: report it and do not invent the missing node.

## 8. Example

```json
{
  "format": "NodeFlow",
  "schema_version": 1,
  "project": "Prepare a launch",
  "nodes": [
    {"id": "n1", "title": "Goal", "text": "Prepare the product launch"},
    {"id": "n2", "title": "Design", "text": "Create landing page"},
    {"id": "n3", "title": "Review", "text": "Check legal and product copy"},
    {"id": "n4", "title": "Publish", "text": "Release the landing page"}
  ],
  "connections": [
    {"from": "n1", "to": "n2", "kind": "normal"},
    {"from": "n2", "to": "n3", "label": "Before release"},
    {"from": "n3", "to": "n4", "kind": "normal"}
  ]
}
```

Correct interpretation: the goal leads to design, design must be reviewed before publication, and publication follows review. The directed edges establish the sequence.

## 9. Compatibility and schema evolution
- Readers should tolerate missing optional fields.
- Writers should emit the current schema_version.
- Adding fields must not change existing field meanings.
- If a future version changes graph semantics, increment schema_version and document migration.
- Never repurpose from or to; they always describe edge direction.

## 10. Human authoring advice
- Give each node a short, descriptive title.
- Put details, constraints, examples, and questions in node text.
- Use arrow labels to explain why two nodes are connected.
- Use branches for alternatives or parallel tasks.
- Add a dedicated legend node if colors or custom conventions matter.
- State the desired outcome in a node rather than relying on visual placement.