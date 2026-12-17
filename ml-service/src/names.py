"""Match the make/model a user typed to the names that exist in the training data.
Datasets often keep only the FIRST word of a model ("Wagon" for Wagon R, "Land" for Land Cruiser),
while users type "Wagon R" or "Corolla GLi". Without this, such cars would look unknown (LOW confidence)."""
from .features import norm_text


def build_index(model_counts):
    """{"toyota|corolla": 738, ...} -> {"toyota": {"corolla": 738}, ...}"""
    index = {}
    for key, n in model_counts.items():
        make, model = key.split("|", 1)
        index.setdefault(make, {})[model] = n
    return index


def _best_prefix(name, known):
    """Longest known name that `name` equals or starts with (whole words)."""
    hits = [k for k in known if name == k or name.startswith(k + " ")]
    return max(hits, key=len) if hits else None


def resolve_names(make, model, index):
    """Returns (make, model, matched). `matched` is False when we could not find the car in our data."""
    make_n, model_n = norm_text(make), norm_text(model)
    m = make_n if make_n in index else _best_prefix(make_n.replace("-", " "), list(index))
    if m is None:
        return make_n, model_n, False
    models = index[m]
    if model_n in models:
        return m, model_n, True
    hit = _best_prefix(model_n, list(models))
    if hit is None:  # user typed a shorter name than the data has: take the most common longer one
        longer = [k for k in models if k.startswith(model_n + " ")]
        hit = max(longer, key=lambda k: models[k]) if longer else None
    if hit is None:
        return m, model_n, False
    return m, hit, True
