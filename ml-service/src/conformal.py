"""Price range from calibration numbers. Cheap cars use a variable width, others a width per price band."""
import numpy as np

from . import config as C


def price_range(mid_log, sigma_of_car, cal):
    """mid_log = model output (log1p PKR). sigma_of_car() = expected size of the error for this car.
    Returns (low, high) in PKR."""
    mid = np.expm1(mid_log)
    if mid < C.CHEAP_LIMIT:
        half = cal["scaled"] * max(sigma_of_car(), 0.02)
    else:
        half = cal["banded"][int(np.digitize(mid, cal["edges"][1:-1]))]
    return float(np.expm1(mid_log - half)), float(np.expm1(mid_log + half))
