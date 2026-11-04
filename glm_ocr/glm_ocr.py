"""
GLM-OCR demo reader (dummy, for showcasing only).

  POST /ai/ocr-demo/glm -> a fixed, fictional OCR result in the shape a GLM-OCR reader would return

No model is installed or called: the picture (if any) is ignored and the same canned text comes back
every time, marked demo=true. It is a separate endpoint and is never mixed into /ai/prescription, so
it cannot reach a real reading or the user's schedule. The doctor, patient and medicines are made up.
"""

from __future__ import annotations

from typing import Literal

from fastapi import APIRouter
from pydantic import BaseModel, Field

DEMO_MODEL = "GLM-OCR (demo: canned output, no model was run)"

DEMO_LINES = [
    "Dr. A. Example, MBBS (fictional)",
    "Sample Clinic, Demo Road",
    "Date: 01/01/2026",
    "Patient: Demo Patient",
    "Rx",
    "1. Tab Examplocin 500 mg  1-0-1 x 5d pc",
    "2. Syp Samplex 5 ml  0-0-1 x 3d",
    "Advice: sample text only",
]

router = APIRouter(prefix="/ai/ocr-demo", tags=["demo"])


class GlmDemoRequest(BaseModel):
    image_base64: str = Field(default="", max_length=14_000_000)  # accepted and ignored
    mime_type: Literal["image/jpeg", "image/png", "image/webp"] = "image/jpeg"


class GlmDemoLine(BaseModel):
    text: str
    confidence: float


class GlmDemoResponse(BaseModel):
    demo: bool
    model: str
    notice: str
    transcript: str
    lines: list[GlmDemoLine]


def demo_result() -> GlmDemoResponse:
    return GlmDemoResponse(
        demo=True,
        model=DEMO_MODEL,
        notice="Demo only. This is fixed sample text, not a reading of your picture. Do not use it for medicines.",
        transcript="\n".join(DEMO_LINES),
        lines=[GlmDemoLine(text=t, confidence=0.97 - 0.02 * (i % 3)) for i, t in enumerate(DEMO_LINES)],
    )


@router.post("/glm", response_model=GlmDemoResponse)
async def glm_demo(_: GlmDemoRequest | None = None) -> GlmDemoResponse:
    return demo_result()
