"""Tarayıcı script'leri için ortak parçalar.

Script'ler Playwright container'ında, analytics-poc ağında çalışır. Tarayıcının gördüğü
adresler (localhost:8080-8082) gerçek kurulumla aynı olsun diye container içinde küçük bir
TCP yönlendirici açılır: localhost:808x -> ilgili container.
"""
import asyncio
import os
import threading

TARGETS = {
    8080: ("test-site", 80),
    8081: ("matomo", 80),
    8082: ("umami", 3000),
}

SITE = "http://localhost:8080"
MATOMO = "http://localhost:8081"
UMAMI = "http://localhost:8082"
UMAMI_TEST_SITE_ID = "11111111-1111-4111-8111-111111111111"


async def _pipe(reader, writer):
    try:
        while data := await reader.read(65536):
            writer.write(data)
            await writer.drain()
    except (ConnectionError, OSError):
        pass
    finally:
        writer.close()


async def _handle(client_reader, client_writer, target):
    try:
        server_reader, server_writer = await asyncio.open_connection(*target)
    except OSError:
        # Hedef kapalı: bağlantıyı kapat (gerçekte "connection refused" gibi davranır)
        client_writer.close()
        return
    await asyncio.gather(
        _pipe(client_reader, server_writer), _pipe(server_reader, client_writer)
    )


def start_forwarders():
    loop = asyncio.new_event_loop()

    async def serve():
        for port, target in TARGETS.items():
            await asyncio.start_server(
                lambda r, w, t=target: _handle(r, w, t), "127.0.0.1", port
            )

    loop.run_until_complete(serve())
    threading.Thread(target=loop.run_forever, daemon=True).start()


def is_tracker_request(url):
    """Ziyaret verisini taşıyan istekler (script indirmeleri hariç)."""
    return url.startswith(MATOMO + "/matomo.php") or url.startswith(UMAMI + "/api/send")


def env(name):
    value = os.environ.get(name)
    if not value:
        raise SystemExit(f"{name} ortam değişkeni yok (make hedefinden çalıştırın)")
    return value
