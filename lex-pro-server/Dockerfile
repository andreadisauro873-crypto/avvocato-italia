FROM python:3.12-slim
WORKDIR /app
COPY lex-plus/servers /app/lex-plus/servers
COPY lex-pro-server/lex_pro_server.py /app/lex-pro-server/
COPY lex-pro-server/sito /app/lex-pro-server/sito
ENV LEX_PRO_DB=/data/lexpro.db PORT=8080
VOLUME /data
EXPOSE 8080
CMD ["python3", "/app/lex-pro-server/lex_pro_server.py"]
