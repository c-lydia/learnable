FROM python:3.12-slim
WORKDIR /app
COPY requirements.lock.txt ./
RUN pip install --no-cache-dir -r requirements.lock.txt
COPY app ./app
COPY migrations ./migrations
COPY alembic.ini ./
RUN useradd --create-home learnable
USER learnable
CMD ["sh", "-c", "python -m alembic upgrade head && python -m uvicorn app.main:create_app --factory --host 0.0.0.0 --port 8000"]
