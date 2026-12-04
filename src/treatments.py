"""Read strawberry treatment records through the Supabase Data API."""

import base64
import json
import os
from functools import lru_cache

from httpx import HTTPError
from postgrest.exceptions import APIError
from supabase import ClientOptions, create_client

# Probe classes are numeric IDs. These labels were checked against diseases.code_number.
MODEL_LABELS = {
    1: "fusarium_wilt",
    2: "macrophomina_crown_rot",
    3: "gray_mold",
    4: "powdery_mildew",
    5: "phytophthora_crown_rot",
    6: "verticillium_wilt",
    7: "anthracnose_leaf_spot",
    8: "angular_leaf_spot",
    9: "common_leaf_spot",
    10: "gnomonia_leaf_blotch",
    11: "leaf_scorch",
    12: "neopestalotiopsis_leaf_spot",
    13: "rhizopus_fruit_rot",
    14: "foliar_nematode",
    15: "northern_root_knot_nematode",
}
DISEASE_CODES = {label: code for code, label in MODEL_LABELS.items()}

TREATMENT_FIELDS = (
    "code_number,model_label,name_en,name_zh,pathogen,category,symptoms,"
    "treatments:disease_treatments!disease_treatments_disease_id_fkey("
    "id,role,application_rate,application_method,notes,verification_status,"
    "source_document,source_url,local_registration_status,"
    "product:products!disease_treatments_product_id_fkey("
    "id,name,manufacturer,active_ingredient,image_url,tds_pdf_url,label_pdf_url,notes))"
)


class TreatmentDatabaseError(RuntimeError):
    pass


def _is_public_key(key):
    if key.startswith("sb_publishable_"):
        return True
    try:
        parts = key.split(".")
        if len(parts) != 3:
            return False
        payload = parts[1]
        claims = json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))
        return isinstance(claims, dict) and claims.get("role") == "anon"
    except ValueError:
        return False


@lru_cache(maxsize=1)
def _client():
    url = os.environ.get("SUPABASE_URL", "").strip()
    key = os.environ.get("SUPABASE_KEY", "").strip()
    if not url or not _is_public_key(key):
        raise TreatmentDatabaseError("Configure SUPABASE_URL and a publishable or anon SUPABASE_KEY.")
    try:
        return create_client(
            url, key, options=ClientOptions(
                auto_refresh_token=False, persist_session=False, postgrest_client_timeout=10,
            ),
        )
    except Exception as exc:
        raise TreatmentDatabaseError("Could not initialize the treatment database client.") from exc


def lookup_treatments(predictions):
    """Fetch all requested diseases in one query and preserve prediction order."""
    labels = [p.model_label for p in predictions if p.model_label in DISEASE_CODES]
    try:
        rows = (
            _client().table("diseases").select(TREATMENT_FIELDS)
            .in_("model_label", labels).execute().data
        ) if labels else []
    except (APIError, HTTPError) as exc:
        raise TreatmentDatabaseError("Could not read treatment records from Supabase.") from exc

    diseases = {
        row["model_label"]: row for row in rows
        if DISEASE_CODES.get(row["model_label"]) == row["code_number"]
    }
    results = []
    for rank, prediction in enumerate(predictions, 1):
        row = diseases.get(prediction.model_label)
        treatments = row["treatments"] if row else []
        issues = []
        if row is None:
            issues.append("disease_not_found")
        elif not treatments or any(t["product"] is None for t in treatments):
            issues.append("product_not_found")
        disease = {key: value for key, value in row.items() if key != "treatments"} if row else None
        results.append({
            "rank": rank,
            "model_label": prediction.model_label,
            "probability": prediction.probability,
            "disease": disease,
            "treatments": sorted(treatments, key=lambda treatment: treatment["id"]),
            "issues": issues,
        })
    return results
