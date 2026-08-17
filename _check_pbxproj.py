# 临时检查脚本:验证 project.pbxproj 括号配对与 UUID 引用一致性(检查后可删除)
import re

s = open("PoopTimer.xcodeproj/project.pbxproj", encoding="utf-8").read()

# 1) 括号配对
depth_p = depth_b = 0
in_str = in_comment = False
esc = False
i = 0
line = 1
problems = []
while i < len(s):
    c = s[i]
    if c == "\n":
        line += 1
    if in_comment:
        if s.startswith("*/", i):
            in_comment = False
            i += 2
            continue
        i += 1
        continue
    if in_str:
        if esc:
            esc = False
        elif c == "\\":
            esc = True
        elif c == '"':
            in_str = False
        i += 1
        continue
    if s.startswith("/*", i):
        in_comment = True
        i += 2
        continue
    if c == '"':
        in_str = True
    elif c == "(":
        depth_p += 1
    elif c == ")":
        depth_p -= 1
        if depth_p < 0:
            problems.append(f"unmatched ) at line {line}")
            break
    elif c == "{":
        depth_b += 1
    elif c == "}":
        depth_b -= 1
        if depth_b < 0:
            problems.append(f"unmatched }} at line {line}")
            break
    i += 1

if depth_p or depth_b or in_comment or in_str:
    problems.append(f"unbalanced: parens={depth_p} braces={depth_b} str={in_str} comment={in_comment}")
print("BALANCE:", "OK" if not problems else problems)

# 2) UUID 一致性:每个 PBXBuildFile 的 fileRef 必须存在,每个 group child 必须存在
refs = set(re.findall(r"^\t\t(BB[0-9A-F]{22}) /\*", s, re.M))
build_file_refs = re.findall(r"fileRef = (BB[0-9A-F]{22})", s)
missing = [r for r in build_file_refs if r not in refs]
print("FILE REFS:", len(refs), "BUILD FILES:", len(build_file_refs), "MISSING:", missing if missing else "none")

# 3) 所有对象 id 的唯一性
ids = re.findall(r"^\t\t(AA[0-9A-F]{22}|BB[0-9A-F]{22}|CC[0-9A-F]{22}) ", s, re.M)
dups = [x for x in set(ids) if ids.count(x) > 1]
print("IDS:", len(ids), "DUP:", dups if dups else "none")

# 4) rootObject / 关键段齐全
for key in ["PBXBuildFile section", "PBXFileReference section", "PBXGroup section",
            "PBXNativeTarget section", "PBXProject section", "PBXSourcesBuildPhase section",
            "XCBuildConfiguration section", "XCConfigurationList section", "rootObject"]:
    if key not in s:
        problems.append(f"missing section: {key}")
print("SECTIONS:", "OK" if "missing section" not in " ".join(problems) else problems)
