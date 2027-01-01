import logging
import re
from typing import Any, Dict, List, Optional, Tuple
from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

from config import settings
from src.utils import catalog_model

logger = logging.getLogger("schema_inspector")

ANCHOR_POSITIONS: Dict[str, Dict[str, int]] = {
    "medal": {"x": 0, "y": 0},
    "soldier_medal": {"x": 400, "y": 0},
    "military_service": {"x": 800, "y": 0},
    "military_unit": {"x": 1200, "y": 0},
    "soldier": {"x": 0, "y": 380},
    "equipment_assignment": {"x": 400, "y": 380},
    "equipment": {"x": 800, "y": 380},
    "equipment_audit": {"x": 1200, "y": 380},
    "battle": {"x": 0, "y": 820},
    "battle_military_unit": {"x": 400, "y": 820},
    "battle_enemy_unit": {"x": 800, "y": 820},
    "enemy_unit": {"x": 1200, "y": 820},
}

DEFAULT_TABLE_DESCRIPTIONS: Dict[str, str] = {
    "soldier": "сведения о военнослужащих",
    "soldier_medal": "награждение солдат",
    "medal": "награды",
    "military_service": "служба солдат в подразделениях",
    "military_unit": "военные подразделения",
    "equipment": "военное снаряжение",
    "equipment_audit": "журнал аудита поступления снаряжения (Миссия 5.4, таблица уже создана)",
    "equipment_assignment": "выдача оборудования солдатам",
    "battle": "бои и сражения",
    "battle_military_unit": "участие подразделений в битвах",
    "battle_enemy_unit": "участие вражеских подразделений в битвах",
    "enemy_unit": "вражеские подразделения",
}

SANDBOX_TABLE_DESCRIPTIONS: Dict[str, str] = {
    "podpolye.depots": "склады подполья",
    "podpolye.sectors": "секторы города",
    "podpolye.movements": "движение грузов по складам",
    "podpolye.safehouses": "явочные квартиры",
    "podpolye.watch": "наблюдение за складами",
    "podpolye.radiograms": "радиограммы",
}

DEFAULT_COLUMN_DESCRIPTIONS: Dict[str, Dict[str, str]] = {
    "soldier": {
        "id": "уникальный идентификатор",
        "full_name": "полное имя",
        "birth_year": "год рождения",
        "gender": "пол",
        "rank": "воинское звание",
        "specialty": "воинская специальность или должность",
        "branch": "род войск",
        "enlistment_city": "город призыва",
        "enlistment_date": "дата зачисления на службу",
        "status": "текущий статус солдата",
    },
    "soldier_medal": {
        "award_date": "дата награждения",
        "soldier_id": "ссылка на солдата",
        "medal_id": "ссылка на медаль",
    },
    "medal": {
        "id": "уникальный идентификатор",
        "medal_name": "название",
        "establishment_date": "дата учреждения",
        "award_criteria": "критерии награждения",
    },
    "military_service": {
        "id": "уникальный идентификатор",
        "soldier_id": "ссылка на солдата",
        "unit_id": "ссылка на подразделение",
        "start_date": "дата начала службы",
        "end_date": "дата конца службы",
    },
    "military_unit": {
        "id": "уникальный идентификатор",
        "unit_name": "название",
        "unit_type": "тип подразделения",
        "location": "местоположение",
        "formation_date": "дата формирования",
        "combat_efficiency": "боеспособность",
    },
    "equipment": {
        "id": "уникальный идентификатор",
        "unit_id": "ссылка на подразделение",
        "equipment_type": "тип оборудования",
        "item_name": "название предмета",
        "quantity": "количество",
        "last_replenishment": "дата последнего пополнения",
    },
    "equipment_audit": {
        "id": "уникальный идентификатор (SERIAL PRIMARY KEY)",
        "item_name": "название снаряжения (VARCHAR NOT NULL)",
        "added_at": "дата добавления (DATE DEFAULT CURRENT_DATE)",
    },
    "equipment_assignment": {
        "id": "уникальный идентификатор",
        "soldier_id": "ссылка на солдата",
        "equipment_id": "ссылка на оборудование",
        "issue_date": "дата выдачи",
        "quantity": "количество",
    },
    "battle": {
        "id": "уникальный идентификатор",
        "battle_name": "название битвы",
        "start_date": "дата начала битвы",
        "end_date": "дата окончания битвы",
        "location": "место проведения",
        "result": "итог битвы",
        "outcome": "исход сражения (победа СССР, поражение СССР, тактическая ничья)",
        "importance_level": "уровень важности",
    },
    "battle_military_unit": {
        "battle_id": "ссылка на битву",
        "unit_id": "ссылка на советское подразделение",
    },
    "battle_enemy_unit": {
        "battle_id": "ссылка на битву",
        "enemy_unit_id": "ссылка на вражеское подразделение",
    },
    "enemy_unit": {
        "id": "уникальный идентификатор",
        "unit_name": "название",
        "unit_type": "тип подразделения",
        "commander": "имя командира",
        "location": "местоположение",
        "formation_date": "дата формирования",
        "destruction_date": "дата уничтожения",
    },
}

DEFAULT_ALLOWED_VALUES: Dict[Tuple[str, str], List[str]] = {
    ("soldier", "gender"): ["мужской", "женский"],
    ("soldier", "status"): ["жив", "убит", "пропал без вести", "ранен"],
    ("military_unit", "unit_type"): [
        "авиация",
        "инженерные войска",
        "лыжные войска",
        "медицинская",
        "морская пехота",
        "общевойсковая",
        "пехота",
        "противник",
        "реактивная артиллерия",
        "резерв",
        "связисты",
        "спецназ",
        "танковые войска",
    ],
    ("equipment", "equipment_type"): [
        "авиабомбы",
        "артиллерия",
        "боеприпасы",
        "инженерное",
        "медицина",
        "миномёты",
        "оружие",
        "противотанковые",
        "реактивные снаряды",
        "самолёты",
        "связь",
        "танки",
    ],
    ("battle", "importance_level"): ["стратегическая", "фронтовая", "тактическая"],
    ("enemy_unit", "unit_type"): [
        "танковая",
        "пехотная",
        "авиационная",
        "СС",
        "артиллерийская",
        "резервная",
    ],
}

TYPE_MAP: Dict[str, str] = {
    "int8": "bigint",
    "int4": "integer",
    "int2": "smallint",
    "varchar": "varchar",
    "character varying": "varchar",
    "char": "char",
    "character": "char",
    "text": "text",
    "date": "date",
    "numeric": "numeric",
    "bool": "boolean",
    "boolean": "boolean",
    "timestamp": "timestamp",
    "timestamptz": "timestamptz",
}

_OBJTYPE_LABELS: Dict[str, str] = {
    "r": "TABLES",
    "S": "SEQUENCES",
    "f": "FUNCTIONS",
    "T": "TYPES",
    "n": "SCHEMAS",
}

_ANY_ARRAY_RE = re.compile(r"=\s*ANY\s*\(\s*ARRAY\[(.*?)\]", re.IGNORECASE | re.DOTALL)
_IN_LIST_RE = re.compile(r"(?<!NOT\s)\bIN\s*\(([^)]*)\)", re.IGNORECASE | re.DOTALL)
_QUOTED_LITERAL_RE = re.compile(r"'((?:[^']|'')*)'")

IGNORED_TABLES = {"schema_migrations", "equipment_audit"}


def _parse_check_allowed_values(constraint_def: str) -> Optional[List[str]]:
    if not constraint_def:
        return None
    match = _ANY_ARRAY_RE.search(constraint_def)
    if not match:
        match = _IN_LIST_RE.search(constraint_def)
    if not match:
        return None
    values = [lit.replace("''", "'") for lit in _QUOTED_LITERAL_RE.findall(match.group(1))]
    return values or None


def _build_edge(
    src_tbl: str,
    src_col: str,
    tgt_tbl: str,
    tgt_col: str,
    positions: Dict[str, Dict[str, int]],
) -> Dict[str, str]:
    src_pos = positions.get(src_tbl, {"x": 0, "y": 0})
    tgt_pos = positions.get(tgt_tbl, {"x": 0, "y": 0})
    if src_pos["x"] > tgt_pos["x"] + 40:
        source_handle = f"source-left:{src_col}"
        target_handle = f"target-right:{tgt_col}"
    else:
        source_handle = f"source:{src_col}"
        target_handle = f"target:{tgt_col}"
    return {
        "id": f"{src_tbl}-{tgt_tbl}_{src_col}_{tgt_col}",
        "source": src_tbl,
        "target": tgt_tbl,
        "sourceHandle": source_handle,
        "targetHandle": target_handle,
    }


def _format_literal(value: Any) -> str:
    if value is None:
        return "NULL"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, str):
        escaped = value.replace("'", "''")
        return f"'{escaped}'"
    return str(value)


def _format_expr(expr: Any) -> Optional[str]:
    if expr is None:
        return None
    kind = getattr(expr, "kind", None)
    if kind == "lit":
        return _format_literal(expr.value)
    if kind == "col":
        return expr.name
    if kind == "cmp":
        return f"{_format_expr(expr.left)} {expr.op} {_format_expr(expr.right)}"
    if kind == "and":
        return " AND ".join(_format_expr(p) or "" for p in expr.parts)
    if kind == "or":
        return " OR ".join(f"({_format_expr(p)})" for p in expr.parts)
    if kind == "not":
        return f"NOT ({_format_expr(expr.part)})"
    if kind == "isnull":
        op = "IS NOT NULL" if expr.negated else "IS NULL"
        return f"{_format_expr(expr.left)} {op}"
    if kind == "in":
        op = "NOT IN" if expr.negated else "IN"
        vals = ", ".join(_format_expr(v) or "" for v in expr.values)
        return f"{_format_expr(expr.left)} {op} ({vals})"
    if kind == "between":
        op = "NOT BETWEEN" if expr.negated else "BETWEEN"
        return f"{_format_expr(expr.left)} {op} {_format_expr(expr.low)} AND {_format_expr(expr.high)}"
    if kind == "func":
        args = ", ".join(_format_expr(a) or "" for a in expr.args)
        return f"{expr.name}({args})"
    return str(expr)


def _extract_check_allowed_values_from_expr(expr: Any, col_name: str) -> Optional[List[str]]:
    if expr is None:
        return None
    kind = getattr(expr, "kind", None)
    if kind == "in" and not expr.negated:
        left = expr.left
        if getattr(left, "kind", None) == "col" and left.name == col_name:
            vals = [
                str(v.value)
                for v in expr.values
                if getattr(v, "kind", None) == "lit" and v.value is not None
            ]
            return vals or None
    if kind == "and":
        for part in expr.parts:
            found = _extract_check_allowed_values_from_expr(part, col_name)
            if found:
                return found
    return None


def _build_sandbox_access(model: catalog_model.Model) -> Dict[str, Any]:
    roles = [
        {
            "name": name,
            "login": bool(info.get("login", False)),
            "can_create_role": bool(info.get("createrole", False)),
        }
        for name, info in sorted(model.roles.items())
    ]

    memberships = []
    for member, parent_roles in sorted(model.memberships.items()):
        for role in sorted(parent_roles):
            memberships.append(
                {
                    "member": member,
                    "role": role,
                    "admin_option": (member, role) in model.admin_options,
                }
            )

    schema_grants = []
    table_grants = []
    for (grantee, kind, obj), priv_map in sorted(model.grants.items()):
        privs = sorted(priv_map.keys())
        if kind == "schema":
            schema_grants.append(
                {
                    "schema": obj,
                    "grantee": grantee,
                    "privileges": privs,
                }
            )
        elif kind == "table":
            table_grants.append(
                {
                    "table": obj,
                    "grantee": grantee,
                    "privileges": privs,
                    "grantable": sorted(p for p, opt in priv_map.items() if opt),
                }
            )

    column_grants = []
    for (grantee, table), col_map in sorted(model.column_grants.items()):
        for col_name, priv_map in sorted(col_map.items()):
            for priv in sorted(priv_map.keys()):
                column_grants.append(
                    {
                        "table": table,
                        "column": col_name,
                        "grantee": grantee,
                        "privilege": priv,
                    }
                )

    default_privs = []
    for entry in model.default_privs:
        obj_label = _OBJTYPE_LABELS.get(entry.get("objtype", ""), entry.get("objtype", ""))
        for priv in sorted(entry.get("privs", [])):
            default_privs.append(
                {
                    "schema": entry.get("schema") or "",
                    "for_role": entry.get("for_role") or "",
                    "object_type": obj_label,
                    "grantee": entry.get("grantee") or "",
                    "privilege": priv,
                }
            )

    policies = []
    for _, policy in sorted(model.policies.items()):
        policies.append(
            {
                "table": policy["table"],
                "name": policy["name"],
                "command": policy["cmd"],
                "roles": list(policy.get("roles", [])),
                "using": _format_expr(policy.get("using")),
                "with_check": _format_expr(policy.get("with_check")),
            }
        )

    return {
        "roles": roles,
        "memberships": memberships,
        "schema_grants": schema_grants,
        "table_grants": table_grants,
        "column_grants": column_grants,
        "default_privs": default_privs,
        "policies": policies,
    }


def _build_sandbox_schema(
    mission_id: int,
    setup_statements: Optional[List[str]] = None,
) -> Dict[str, Any]:
    model = catalog_model.Model("quest_sandbox")
    for stmt in setup_statements or []:
        if not stmt or not stmt.strip():
            continue
        try:
            model.execute(stmt)
        except catalog_model.ModelError as exc:
            logger.warning("Skipping sandbox setup statement in schema view: %s", exc)

    nodes: List[Dict[str, Any]] = []
    positions: Dict[str, Dict[str, int]] = {}
    node_ids: set[str] = set()
    idx = 0

    for qname, table in sorted(model.tables.items()):
        pos = {"x": (idx % 3) * 400, "y": (idx // 3) * 380}
        idx += 1
        positions[qname] = pos
        node_ids.add(qname)

        pk_cols = set(table.pk)
        fk_cols = {col for fk in table.fks for col in fk.get("columns", [])}
        desc = SANDBOX_TABLE_DESCRIPTIONS.get(qname, f"таблица {qname}")
        if table.rls_enabled and table.rls_forced:
            desc = f"{desc} (RLS включён, FORCE)"
        elif table.rls_enabled:
            desc = f"{desc} (RLS включён)"

        columns = []
        for col in table.columns:
            base_type = TYPE_MAP.get(col.type, col.type)
            col_type = f"{base_type}({col.length})" if col.length is not None else base_type
            allowed = None
            for check_expr in table.checks:
                allowed = _extract_check_allowed_values_from_expr(check_expr, col.name)
                if allowed:
                    break
            col_entry: Dict[str, Any] = {
                "title": col.name,
                "type": col_type,
                "is_pk": col.name in pk_cols,
                "is_fk": col.name in fk_cols,
                "is_nullable": not col.not_null,
                "default_value": col.default_text if (col.has_default and col.default_text) else None,
            }
            if allowed:
                col_entry["allowed_values"] = allowed
            columns.append(col_entry)

        nodes.append(
            {
                "id": qname,
                "position": pos,
                "type": "databaseSchema",
                "data": {
                    "label": qname,
                    "description": desc,
                    "columns": columns,
                },
            }
        )

    for vname, view in sorted(model.views.items()):
        pos = {"x": (idx % 3) * 400, "y": (idx // 3) * 380}
        idx += 1
        positions[vname] = pos
        node_ids.add(vname)
        nodes.append(
            {
                "id": vname,
                "position": pos,
                "type": "databaseSchema",
                "data": {
                    "label": vname,
                    "description": f"представление {vname}",
                    "columns": [
                        {"title": col_name, "type": "view"}
                        for col_name in view.get("columns", [])
                    ],
                },
            }
        )

    edges: List[Dict[str, str]] = []
    for qname, table in sorted(model.tables.items()):
        for fk in table.fks:
            ref_table = fk.get("ref_table")
            if ref_table not in node_ids:
                continue
            for src_col, tgt_col in zip(fk.get("columns", []), fk.get("ref_columns", [])):
                edges.append(_build_edge(qname, src_col, ref_table, tgt_col, positions))

    result: Dict[str, Any] = {
        "nodes": nodes,
        "edges": edges,
    }
    if mission_id == 4:
        result["sandbox_access"] = _build_sandbox_access(model)
    return result


class SchemaInspector:
    def __init__(self, db_url: Optional[str] = None):
        self.db_url = db_url or settings.GAME_DATABASE_URL
        self._engine = None
        self._cache: Dict[
            tuple[Optional[int], Optional[int], bool, tuple[str, ...]],
            Dict[str, Any],
        ] = {}

    def _get_engine(self):
        if not self._engine:
            self._engine = create_async_engine(self.db_url, pool_pre_ping=True)
        return self._engine

    async def get_schema(
        self,
        refresh: bool = False,
        include_audit: bool = False,
        mission_id: Optional[int] = None,
        task_id: Optional[int] = None,
        setup_statements: Optional[List[str]] = None,
    ) -> Dict[str, Any]:
        show_audit = bool(include_audit or mission_id == 5)
        setup_key = (
            tuple(setup_statements)
            if mission_id in (3, 4) and setup_statements is not None
            else ()
        )
        cache_key = (mission_id, task_id, show_audit, setup_key)
        if refresh:
            self._cache.clear()
        elif cache_key in self._cache:
            return self._cache[cache_key]

        if mission_id in (3, 4):
            result = _build_sandbox_schema(mission_id, setup_statements)
            self._cache[cache_key] = result
            return result

        ignored_tables = {"schema_migrations"} if show_audit else IGNORED_TABLES

        engine = self._get_engine()
        async with engine.connect() as conn:
            columns_query = text("""
                SELECT
                    c.relname AS table_name,
                    a.attname AS column_name,
                    t.typname AS data_type,
                    a.attnum AS ordinal_position,
                    a.attnotnull AS not_null,
                    pg_catalog.pg_get_expr(d.adbin, d.adrelid) AS default_value,
                    pgd.description AS column_description,
                    ptd.description AS table_description
                FROM pg_catalog.pg_class c
                JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
                JOIN pg_catalog.pg_attribute a ON a.attrelid = c.oid
                JOIN pg_catalog.pg_type t ON t.oid = a.atttypid
                LEFT JOIN pg_catalog.pg_attrdef d ON d.adrelid = c.oid AND d.adnum = a.attnum
                LEFT JOIN pg_catalog.pg_description pgd ON pgd.objoid = c.oid AND pgd.objsubid = a.attnum
                LEFT JOIN pg_catalog.pg_description ptd ON ptd.objoid = c.oid AND ptd.objsubid = 0
                WHERE n.nspname = 'public'
                  AND c.relkind = 'r'
                  AND a.attnum > 0
                  AND NOT a.attisdropped
                ORDER BY c.relname, a.attnum;
            """)
            col_results = await conn.execute(columns_query)
            col_rows = col_results.fetchall()

            pk_query = text("""
                SELECT
                    c.relname AS table_name,
                    a.attname AS column_name
                FROM pg_catalog.pg_constraint con
                JOIN pg_catalog.pg_class c ON c.oid = con.conrelid
                JOIN pg_catalog.pg_attribute a ON a.attrelid = con.conrelid AND a.attnum = ANY(con.conkey)
                WHERE con.contype = 'p' AND con.connamespace = 'public'::regnamespace;
            """)
            pk_rows = (await conn.execute(pk_query)).fetchall()

            fk_query = text("""
                SELECT
                    conrelid::regclass::text AS source_table,
                    a_src.attname AS source_column,
                    confrelid::regclass::text AS target_table,
                    a_tgt.attname AS target_column
                FROM pg_catalog.pg_constraint c
                JOIN pg_catalog.pg_attribute a_src ON a_src.attrelid = c.conrelid AND a_src.attnum = c.conkey[1]
                JOIN pg_catalog.pg_attribute a_tgt ON a_tgt.attrelid = c.confrelid AND a_tgt.attnum = c.confkey[1]
                WHERE c.contype = 'f' AND c.connamespace = 'public'::regnamespace;
            """)
            fk_rows = (await conn.execute(fk_query)).fetchall()

            check_query = text("""
                SELECT
                    c.relname AS table_name,
                    a.attname AS column_name,
                    pg_catalog.pg_get_constraintdef(con.oid) AS constraint_def
                FROM pg_catalog.pg_constraint con
                JOIN pg_catalog.pg_class c ON c.oid = con.conrelid
                JOIN pg_catalog.pg_attribute a ON a.attrelid = con.conrelid AND a.attnum = ANY(con.conkey)
                WHERE con.contype = 'c'
                  AND con.connamespace = 'public'::regnamespace
                  AND array_length(con.conkey, 1) = 1;
            """)
            check_rows = (await conn.execute(check_query)).fetchall()

        pk_cols: set[Tuple[str, str]] = {(r.table_name, r.column_name) for r in pk_rows}
        fk_cols: set[Tuple[str, str]] = {
            (r.source_table.replace('"', "").replace("public.", ""), r.source_column)
            for r in fk_rows
        }
        allowed_values_map: Dict[Tuple[str, str], List[str]] = {}
        for r in check_rows:
            parsed = _parse_check_allowed_values(r.constraint_def)
            if parsed:
                allowed_values_map[(r.table_name, r.column_name)] = parsed

        tables_dict: Dict[str, Dict[str, Any]] = {}
        for row in col_rows:
            table_name = row.table_name
            if table_name in ignored_tables:
                continue

            if table_name not in tables_dict:
                table_desc = (
                    row.table_description
                    or DEFAULT_TABLE_DESCRIPTIONS.get(table_name)
                    or f"таблица {table_name}"
                )
                tables_dict[table_name] = {
                    "label": table_name,
                    "description": table_desc,
                    "columns": [],
                }

            col_name = row.column_name
            col_type = TYPE_MAP.get(row.data_type, row.data_type)
            col_desc = (
                row.column_description
                or DEFAULT_COLUMN_DESCRIPTIONS.get(table_name, {}).get(col_name)
                or ""
            )
            allowed = allowed_values_map.get((table_name, col_name)) or DEFAULT_ALLOWED_VALUES.get(
                (table_name, col_name)
            )
            col_entry: Dict[str, Any] = {
                "title": col_name,
                "type": col_type,
                "is_pk": (table_name, col_name) in pk_cols,
                "is_fk": (table_name, col_name) in fk_cols,
                "is_nullable": not bool(row.not_null),
                "default_value": row.default_value,
            }
            if col_desc:
                col_entry["description"] = col_desc
            if allowed:
                col_entry["allowed_values"] = list(allowed)

            tables_dict[table_name]["columns"].append(col_entry)

        # Build nodes
        nodes = []
        positions: Dict[str, Dict[str, int]] = {}
        unknown_counter = 0
        for table_name, table_info in tables_dict.items():
            if table_name in ANCHOR_POSITIONS:
                position = ANCHOR_POSITIONS[table_name]
            else:
                position = {
                    "x": 1600 + (unknown_counter % 3) * 400,
                    "y": (unknown_counter // 3) * 380,
                }
                unknown_counter += 1
            positions[table_name] = position

            nodes.append({
                "id": table_name,
                "position": position,
                "type": "databaseSchema",
                "data": table_info,
            })

        # Build edges with facing handles based on node x-coordinates
        edges = []
        for r in fk_rows:
            src_tbl = r.source_table.replace('"', '').replace('public.', '')
            src_col = r.source_column
            tgt_tbl = r.target_table.replace('"', '').replace('public.', '')
            tgt_col = r.target_column

            if src_tbl in ignored_tables or tgt_tbl in ignored_tables:
                continue
            if src_tbl not in tables_dict or tgt_tbl not in tables_dict:
                continue

            edges.append(_build_edge(src_tbl, src_col, tgt_tbl, tgt_col, positions))

        result = {
            "nodes": nodes,
            "edges": edges,
        }
        self._cache[cache_key] = result
        return result


schema_inspector = SchemaInspector()
