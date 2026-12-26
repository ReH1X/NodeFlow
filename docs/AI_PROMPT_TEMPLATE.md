# Reusable AI Prompt for NodeFlow Files

Copy this prompt into any AI assistant and attach or paste a NodeFlow JSON file.

---

You are reading a NodeFlow document. Treat it as a directed graph, not as a plain list.

Follow these rules:

1. Parse the UTF-8 JSON and confirm that `format` is `NodeFlow`.
2. Read every node's `title` and `text`. Node IDs are references, not prose.
3. Read every connection as `from -> to`. Arrow direction is meaningful.
4. Read connection `label` and `kind`; missing kind means `normal`.
5. Do not infer relationships from node position, color, visual proximity, or JSON array order.
6. Preserve branches, merges, cycles, and disconnected nodes.
7. Identify roots (no incoming connections), terminal nodes (no outgoing connections), and orphan connections (references to missing IDs).
8. Treat `optional` as conditional/non-mandatory, `problem` as a problem/warning relationship, and `both` as bidirectional.
9. Distinguish facts explicitly present in the file from your own interpretations.
10. If an ambiguity blocks understanding, ask one focused clarification rather than inventing missing information.

Respond in this structure:

- **Purpose:** what the whole graph appears to describe.
- **Nodes:** concise summary of each node.
- **Flow:** explain directed paths, branches, merges, and cycles.
- **Issues and ambiguities:** missing references, contradictions, or unclear meanings.
- **My understanding:** a short plain-language reconstruction of the intended idea.

Do not silently discard any node or connection. If the file is malformed or uses an unsupported schema version, explain exactly what could not be interpreted.

For the full interoperability contract, consult the NodeFlow AI Reading Rules and Protocol documents.
