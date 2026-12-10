# Analitik PoC komutları. WSL2 Ubuntu içinde, poc/ klasöründe çalıştırın.

COMPOSE_SITE   = docker compose --project-directory test-site -f test-site/compose.yml
COMPOSE_LDAP   = docker compose --project-directory ldap -f ldap/compose.yml
COMPOSE_MATOMO = docker compose --project-directory matomo -f matomo/compose.yml
COMPOSE_UMAMI  = docker compose --project-directory umami -f umami/compose.yml

ENV_FILES = ldap/.env matomo/.env umami/.env

# Tarayıcı script'leri (test trafiği, gizlilik/kesinti testleri, ekran görüntüleri)
PLAYWRIGHT = docker run --rm --network analytics-poc -e PYTHONDONTWRITEBYTECODE=1 -e TOHUM="$(TOHUM)" \
	-v "$(CURDIR)/tarayici:/work:ro" -v "$(CURDIR)/../docs/poc/img:/img" -w /work \
	--env-file matomo/.env --env-file umami/.env --env-file ldap/.env poc-tarayici:1.65.3
ZIYARETCI ?= 30

.PHONY: help env network up up-site up-ldap up-matomo up-umami down logs stats ps reset \
	setup-matomo setup-matomo-ldap matomo-ldap-sync matomo-ldap-test \
	setup-umami umami-yetki-test trafik archive tarayici-image olcum gizlilik-test konum-test tekil-test saklama-test umami-veri-sil kesinti-test kesinti-olc ekran disa-aktarim-test

help:
	@echo "make env        - .env dosyalarini rastgele parolalarla uretir (varsa dokunmaz)"
	@echo "make up         - her seyi ayaga kaldirir"
	@echo "make up-matomo  - test sitesi + LDAP + Matomo (http://localhost:8081)"
	@echo "make up-umami   - test sitesi + Umami (http://localhost:8082)"
	@echo "make setup-matomo       - Matomo kurulum sihirbazi + gizlilik ayarlari"
	@echo "make setup-matomo-ldap  - LoginLdap eklentisi + test LDAP baglantisi"
	@echo "make matomo-ldap-sync   - LDAP grubu -> Matomo yetkisi esleme"
	@echo "make matomo-ldap-test   - uc test kullanicisiyla giris denemesi"
	@echo "make matomo-ldap-grup-test - grup uyeligi degisince yetkinin degistigini gosterir"
	@echo "make setup-umami        - Umami admin parolasi, test ekibi, siteler, okur kullanicisi"
	@echo "make umami-yetki-test   - okur kullanicisinin yetki sinirlari"
	@echo "make trafik [ZIYARETCI=30] [TOHUM=7] - gercek tarayiciyla ziyaret uretir (TOHUM: ayni ziyaretcileri tekrarla)"
	@echo "make archive            - Matomo raporlarini hemen hesaplar"
	@echo "make olcum ETIKET=bosta - CPU/RAM ve veritabani boyutu (docs/poc/kanit/olcum-ETIKET.txt)"
	@echo "make gizlilik-test      - DNT, GPC, opt-out ve URL parametresi testleri"
	@echo "make konum-test         - bilinen genel IP'lerle konum ve IP maskeleme testi"
	@echo "make tekil-test         - cerezsiz modda hafta/ay tekil ziyaretci sayimi (bir kez)"
	@echo "make saklama-test       - saklama suresi/otomatik silme testi (tekil-test sonrasi)"
	@echo "make umami-veri-sil GUN=180 - Umami'de GUN gunden eski veriyi siler"
	@echo "make kesinti-test       - analitik kapali/donmusken test sitesinin acilisi"
	@echo "make ekran [EKRAN=matomo|umami] - rapor ekran goruntuleri (docs/poc/img)"
	@echo "make disa-aktarim-test  - SQL dokumunden geri yukleme testi"
	@echo "make down       - durdurur (veri kalir)"
	@echo "make logs       - son loglar"
	@echo "make ps         - container durumu"
	@echo "make stats      - CPU/RAM olcumu"
	@echo "make reset      - durdurur ve TUM PoC verisini siler"

env: $(ENV_FILES)

# Her __RASTGELE__ icin ayri 64 karakterlik onaltilik deger uretilir
%/.env: | %/.env.example
	awk '/=__RASTGELE__/ { cmd = "openssl rand -hex 32"; cmd | getline r; close(cmd); sub(/=__RASTGELE__/, "=" r) } { print }' $*/.env.example > $@
	chmod 600 $@

network:
	@docker network inspect analytics-poc >/dev/null 2>&1 || docker network create analytics-poc

up: up-matomo up-umami

up-site: network
	$(COMPOSE_SITE) up -d

up-ldap: env network
	$(COMPOSE_LDAP) up -d

up-matomo: up-site up-ldap
	$(COMPOSE_MATOMO) up -d

up-umami: env network up-site
	$(COMPOSE_UMAMI) up -d

setup-matomo: up-matomo
	bash matomo/kurulum.sh

setup-matomo-ldap:
	bash matomo/ldap.sh

matomo-ldap-sync:
	bash matomo/ldap-grup-esle.sh

matomo-ldap-test:
	bash matomo/ldap-giris-testi.sh

matomo-ldap-grup-test:
	bash matomo/ldap-grup-testi.sh

setup-umami: up-umami
	python3 umami/kurulum.py

umami-yetki-test:
	cd umami && python3 yetki-testi.py

tarayici-image:
	@docker image inspect poc-tarayici:1.65.3 >/dev/null 2>&1 || docker build -q -t poc-tarayici:1.65.3 tarayici

trafik: tarayici-image
	$(PLAYWRIGHT) python3 trafik.py $(ZIYARETCI)

archive:
	$(COMPOSE_MATOMO) exec -T -u www-data matomo php console core:archive --url=http://localhost:8081/

gizlilik-test: tarayici-image
	$(PLAYWRIGHT) python3 gizlilik-testi.py
	bash gizlilik-db.sh

konum-test:
	bash konum-testi.sh

tekil-test:
	python3 tekil-ziyaretci-testi.py $(TEKIL_ETIKET)

saklama-test:
	bash saklama-testi.sh

GUN ?= 180
umami-veri-sil:
	$(COMPOSE_UMAMI) exec -T db psql -U umami -d umami -v gun=$(GUN) -f - < umami/sql/eski-veri-sil.sql

kesinti-test: tarayici-image
	bash kesinti-testi.sh

kesinti-olc:
	$(PLAYWRIGHT) python3 kesinti-testi.py "$(DURUM)"

ekran: tarayici-image
	$(PLAYWRIGHT) python3 ekran.py $(EKRAN)

disa-aktarim-test:
	bash disa-aktarim-testi.sh

ETIKET ?= olcum
olcum:
	bash olcum.sh $(ETIKET) | tee ../docs/poc/kanit/olcum-$(ETIKET).txt

down: env
	$(COMPOSE_MATOMO) down
	$(COMPOSE_UMAMI) down
	$(COMPOSE_LDAP) down
	$(COMPOSE_SITE) down

logs: env
	-$(COMPOSE_MATOMO) logs --tail=50
	-$(COMPOSE_UMAMI) logs --tail=50
	-$(COMPOSE_LDAP) logs --tail=50
	-$(COMPOSE_SITE) logs --tail=20

ps:
	@docker ps -a --filter name=poc- --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

stats:
	@docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}" $$(docker ps -q --filter name=poc-)

reset: env
	$(COMPOSE_MATOMO) down -v
	$(COMPOSE_UMAMI) down -v
	$(COMPOSE_LDAP) down -v
	$(COMPOSE_SITE) down -v
	-docker network rm analytics-poc
