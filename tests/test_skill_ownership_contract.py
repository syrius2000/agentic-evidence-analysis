import inspect
import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SKILL_ROOT = ROOT / ".agents" / "skills"
EXPECTED_SKILLS = {
    "comparative-design-analysis",
    "evidence-decision-review",
    "questionnaire-batch-analysis",
    "sas-proc-freq",
    "sas-proc-means",
    "vcd-bayesian-evidence-analysis",
    "vcd-categorical-analysis",
    "vcd-categorical-reporting",
    "vcd-pass0-consultation",
}
FORBIDDEN_OWNERSHIP_PHRASES = {
    "サテライト",
    "ここでは統合DB構築・Query作成支援",
}


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def frontmatter_description(skill_file: Path) -> str:
    text = skill_file.read_text(encoding="utf-8")
    match = re.match(r"\A---\n(?P<frontmatter>.*?)\n---\n", text, re.DOTALL)
    assert match is not None, f"frontmatter not found: {skill_file}"

    description = re.search(
        r"^description:\s*[\"']?(?P<value>.*?)[\"']?\s*$",
        match.group("frontmatter"),
        re.MULTILINE,
    )
    assert description is not None, f"description not found: {skill_file}"
    return description.group("value")


def test_repository_guides_define_canonical_ownership_without_legacy_wording():
    readme = read("README.md")
    agents = read("AGENTS.md")
    assert "agentic-evidence-analysis" in readme
    for contract in ("schema", "品質契約", "正本"):
        assert contract in readme
    assert "Productivity-Skill" in readme
    assert "rwd-mysql-skill-toolkit" in readme
    # AGENTS.md は規則だけを持ち、内容の正本へ参照する。
    assert "正本" in agents
    for pointer in (
        "`README.md`",
        "`openspec/specs/`",
        "`docs/implementation/skill_responsibilities.md`",
        "`.agents/skills/*/SKILL.md`",
    ):
        assert pointer in agents
    for phrase in FORBIDDEN_OWNERSHIP_PHRASES:
        assert phrase not in readme
        assert phrase not in agents


def test_exactly_nine_canonical_skills_use_discovery_focused_descriptions():
    canonical_skill_dirs = sorted(
        path for path in SKILL_ROOT.iterdir()
        if path.is_dir() and path.name in EXPECTED_SKILLS
    )
    skill_slugs = {path.name for path in canonical_skill_dirs}
    skill_files = [path / "SKILL.md" for path in canonical_skill_dirs]

    assert skill_slugs == EXPECTED_SKILLS
    assert len(canonical_skill_dirs) == 9

    for skill_file in skill_files:
        assert skill_file.is_file(), f"Missing SKILL.md in {skill_file}"
        assert frontmatter_description(skill_file).startswith("Use when")


def test_installation_uses_agentic_canonical_repository():
    install_command = "npx skills add syrius2000/agentic-evidence-analysis"

    assert install_command in read("README.md")


def test_categorical_run_layout_documentation_matches_canonical_runtime():
    layout_contracts = {
        "README.md": "evidence_runs/vcd_categorical/",
        "AGENTS.md": "evidence_runs/<skill_slug>/",
        "openspec/specs/evidence-run-layout/spec.md": "`vcd-categorical-analysis` → `vcd_categorical`",
        ".agents/skills/vcd-categorical-analysis/SKILL.md": "evidence_runs/vcd_categorical/",
        ".agents/skills/vcd-categorical-analysis/references/interface.md": "evidence_runs/vcd_categorical/",
        ".agents/skills/vcd-categorical-reporting/SKILL.md": "evidence_runs/vcd_categorical_reporting/",
    }

    for path, layout_contract in layout_contracts.items():
        assert layout_contract in read(path)


def test_categorical_canonical_docs_forbid_legacy_runs_layout():
    categorical_docs = [
        SKILL_ROOT / "vcd-bayesian-evidence-analysis" / "SKILL.md",
        *sorted((SKILL_ROOT / "vcd-categorical-analysis").rglob("*.md")),
        *sorted((SKILL_ROOT / "vcd-categorical-reporting").rglob("*.md")),
    ]

    for path in categorical_docs:
        assert "runs/<id>" not in path.read_text(encoding="utf-8"), path


def test_pass0_examples_require_run_scoped_output_directory():
    out_dir_contract = "--out-dir evidence_runs/inspections/<project>/run_<id>/"

    for path in (
        "README.md",
        ".agents/skills/vcd-pass0-consultation/SKILL.md",
    ):
        text = read(path)
        assert ".agents/shared/inspect_data.R" in text
        assert out_dir_contract in text
        assert "inspection" in text.lower() or "検分" in text


def test_questionnaire_output_slug_schema_documents_path_safety():
    for path in (
        ".agents/skills/questionnaire-batch-analysis/SKILL.md",
        ".agents/skills/questionnaire-batch-analysis/references/config-schema.md",
    ):
        text = read(path)

        for contract in (
            "安全な単一slug成分",
            "1〜100文字",
            "ASCII",
            "先頭は英数字",
            "`[A-Za-z0-9._-]`",
            "末尾の `.`",
            "パス区切り",
            "case-insensitive",
            "CON",
            "COM1",
            "COM9",
            "LPT1",
            "LPT9",
            "拡張子付き",
            "CSV文字列をそのまま保持",
            "先頭ゼロを維持",
            "`output_slug` 以外",
            "`NA` は欠損",
            "`output_slug` の `NA` は文字列",
        ):
            assert contract in text


def test_categorical_resume_identity_is_documented():
    skill = read(".agents/skills/vcd-categorical-analysis/SKILL.md")
    interface = read(".agents/skills/vcd-categorical-analysis/references/interface.md")

    for text in (skill, interface):
        for contract in (
            "requested_run_id",
            "analysis_signature",
            "run_state",
            "atomic reservation",
            "`--data`",
        ):
            assert contract in text, contract

    # run_state の語彙は現行仕様（two-way-evidence-analysis）と同じものを interface.md に置く。
    assert "`active / completed / failed / sealed`" in read("openspec/specs/two-way-evidence-analysis/spec.md")
    for state in ("`active`", "`completed`", "`failed`", "`sealed`"):
        assert state in interface, state


def test_categorical_docs_forbid_retired_two_pass_flow():
    retired = (
        "profile_complete",
        "render_in_progress",
        "render_complete",
        "--profile",
        "--render",
        "data_profile",
        "render_config",
    )
    for skill in ("vcd-categorical-analysis", "vcd-categorical-reporting"):
        for path in sorted((SKILL_ROOT / skill).rglob("*.md")):
            text = path.read_text(encoding="utf-8")
            for term in retired:
                assert term not in text, f"{term} in {path}"
    # 正本仕様も、廃止した経路を条件に使わない。
    spec = read("openspec/specs/two-way-evidence-analysis/spec.md")
    for term in ("`--profile`", "`--render`"):
        assert term not in spec, f"{term} in two-way-evidence-analysis spec"


def test_pass0_applicability_boundary_matches_governance_matrix():
    pass0_text = read(".agents/skills/vcd-pass0-consultation/SKILL.md")
    agents_text = read("AGENTS.md")
    responsibilities_text = read("docs/implementation/skill_responsibilities.md")

    # AGENTS.md は適用範囲の表を持たず、各スキルと責務解説へ委ねる。
    assert "Pass 0を適用する範囲" in agents_text
    assert "`docs/implementation/skill_responsibilities.md`" in agents_text

    # Mandatory contracts
    for doc in (pass0_text, responsibilities_text):
        assert "vcd-categorical-analysis" in doc
        assert "vcd-bayesian-evidence-analysis" in doc
        assert "comparative-design-analysis" in doc

    # Recommended contracts
    for doc in (pass0_text, responsibilities_text):
        assert "vcd-categorical-reporting" in doc
        assert "questionnaire-batch-analysis" in doc

    # Not required contracts
    for doc in (pass0_text, responsibilities_text):
        assert "sas-proc-freq" in doc
        assert "sas-proc-means" in doc


def test_repository_skill_references_resolve_to_canonical_inventory():
    """Verify that all `.agents/skills/<slug>/SKILL.md` references in active documentation resolve to canonical skills."""
    pattern = re.compile(r"\.agents/skills/(?P<slug>[a-zA-Z0-9_-]+)/SKILL\.md")

    # Scan active guides and reference documentation
    active_paths = [
        ROOT / "README.md",
        ROOT / "AGENTS.md",
        *sorted((ROOT / "docs" / "design").glob("*.md")),
        *sorted((ROOT / "docs" / "implementation").glob("*.md")),
        *sorted((ROOT / ".agents" / "skills").glob("**/SKILL.md")),
    ]

    for path in active_paths:
        text = path.read_text(encoding="utf-8")
        for line in text.splitlines():
            for match in pattern.finditer(line):
                slug = match.group("slug")
                # Either slug is one of canonical 9 skills, or line explicitly marks it external
                is_canonical = slug in EXPECTED_SKILLS
                is_external = ("外部" in line) or ("external" in line.lower())
                is_auxiliary = slug == "blind-qa-cycle"
                assert is_canonical or is_external or is_auxiliary, (
                    f"Non-canonical skill reference found in {path}:\n"
                    f"  slug: {slug}\n"
                    f"  line: {line.strip()}"
                )


if __name__ == "__main__":
    current_module = sys.modules[__name__]
    tests = [
        f for name, f in inspect.getmembers(current_module, inspect.isfunction)
        if name.startswith("test_")
    ]
    failed = 0
    for test in tests:
        try:
            test()
            print(f"[PASS] {test.__name__}")
        except Exception as e:
            print(f"[FAIL] {test.__name__}: {e}")
            failed += 1
    if failed > 0:
        sys.exit(1)
    print(f"All {len(tests)} tests passed!")
