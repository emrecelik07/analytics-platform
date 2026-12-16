# analytics-platform komutları. WSL2 Ubuntu içinde, repo kökünde çalıştırın. Liste: make help

# --- Ansible test ortamı (ansible/test-target) ---------------------------------------------
TARGET_DIR       := ansible/test-target
TARGET_COMPOSE   := docker compose --project-directory $(TARGET_DIR) -f $(TARGET_DIR)/compose.yml
# SSH anahtarı repoda değil, kullanıcının ~/.ssh klasöründe durur: repo Windows diskindeyse
# (/mnt/d/...) dosya izinleri korunmaz ve ssh izinleri açık özel anahtarı reddeder.
TARGET_SSH_KEY   ?= $(HOME)/.ssh/analytics-test-target
TARGET_SSH_USER  ?= ansible
TARGET_SSH_PORT  ?= 2222
TARGET_HTTP_PORT ?= 8090
export TARGET_SSH_USER TARGET_SSH_PORT TARGET_HTTP_PORT
# Test makinesi her sıfırlamada yeni host anahtarı alabilir; yalnız bu yerel makine için kontrol kapalı
TARGET_SSH_OPTS  := -i $(TARGET_SSH_KEY) -p $(TARGET_SSH_PORT) -o StrictHostKeyChecking=no \
                    -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR

# --- Ansible ---------------------------------------------------------------------------------
ANSIBLE_DIR  := ansible
# Ansible ayrı bir Python sanal ortamına kurulur (sistem Python'una dokunulmaz)
ANSIBLE_VENV ?= $(HOME)/.venvs/analytics-platform
ANSIBLE_RUN  := cd $(ANSIBLE_DIR) && export PATH="$(ANSIBLE_VENV)/bin:$$PATH" &&
# Repo Windows diskindeyse Ansible çalışma klasöründeki ansible.cfg'yi yok sayar; yolu açıkça verilir
export ANSIBLE_CONFIG := $(CURDIR)/$(ANSIBLE_DIR)/ansible.cfg
# Ansible'ın kendi klasörü (koleksiyonlar, ansible-lint önbelleği) de projeye ait sanal ortamın içinde
# durur; başka projelerle çakışmaz
export ANSIBLE_HOME := $(ANSIBLE_VENV)/ansible-home
# ansible-core'un kendi kodundan gelen zararsız "DSA is deprecated" uyarısı ansible-playbook'ta gizlenir
# (işleyişi etkilemez). ansible-lint kendi uyarı ayarını kullandığı için orada yine görünebilir.
export PYTHONWARNINGS := ignore:DSA is deprecated

.DEFAULT_GOAL := help
.PHONY: help target-up target-down target-reset target-ssh target-ps target-logs \
	ansible-setup ansible-check lint deploy-local umami-up umami-down umami-reset

help:
	@echo "make target-up     - test makinesini (bos Ubuntu 24.04) ve sahte veritabanini baslatir"
	@echo "make target-down   - durdurur (icerik kalir)"
	@echo "make target-reset  - her seyi siler ve sifirdan bos makine acar"
	@echo "make target-ssh    - test makinesine SSH ile baglanir ($(TARGET_SSH_USER)@127.0.0.1:$(TARGET_SSH_PORT))"
	@echo "make target-ps     - container durumu"
	@echo "make target-logs   - son loglar"
	@echo "make ansible-setup - Ansible ve lint araclarini sabit surumlerle kurar ($(ANSIBLE_VENV))"
	@echo "make lint          - yamllint + ansible-lint"
	@echo "make deploy-local  - playbook'u yerel test makinesine uygular"
	@echo "make umami-up      - Umami onizlemesini ornek veriyle acar (http://127.0.0.1:8083)"
	@echo "make umami-down    - Umami onizlemesini durdurur"
	@echo "make umami-reset   - Umami onizlemesini sifirdan acar"

# Test için SSH anahtar çifti (parolasız; yalnız bu yerel test makinesi için)
$(TARGET_SSH_KEY):
	@mkdir -p $(dir $@) && chmod 700 $(dir $@)
	ssh-keygen -q -t ed25519 -N '' -C analytics-test-target -f $@

# Her __RANDOM__ için ayrı 64 karakterlik onaltılık parola üretilir; dosya varsa dokunulmaz.
# İçerik önce bellekte üretilir, yalnız tamamlanırsa dosyaya yazılır (yarıda kalırsa bozuk .env ya da
# geçici dosya kalmaz).
$(TARGET_DIR)/.env: | $(TARGET_DIR)/.env.example
	content=$$(awk '/=__RANDOM__/ { r = ""; cmd = "openssl rand -hex 32"; cmd | getline r; close(cmd); if (r == "") exit 1; sub(/=__RANDOM__/, "=" r) } { print }' \
		$(TARGET_DIR)/.env.example) && \
	(umask 077 && printf '%s\n' "$$content" > $@)

target-up: $(TARGET_SSH_KEY) $(TARGET_DIR)/.env
	TARGET_SSH_PUBLIC_KEY="$$(cat $(TARGET_SSH_KEY).pub)" $(TARGET_COMPOSE) up -d --build --wait
	@echo "Hazir. Baglanmak icin: make target-ssh"

target-down: $(TARGET_DIR)/.env
	$(TARGET_COMPOSE) down

target-reset: $(TARGET_DIR)/.env
	$(TARGET_COMPOSE) down -v --remove-orphans
	$(MAKE) target-up

target-ssh: $(TARGET_SSH_KEY)
	ssh $(TARGET_SSH_OPTS) $(TARGET_SSH_USER)@127.0.0.1

target-ps: $(TARGET_DIR)/.env
	$(TARGET_COMPOSE) ps

target-logs: $(TARGET_DIR)/.env
	$(TARGET_COMPOSE) logs --tail=50

# --- Ansible komutları ---
ansible-setup:
	@python3 -c 'import ensurepip' 2>/dev/null || { echo "Once: sudo apt install python3-venv"; exit 1; }
	@if [ ! -x $(ANSIBLE_VENV)/bin/pip ]; then \
		if [ -e $(ANSIBLE_VENV) ]; then \
			echo "$(ANSIBLE_VENV) var ama kullanilabilir bir sanal ortam degil."; \
			echo "Klasoru kontrol edin ya da ANSIBLE_VENV ile baska bir yol verin (hicbir sey silinmedi)."; \
			echo "Yarim kalmis bir kurulumsa klasoru kendiniz silip make ansible-setup komutunu tekrar calistirin."; \
			exit 1; \
		fi; \
		python3 -m venv $(ANSIBLE_VENV); \
	fi
	$(ANSIBLE_VENV)/bin/pip install -q -r $(ANSIBLE_DIR)/requirements.txt -c $(ANSIBLE_DIR)/constraints.txt
	$(ANSIBLE_RUN) ansible-galaxy collection install -r requirements.yml
	$(ANSIBLE_RUN) ansible --version | head -1

# Ansible kurulu değilse anlaşılır bir mesajla durur
ansible-check:
	@test -x $(ANSIBLE_VENV)/bin/ansible-playbook || { echo "Ansible kurulu degil. Once: make ansible-setup"; exit 1; }

lint: ansible-check
	$(ANSIBLE_RUN) yamllint . && ansible-lint

# Bağlantı bilgileri Makefile'dakiyle aynı olsun diye (port vb. değiştirilmişse) komut satırından verilir
deploy-local: ansible-check
	$(ANSIBLE_RUN) ansible-playbook -i inventories/local playbooks/site.yml \
		-e ansible_port=$(TARGET_SSH_PORT) -e ansible_user=$(TARGET_SSH_USER) \
		-e ansible_ssh_private_key_file=$(TARGET_SSH_KEY) \
		-e analytics_public_url=http://127.0.0.1:$(TARGET_HTTP_PORT)

# --- Umami önizlemesi (docker/umami-preview): yalnız gözlem amaçlı ---
UMAMI_COMPOSE := docker compose --project-directory docker/umami-preview -f docker/umami-preview/compose.yml

umami-up:
	$(UMAMI_COMPOSE) up -d --wait db umami
	$(UMAMI_COMPOSE) run --rm seed
	@echo "Umami: http://127.0.0.1:8083  (kullanici: admin, parola: umami)"

umami-down:
	$(UMAMI_COMPOSE) down

umami-reset:
	$(UMAMI_COMPOSE) down -v
	$(MAKE) umami-up
