# Handoff: deploy `portfolio` to the droplet + `learning/` lessons

From cloud session `session_016TwnbVoq5xrtqHJWiV5ghA`
(https://claude.ai/code/session_016TwnbVoq5xrtqHJWiV5ghA), 2026-11-29.
Repo: `stanimirdim92/llms`, branch `main`, at `f39e5bd` or later. Run `git pull` first.

## Goal now

Run `portfolio/` for the first time on the DigitalOcean droplet, then set up the weekly eval.
The droplet has never run it. No certbot and no domain yet.

## The droplet

- IP `<droplet-ip>`. Ubuntu 26.04, 8 GB RAM, Docker, git, uv, Python 3.14.
- PyCharm already has SSH as `root`. After bootstrap, use the `deploy` user, which gets root's key.
- The repo goes to `/srv/llms`, and `.env` lives only on the server, in `/srv/llms/portfolio/.env`.

## Steps (read `portfolio/deploy/DEPLOY.md` first; it is the source of truth)

1. From the laptop: `scp portfolio/deploy/bootstrap.sh root@<droplet-ip>:/root/`
2. On the droplet as root: `bash /root/bootstrap.sh`. It sets up 4 GB swap, ufw (22/80/443),
   unattended-upgrades, the `deploy` user in the `docker` group, and `/srv/llms`. It does not
   touch `sshd_config`.
3. As `deploy`:
   - Create a read-only deploy key: `ssh-keygen -t ed25519 -f ~/.ssh/llms_deploy -N ""`, then
     add the `.pub` file in GitHub under Settings > Deploy keys.
   - Clone: `GIT_SSH_COMMAND="ssh -i ~/.ssh/llms_deploy" git clone git@github.com:stanimirdim92/llms.git /srv/llms`,
     then `git -C /srv/llms config core.sshCommand "ssh -i ~/.ssh/llms_deploy"`.
   - `cp .env.example .env` in `portfolio/`. Fill in `ANTHROPIC_API_KEY` and `VOYAGE_API_KEY`,
     change `POSTGRES_PASSWORD` and `APP_DB_PASSWORD` (`deploy.sh` refuses the example values),
     and add `GUNICORN_WORKERS=2`, `WORKER_CONCURRENCY=1`, `DOCLING_NUM_THREADS=2` for 8 GB.
   - Run `/srv/llms/portfolio/deploy/deploy.sh`. The first build takes 10–20 minutes (torch,
     Docling). The script waits for `/health/ready`, checks nginx, and prints `free -h`.
4. Create a tenant and an API key as the portfolio README Quickstart describes.
5. Tunnel from the laptop:
   `ssh -N -L 8080:127.0.0.1:80 -L 8501:127.0.0.1:8501 deploy@<droplet-ip>`.
   The API is then at http://localhost:8080 and Streamlit at http://localhost:8501.
6. Weekly eval:
   - Install uv for `deploy`.
   - `uv sync --locked --extra dev --extra eval`, then `scripts/fetch_eval_corpus.py`, then
     `scripts/seed_eval_corpus.py`. The corpus goes into a separate eval tenant.
   - Cron: `17 3 * * 1 /srv/llms/portfolio/deploy/eval-weekly.sh`. Logs go to `~/eval-logs/latest.log`.

## Decisions already made (don't re-ask)

- **Private mode until HTTPS.** `deploy/docker-compose.droplet.yml` binds nginx and Streamlit to
  127.0.0.1. Public access needs a domain and TLS first, and only then `NGINX_BIND=0.0.0.0` in
  `.env`. Docker's port rules bypass ufw, so the loopback binding is what actually protects them.
- **LangSmith already does tracing** (`LANGSMITH_TRACING` in `.env`). Don't add Phoenix or Langfuse.
- **Fine-tuning and training are not done on the droplet.** It is CPU-only, so use Colab or Modal.
- **Code only reaches the server through git** (laptop → GitHub `main` → `deploy.sh`).
  `deploy.sh` refuses to run if there are local edits on the server.

## Not verified yet

The full build and boot were never run end to end. The cloud sandbox could not reach PyPI from
inside the build container because of its proxy. CI's stack job did build and boot the stack on
2026-10-10, but it failed later at the worker step (see below). Not checked:

- `/health/ready` passing on the droplet
- memory use on 8 GB
- the weekly eval

If something fails, read `docker compose ... logs api` and `free -h`.

## Known problems on `main` (separate work, not deploy)

`portfolio CI` on `main` has been red since 2026-10-10 (commit `e89182b`, hybrid search). These
are not fixed:

- **dependency CVEs** in `uv.lock`: pillow 12.3.0 (fixed in 13.0.0), urllib3 2.7.0, soupsieve,
  setuptools, and transformers 5.8.1 (one CVE has no fix yet).
- **unit tests**:
  - `QdrantStore` has no `_sparse_name` (`app/vectorstore/qdrant_store.py:307`; the
    `test_qdrant_filtering.py` tests build the store without it).
  - 4 golden pairs point to figure chunks whose text changed (`test_qa_dataset.py`).
  - `test_eval_gate.py` expects the `table` kind in the message.
  - `test_chunker_metadata.py` does not see the drop warning.
- **stack smoke**: fails at "the worker started and claimed its queue".
- The image pulls torch's CUDA wheels (`nvidia-*`), which is gigabytes for nothing on a CPU
  droplet. A CPU-only torch index in `pyproject.toml` would fix it. Not done.

## Other things in the repo from this session

- `learning/`: one folder per AI Map lesson (209 of them). Regenerate with
  `python3 learning/sync_ai_map.py ../harness/docs/ai-map.html`. It rewrites only the block
  between `<!-- ai-map:start/end -->`; `## Status`, `## Notes` and any code in the folder are kept.
- `fastai-dl`, `transformers-course`, `llm-engineers-handbook` and the 3Blue1Brown notes are now
  inside their lessons in `learning/`. PyCharm modules may need to be reattached, and run
  `uv sync` again in the new folders.
- The live AI Map is in the harness repo (`docs/ai-map.html`) and is published as
  https://claude.ai/artifact/5KRkq84PEj5zvbtbBnqmzj.

## Open topics the user raised

- **Evals feel hard.** Plan: ByteByteGo's "Evals for AI Engineers" excerpt, then Neural Maze
  Lesson 5 (Error Analysis), then go through `portfolio/scripts/run_eval.py` together. It already
  has a golden set, LLM judges and a CI gate; the README wrongly says Epic 2 is plan-only.
- **Coursera Plus for 1 year.** A 12-week plan on the Builder track has been proposed. Hours per
  week are still unknown.
- **Domain for HTTPS.** None yet (DuckDNS or something cheap).

## Rules

- Follow `llms/CLAUDE.md` and `portfolio/CLAUDE.md` plus `.claude/rules/`, especially `docker.md`.
- Never commit `.env` or secrets. Write the IP into the repo only as `<droplet-ip>`.
- After a session that changed `portfolio`, add an entry to `portfolio/docs/MEMORY.md` (session log).
