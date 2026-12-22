"""
Ruby converter helper
"""

import json
from typing import Dict

from atom_tools.lib.slices import AtomSlice
from atom_tools.lib.ruby_semantics import code_to_routes, endpoints_to_routes
from atom_tools.lib.utils import extract_params


def _dedupe(items: list) -> list:
    """
    Drop duplicate and empty dicts, keeping the order they were produced in.

    This used to round-trip through a ``set`` of JSON strings. Python hashes
    strings with a per-process random seed, so the resulting order changed on
    every run and the same slice converted to a different document each time --
    four distinct digests in five runs, which makes the output impossible to
    diff in CI. Order here is the order atom emitted the usages in, which is
    both stable and meaningful.

    Empty dicts are dropped rather than deduplicated: they came from wrapping a
    missing ``existing_method`` and are a placeholder, not a usage.
    """
    seen, unique = set(), []
    for item in items:
        if not item:
            continue
        key = json.dumps(item, sort_keys=True)
        if key not in seen:
            seen.add(key)
            unique.append(item)
    return unique


def convert(usages: AtomSlice):
    result: Dict[str, Dict] = {}
    object_slices = usages.content.get("objectSlices", {})
    i = 0
    for oslice in object_slices:
        # Nested lambdas lack prefixes
        if oslice.get("fullName").count("<lambda>") >= 3:
            continue
        file_name = oslice.get("fileName", "")
        if "step_definitions" in file_name:
            continue
        line_nums = set()
        if oslice.get("lineNumber"):
            line_nums.add(oslice.get("lineNumber"))
        for usage in oslice.get("usages", []):
            target_obj = usage.get("targetObj", {})
            if target_obj.get("typeFullName", "") == "HttpEndpoint":
                if target_obj.get("name"):
                    routes = endpoints_to_routes(
                        target_obj.get("name"), target_obj.get("resolvedMethod")
                    )
            else:
                routes = code_to_routes(target_obj.get("name"))
            if routes:
                if usage.get("lineNumber"):
                    line_nums.add(usage.get("lineNumber"))
                for route in routes:
                    i = i + 1
                    params = extract_params(route.url_pattern)
                    amethod = {
                        "operationId": (
                            f"{oslice.get('fullName')}"
                            if oslice.get("fullName")
                            else oslice.get("fileName")
                        )
                        + f"-{route.method}-{str(i)}",
                        "x-atom-usages": {"call": {file_name: sorted(line_nums)}},
                        "responses": {"200": {"description": ""}},
                    }
                    # Support for servers per method
                    if route.servers:
                        amethod["servers"] = [{"url": s} for s in route.servers]
                    if params:
                        amethod["parameters"] = params
                    if not result.get(route.url_pattern):
                        result[route.url_pattern] = {route.method.lower(): amethod}
                    else:
                        existing_method = result[route.url_pattern].get(route.method.lower(), {})
                        existing_servers: list[dict[str, str]] = existing_method.get("servers", [])
                        existing_usages = existing_method.get("x-atom-usages", {})
                        if not isinstance(existing_usages, list):
                            existing_usages = [existing_usages]
                        new_servers: list[dict[str, str]] = amethod.get("servers", [])
                        new_usages = amethod.get("x-atom-usages", {})
                        combined_servers = _dedupe(existing_servers + new_servers)
                        if new_usages:
                            existing_usages.append(new_usages)
                        if combined_servers:
                            amethod["servers"] = combined_servers
                        usages = _dedupe(existing_usages)
                        if usages:
                            amethod["x-atom-usages"] = usages
                        result[route.url_pattern].update({route.method.lower(): amethod})
    return result
