import asyncio
import json
import os
import tempfile
import unittest
from unittest.mock import AsyncMock
from unittest.mock import patch

from websockets.protocol import State

from glaze_autotile import AutoTilerApp, DEFAULT_CONFIG, GlazeWMClient


class FakeSocket:
    def __init__(self):
        self.state = State.OPEN
        self.messages = asyncio.Queue()
        self.sent = []

    async def send(self, message):
        self.sent.append(message)

    async def close(self):
        self.state = State.CLOSED
        await self.messages.put(None)

    def __aiter__(self):
        return self

    async def __anext__(self):
        message = await self.messages.get()
        if message is None:
            raise StopAsyncIteration
        return message


class ClientTests(unittest.IsolatedAsyncioTestCase):
    async def test_run_retries_failed_connection(self):
        app = AutoTilerApp(DEFAULT_CONFIG, enable_stats=False)
        app.client.connect = AsyncMock(side_effect=[OSError("offline"), asyncio.CancelledError()])
        app.client.close = AsyncMock()
        with patch("glaze_autotile.asyncio.sleep", new_callable=AsyncMock):
            with self.assertRaises(asyncio.CancelledError):
                await app.run()
        self.assertEqual(app.client.connect.await_count, 2)

    async def test_repeated_connection_error_logged_once(self):
        app = AutoTilerApp(DEFAULT_CONFIG, enable_stats=False)
        app.client.connect = AsyncMock(
            side_effect=[OSError("offline"), OSError("offline"), asyncio.CancelledError()]
        )
        app.client.close = AsyncMock()
        with patch("glaze_autotile.asyncio.sleep", new_callable=AsyncMock), \
                patch("glaze_autotile.logger") as logger:
            with self.assertRaises(asyncio.CancelledError):
                await app.run()
        logger.exception.assert_called_once()

    def test_stats_saved_in_script_dir_regardless_of_cwd(self):
        with tempfile.TemporaryDirectory() as script_dir, \
                tempfile.TemporaryDirectory() as cwd:
            stats_path = os.path.join(script_dir, "auto_tiler_stats.json")
            old_cwd = os.getcwd()
            os.chdir(cwd)
            try:
                with patch("glaze_autotile.STATS_PATH", stats_path):
                    AutoTilerApp(DEFAULT_CONFIG, enable_stats=True).save_stats()
            finally:
                os.chdir(old_cwd)
            self.assertTrue(os.path.exists(stats_path))
            self.assertEqual(os.listdir(cwd), [])

    async def test_sequential_replies_and_malformed_event(self):
        client = GlazeWMClient("unused")
        socket = FakeSocket()
        client.ws = socket
        client.receive_task = asyncio.create_task(client._receive_loop())
        first = asyncio.create_task(client.request("sub -e focus_changed"))
        await asyncio.sleep(0)
        second = asyncio.create_task(client.query("query workspaces"))
        await asyncio.sleep(0)
        self.assertEqual(socket.sent, ["sub -e focus_changed"])
        await socket.messages.put("invalid json")
        await socket.messages.put(json.dumps({"messageType": "client_response", "success": True}))
        self.assertTrue((await first)["success"])
        await asyncio.sleep(0)
        self.assertEqual(socket.sent, ["sub -e focus_changed", "query workspaces"])
        await socket.messages.put(json.dumps({"messageType": "client_response", "data": {"workspaces": []}}))
        self.assertEqual((await second)["data"], {"workspaces": []})
        self.assertTrue(client.event_queue.empty())
        await client.close()

    @staticmethod
    def _make_app(real_direction):
        app = AutoTilerApp(DEFAULT_CONFIG, enable_stats=False)
        workspaces = {"success": True, "data": {"workspaces": [{
            "id": "ws", "name": "one", "hasFocus": True,
            "children": [{"type": "window", "state": {"type": "tiling"},
                          "id": "win", "width": 800, "height": 400,
                          "hasFocus": True}],
        }]}}
        direction = {"success": True, "data": {"tilingDirection": real_direction}}
        app.client.query = AsyncMock(
            side_effect=lambda q: direction if q == "query tiling-direction" else workspaces
        )
        app.client.send_command = AsyncMock(return_value=True)
        return app

    async def test_uses_real_direction_from_glazewm(self):
        app = self._make_app("horizontal")
        await app._apply_guidance("event")
        app.client.send_command.assert_not_awaited()

        app = self._make_app("vertical")
        await app._apply_guidance("event")
        app.client.send_command.assert_awaited_once_with("set-tiling-direction horizontal")

    async def test_rejected_command_is_retried(self):
        app = self._make_app("vertical")
        app.client.send_command = AsyncMock(side_effect=[False, True])
        await app._apply_guidance("event")
        await app._apply_guidance("event")
        self.assertEqual(app.client.send_command.await_count, 2)


if __name__ == "__main__":
    unittest.main()
