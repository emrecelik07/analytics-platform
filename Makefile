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

.DEFAULT_GOAL := help
.PHONY: help target-up target-down target-reset target-ssh target-ps target-logs

help:
	@echo "make target-up     - test makinesini (bos Ubuntu 24.04) ve sahte veritabanini baslatir"
	@echo "make target-down   - durdurur (icerik kalir)"
	@echo "make target-reset  - her seyi siler ve sifirdan bos makine acar"
	@echo "make target-ssh    - test makinesine SSH ile baglanir ($(TARGET_SSH_USER)@127.0.0.1:$(TARGET_SSH_PORT))"
	@echo "make target-ps     - container durumu"
	@echo "make target-logs   - son loglar"

# Test için SSH anahtar çifti (parolasız; yalnız bu yerel test makinesi için)
$(TARGET_SSH_KEY):
	@mkdir -p $(dir $@) && chmod 700 $(dir $@)
	ssh-keygen -q -t ed25519 -N '' -C analytics-test-target -f $@

# Her __RANDOM__ için ayrı 64 karakterlik onaltılık parola üretilir; dosya varsa dokunulmaz
$(TARGET_DIR)/.env: | $(TARGET_DIR)/.env.example
	awk '/=__RANDOM__/ { cmd = "openssl rand -hex 32"; cmd | getline r; close(cmd); sub(/=__RANDOM__/, "=" r) } { print }' \
		$(TARGET_DIR)/.env.example > $@
	chmod 600 $@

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

target-ps:
	$(TARGET_COMPOSE) ps

target-logs:
	$(TARGET_COMPOSE) logs --tail=50
