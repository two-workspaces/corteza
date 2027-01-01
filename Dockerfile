FROM cortezaproject/corteza:2026.9.1
# psql checks the database and the owner's account before Corteza opens.
RUN apt-get update && apt-get install -y --no-install-recommends postgresql-client && rm -rf /var/lib/apt/lists/*
COPY railway/ /opt/railway/
ENTRYPOINT ["/bin/bash", "/opt/railway/start.sh"]
CMD []
