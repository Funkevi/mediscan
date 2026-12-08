FROM python:3.12-slim

# Tesseract is the server-side OCR engine for clients without a local one.
RUN apt-get update \
    && apt-get install -y --no-install-recommends tesseract-ocr tesseract-ocr-eng \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /srv
COPY requirements.txt requirements-xray.txt ./
RUN pip install --no-cache-dir -r requirements.txt

# Optional chest X-ray screening (adds ~700 MB): build with WITH_XRAY=true.
ARG WITH_XRAY=false
RUN if [ "$WITH_XRAY" = "true" ]; then pip install --no-cache-dir -r requirements-xray.txt; fi

COPY app ./app

RUN useradd --create-home appuser && mkdir -p /srv/models && chown appuser /srv/models
USER appuser
# The X-ray models are bundled in app/weights/; this folder is only used if a
# bundled file is missing and the original has to be downloaded.
ENV XRAY_CACHE_DIR=/srv/models MEDISCAN_MODEL_DIR=/srv/models

EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
