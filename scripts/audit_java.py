#!/usr/bin/env python3
"""Mechanical java-spec audit.

Usage:  python audit_java.py [project-dir] [--max-method-lines 30] [--max-class-lines 300]
Needs:  pip install tree-sitter tree-sitter-java
Exit:   0 when clean, 1 when any rule fails.

Scans src/main and src/test. Skips target, .git, and node_modules.
Class length is the type's own span, not the file length.
Record components must be named in the record JavaDoc with @param.
@author Emerson Lima is required on public types under src/main only.
"""
import argparse
import collections
import os
import re
import sys

try:
    import tree_sitter_java as tsj
    from tree_sitter import Language, Parser
except ImportError:
    sys.exit("Missing dependency. Run: pip install tree-sitter tree-sitter-java")

ap = argparse.ArgumentParser()
ap.add_argument("path", nargs="?", default=".")
ap.add_argument("--max-method-lines", type=int, default=30)
ap.add_argument("--max-class-lines", type=int, default=300)
ap.add_argument("--max-params", type=int, default=3)
args = ap.parse_args()

parser = Parser(Language(tsj.language()))
found = collections.defaultdict(list)


def add(rule, path, line, msg=""):
    rel = os.path.relpath(path, args.path)
    found[rule].append(f"{rel}:{line} {msg}".strip())


def walk(node):
    yield node
    for child in node.children:
        yield from walk(child)


def previous_javadoc(node):
    prev = node.prev_named_sibling
    while prev is not None and prev.type == "line_comment":
        prev = prev.prev_named_sibling
    if prev is not None and prev.type == "block_comment" and prev.text.startswith(b"/**"):
        return prev.text.decode("utf-8", "replace")
    return None


def modifiers(node):
    block = next((c for c in node.children if c.type == "modifiers"), None)
    return block.text.decode("utf-8", "replace") if block else ""


def nesting_depth(node, depth=0):
    best = depth
    for child in node.children:
        deeper = depth + 1 if child.type in (
            "if_statement",
            "for_statement",
            "enhanced_for_statement",
            "while_statement",
            "switch_expression",
            "try_statement",
        ) else depth
        best = max(best, nesting_depth(child, deeper))
    return best


def is_main_source(path):
    norm = path.replace("\\", "/")
    return "/src/main/" in f"/{norm}" or norm.startswith("src/main/")


def is_comment_line(line):
    stripped = line.strip()
    return stripped.startswith("//") or stripped.startswith("*") or stripped.startswith("/*")


root = args.path
src_files = []
for dirpath, dirnames, filenames in os.walk(root):
    dirnames[:] = [d for d in dirnames if d not in ("target", ".git", "node_modules")]
    for name in filenames:
        full = os.path.join(dirpath, name)
        if name.endswith(".java"):
            src_files.append(full)
        if name == "application.properties" or re.match(r"application-.+\.properties$", name):
            sibling = name[:-11] + ".yml"
            if os.path.exists(os.path.join(dirpath, sibling)):
                add("mixed-config", full, 1, "same profile is defined in both yml and properties")

for path in sorted(src_files):
    with open(path, encoding="utf-8") as handle:
        code = handle.read()
    tree = parser.parse(code.encode("utf-8"))
    main = is_main_source(path)
    if main and "@author Emerson Lima" not in code:
        add("missing-author", path, 1, "expected '@author Emerson Lima' on public types in src/main")
    for number, line in enumerate(code.split("\n"), 1):
        if is_comment_line(line):
            continue
        if re.search(r"System\.(out|err)\.|printStackTrace\(\)", line):
            add("system-out", path, number)
        if re.search(r"\bLocalDateTime\b", line) and not line.strip().startswith("import"):
            add("local-date-time", path, number, "use Instant")
        if re.search(r"^\s*import\s+(static\s+)?[\w.]+\.\*;", line):
            add("wildcard-import", path, number)
        if re.search(r"@(MockBean|SpyBean)\b", line):
            add("mock-bean", path, number, "Boot 3.4+ and Boot 4 use @MockitoBean")
        if re.search(r"(TODO|FIXME)(?!.*(?:[A-Z]+-\d+|#\d+))", line):
            add("todo-without-ticket", path, number)
    for node in walk(tree.root_node):
        kind = node.type
        mods = modifiers(node) if kind in (
            "field_declaration",
            "class_declaration",
            "record_declaration",
            "interface_declaration",
            "enum_declaration",
            "method_declaration",
            "constructor_declaration",
        ) else ""
        if kind == "field_declaration" and re.search(r"@(Autowired|Inject|Resource)\b", mods):
            add("field-injection", path, node.start_point[0] + 1, "use constructor injection")
        if kind in ("class_declaration", "record_declaration", "interface_declaration", "enum_declaration"):
            length = node.end_point[0] - node.start_point[0] + 1
            if length > args.max_class_lines:
                add("class-too-long", path, node.start_point[0] + 1, f"{length} lines")
            if "public" in mods:
                name_node = node.child_by_field_name("name")
                name = name_node.text.decode() if name_node is not None else "?"
                doc = previous_javadoc(node)
                if doc is None:
                    add("missing-javadoc", path, node.start_point[0] + 1, f"type {name}")
                if kind == "class_declaration" and re.search(r"(Request|Response|Dto|DTO)$", name):
                    add("dto-not-record", path, node.start_point[0] + 1, name)
                if kind == "record_declaration" and doc is not None:
                    params = node.child_by_field_name("parameters")
                    if params is not None:
                        for child in params.children:
                            if child.type != "formal_parameter":
                                continue
                            component = child.child_by_field_name("name")
                            if component is None:
                                continue
                            component_name = component.text.decode()
                            if f"@param {component_name}" not in doc:
                                add(
                                    "missing-record-param",
                                    path,
                                    child.start_point[0] + 1,
                                    f"{name}.{component_name}",
                                )
        if kind in ("method_declaration", "constructor_declaration"):
            name_node = node.child_by_field_name("name")
            name = name_node.text.decode() if name_node is not None else "?"
            length = node.end_point[0] - node.start_point[0] + 1
            if length > args.max_method_lines:
                add("method-too-long", path, node.start_point[0] + 1, f"{name}: {length} lines")
            params = node.child_by_field_name("parameters")
            count = 0
            if params is not None:
                count = len([c for c in params.children if c.type in ("formal_parameter", "spread_parameter")])
            if count > args.max_params and kind == "method_declaration":
                add("too-many-params", path, node.start_point[0] + 1, f"{name}: {count} params")
            if "public" in mods and kind == "method_declaration" and b"@Override" not in node.text[:200]:
                if previous_javadoc(node) is None:
                    add("missing-javadoc", path, node.start_point[0] + 1, f"method {name}")
            body = node.child_by_field_name("body")
            if body is not None and nesting_depth(body) > 2:
                add("deep-nesting", path, node.start_point[0] + 1, f"{name}: nesting > 2")
        if kind == "object_creation_expression" and node.text.startswith(b"new RuntimeException("):
            add("generic-runtime-exception", path, node.start_point[0] + 1, "use a domain exception")
        if kind == "return_statement" and node.text.strip() == b"return null;":
            add("return-null", path, node.start_point[0] + 1, "use Optional, an empty collection, or an exception")

total = sum(len(v) for v in found.values())
print(f"java-spec audit: {len(src_files)} Java files, {total} violation(s) in {len(found)} rule(s)")
for rule in sorted(found, key=lambda item: -len(found[item])):
    print(f"\n[{rule}] {len(found[rule])}")
    for line in found[rule][:15]:
        print("  ", line)
    if len(found[rule]) > 15:
        print(f"   ... +{len(found[rule]) - 15} more")
sys.exit(1 if total else 0)
