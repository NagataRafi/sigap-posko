"""Validasi dan encode ulang unggahan foto titik kumpul (JPEG/PNG saja)."""

import io
from dataclasses import dataclass
from typing import Literal

from fastapi import status
from PIL import Image, ImageOps, UnidentifiedImageError

from app.core.errors import AppError

ALLOWED_FORMATS: dict[str, Literal["image/jpeg", "image/png"]] = {
    "JPEG": "image/jpeg",
    "PNG": "image/png",
}


@dataclass(frozen=True)
class ReencodedImage:
    """Hasil gambar tervalidasi yang telah di-encode ulang tanpa metadata EXIF."""

    data: bytes
    content_type: Literal["image/jpeg", "image/png"]
    extension: Literal[".jpg", ".png"]
    width: int
    height: int
    size_bytes: int


def validate_and_reencode_image(
    raw_bytes: bytes,
    *,
    max_bytes: int,
    max_dimension: int = 1920,
) -> ReencodedImage:
    """Memvalidasi ukuran, format asli (JPEG/PNG), lalu melakukan encode ulang.

    Encode ulang menghapus metadata EXIF/GPS serta muatan berbahaya yang
    disisipkan pada header/ekor berkas gambar.
    """
    if not raw_bytes:
        raise AppError(
            status_code=status.HTTP_400_BAD_REQUEST,
            code="EMPTY_UPLOAD",
            message="Berkas unggahan kosong.",
        )

    if len(raw_bytes) > max_bytes:
        raise AppError(
            status_code=status.HTTP_413_CONTENT_TOO_LARGE,
            code="PAYLOAD_TOO_LARGE",
            message=f"Ukuran berkas melebihi batas maksimal {max_bytes} byte.",
        )

    try:
        with Image.open(io.BytesIO(raw_bytes)) as probe:
            detected_format = (probe.format or "").upper()
            probe.verify()
    except (UnidentifiedImageError, OSError, SyntaxError) as exc:
        raise AppError(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            code="UNSUPPORTED_MEDIA_TYPE",
            message="Berkas bukan gambar yang valid. Hanya JPEG dan PNG yang didukung.",
        ) from exc

    if detected_format not in ALLOWED_FORMATS:
        raise AppError(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            code="UNSUPPORTED_MEDIA_TYPE",
            message=f"Format gambar '{detected_format or 'tidak dikenal'}' tidak diizinkan. "
            "Hanya JPEG dan PNG yang didukung.",
        )

    with Image.open(io.BytesIO(raw_bytes)) as img:
        normalized = ImageOps.exif_transpose(img)
        normalized.thumbnail((max_dimension, max_dimension), Image.Resampling.LANCZOS)

        out = io.BytesIO()
        if detected_format == "JPEG":
            clean = normalized.convert("RGB")
            clean.save(out, format="JPEG", quality=85, optimize=True)
            content_type: Literal["image/jpeg", "image/png"] = "image/jpeg"
            extension: Literal[".jpg", ".png"] = ".jpg"
            width, height = clean.size
        else:
            mode = "RGBA" if normalized.mode in ("RGBA", "LA", "P") else "RGB"
            clean = normalized.convert(mode)
            clean.save(out, format="PNG", optimize=True)
            content_type = "image/png"
            extension = ".png"
            width, height = clean.size

    encoded = out.getvalue()
    return ReencodedImage(
        data=encoded,
        content_type=content_type,
        extension=extension,
        width=width,
        height=height,
        size_bytes=len(encoded),
    )
