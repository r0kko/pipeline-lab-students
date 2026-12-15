FROM python:3.12-slim

RUN --mount=type=tmpfs,target=/var/lib/apt/lists \
    --mount=type=tmpfs,target=/var/cache/apt/archives \
    apt-get update -o APT::Update::Error-Mode=any \
    && apt-get install -y --only-upgrade --no-install-recommends \
        libc-bin libc6 libssl3t64 libzstd1 openssl openssl-provider-legacy

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION}

EXPOSE 8000
CMD ["python", "-m", "flask", "--app", "app", "run", "--host", "0.0.0.0", "--port", "8000"]
