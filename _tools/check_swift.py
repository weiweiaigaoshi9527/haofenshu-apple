# -*- coding: utf-8 -*-
import glob
import os
from tree_sitter import Language, Parser
import tree_sitter_swift

ROOT = r"D:\好分数\apple\HaoFenShu"
lang = Language(tree_sitter_swift.language())
parser = Parser(lang)

files = sorted(glob.glob(os.path.join(ROOT, "*.swift")))
total_errors = 0
for path in files:
    with open(path, "rb") as f:
        src = f.read()
    tree = parser.parse(src)
    errors = []

    def walk(node):
        if node.type == "ERROR" or node.is_missing:
            errors.append(node)
        for child in node.children:
            walk(child)

    walk(tree.root_node)
    if errors:
        total_errors += len(errors)
        print("=" * 70)
        print(os.path.basename(path), "errors:", len(errors))
        for node in errors[:20]:
            snippet = src[node.start_byte:node.end_byte].decode("utf-8", "replace")
            snippet = snippet.replace("\n", " ")[:160]
            print("  line %d-%d: %s | %s" % (node.start_point[0] + 1, node.end_point[0] + 1, node.type, snippet))
print("total:", total_errors)
