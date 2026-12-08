FROM python:3.12-slim-bookworm
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
COPY services/common/http_json.py services/common/http_json.py
COPY services/products/app.py services/products/app.py
USER 10001:10001
EXPOSE 8080
CMD ["python", "-m", "services.products.app"]
