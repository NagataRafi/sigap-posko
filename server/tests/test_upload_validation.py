"""Pengujian validasi unggahan foto: JPEG/PNG saja, batas ukuran, encode ulang."""

import io

import pytest
from app.api.v1.points import BALAI_DESA_ID
from app.core.errors import AppError
from app.services.image_upload import validate_and_reencode_image
from fastapi.testclient import TestClient
from PIL import Image

from tests.conftest import make_auth_header


def _make_image_bytes(
    fmt: str,
    size: tuple[int, int] = (64, 48),
    *,
    with_exif: bool = False,
) -> bytes:
    mode = "RGBA" if fmt == "PNG" else "RGB"
    color = (15, 92, 82, 255) if mode == "RGBA" else (15, 92, 82)
    img = Image.new(mode, size, color=color)
    buf = io.BytesIO()
    if fmt == "JPEG" and with_exif:
        exif = img.getexif()
        exif[0x010E] = "Sensitive Camera/GPS Tag"
        img.save(buf, format="JPEG", exif=exif.tobytes())
    else:
        img.save(buf, format=fmt)
    return buf.getvalue()


def test_reencode_jpeg_strips_exif_and_resizes() -> None:
    raw = _make_image_bytes("JPEG", size=(1200, 600), with_exif=True)
    result = validate_and_reencode_image(raw, max_bytes=500_000, max_dimension=300)

    assert result.content_type == "image/jpeg"
    assert result.width == 300
    assert result.height == 150
    with Image.open(io.BytesIO(result.data)) as cleaned:
        assert cleaned.format == "JPEG"
        assert len(cleaned.getexif()) == 0


def test_reencode_png_valid() -> None:
    raw = _make_image_bytes("PNG", size=(80, 40))
    result = validate_and_reencode_image(raw, max_bytes=500_000, max_dimension=512)
    assert result.content_type == "image/png"
    assert result.width == 80
    assert result.height == 40


def test_rejects_gif_and_fake_jpeg_payload() -> None:
    gif_bytes = _make_image_bytes("GIF", size=(32, 32))
    with pytest.raises(AppError) as gif_err:
        validate_and_reencode_image(gif_bytes, max_bytes=500_000)
    assert gif_err.value.status_code == 415

    with pytest.raises(AppError) as text_err:
        validate_and_reencode_image(b"<svg><script>alert(1)</script></svg>", max_bytes=500_000)
    assert text_err.value.status_code == 415


def test_rejects_oversized_and_empty_upload() -> None:
    raw = _make_image_bytes("PNG", size=(64, 64))
    with pytest.raises(AppError) as size_err:
        validate_and_reencode_image(raw, max_bytes=10)
    assert size_err.value.status_code == 413

    with pytest.raises(AppError) as empty_err:
        validate_and_reencode_image(b"", max_bytes=500_000)
    assert empty_err.value.status_code == 400


def test_upload_photo_endpoint_end_to_end(client: TestClient) -> None:
    headers = make_auth_header("warga")
    jpeg_bytes = _make_image_bytes("JPEG", size=(100, 80), with_exif=True)

    # Tanpa auth -> 401
    unauth = client.post(
        f"/api/v1/points/{BALAI_DESA_ID}/photos",
        files={"file": ("foto.jpg", jpeg_bytes, "image/jpeg")},
    )
    assert unauth.status_code == 401
    assert unauth.json()["error"]["code"] == "UNAUTHORIZED"

    # JPEG valid -> 201
    ok = client.post(
        f"/api/v1/points/{BALAI_DESA_ID}/photos",
        headers=headers,
        files={"file": ("foto.jpg", jpeg_bytes, "image/jpeg")},
    )
    assert ok.status_code == 201
    body = ok.json()
    assert body["content_type"] == "image/jpeg"
    assert body["width"] == 100
    assert body["height"] == 80

    # MIME palsu (teks menyamar jadi image/jpeg) -> 415
    spoofed = client.post(
        f"/api/v1/points/{BALAI_DESA_ID}/photos",
        headers=headers,
        files={"file": ("evil.jpg", b"not-a-real-jpeg", "image/jpeg")},
    )
    assert spoofed.status_code == 415
    assert spoofed.json()["error"]["code"] == "UNSUPPORTED_MEDIA_TYPE"
