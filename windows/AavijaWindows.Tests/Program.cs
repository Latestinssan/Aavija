using System;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;
using Aavija.Core;

namespace Aavija.Tests;

internal static class Program
{
    private static int _passed;
    private static int _failed;

    public static async Task<int> Main()
    {
        Test("Protocol uses windows platform & encodes poll", () =>
        {
            var poll = Protocol.PollMessage("Workstation-Win");
            AssertTrue(poll.Contains("\"type\":\"poll\""), "Expected poll type");
            AssertTrue(poll.Contains("\"platform\":\"windows\""), "Expected windows platform");
            AssertTrue(Protocol.ParsePollAction("{\"type\":\"poll\",\"action\":\"pair\"}") == "pair", "Expected pair action");
        });

        Test("Protocol rejects unsafe filenames and oversized files", () =>
        {
            AssertTrue(!Protocol.IsSafeFilename(""), "empty rejected");
            AssertTrue(!Protocol.IsSafeFilename("../secret.txt"), "dotdot slash rejected");
            AssertTrue(!Protocol.IsSafeFilename("a/b.txt"), "forward slash rejected");
            AssertTrue(!Protocol.IsSafeFilename("a\\b.txt"), "backslash rejected");
            AssertTrue(!Protocol.IsSafeFilename("bad:name.txt"), "colon rejected");
            AssertTrue(Protocol.IsSafeFilename("Screenshot 2026-12-06.png"), "valid filename accepted");

            var fakeSha = new string('a', 64);
            var (hdrBig, _, errBig) = Protocol.ParseIncomingHeader(
                $"{{\"type\":\"file\",\"filename\":\"huge.bin\",\"size\":{Protocol.MaxFileBytes + 1},\"sha256\":\"{fakeSha}\"}}");
            AssertTrue(hdrBig is null && errBig is not null, "oversized payload rejected");

            var (hdrOk, idle, errOk) = Protocol.ParseIncomingHeader(
                $"{{\"type\":\"file\",\"filename\":\"photo.png\",\"size\":128,\"sha256\":\"{fakeSha}\"}}");
            AssertTrue(hdrOk is not null && !idle && errOk is null, "valid header accepted");
        });

        await TestAsync("ReadLineExactAsync preserves binary stream alignment", async () =>
        {
            var payload = new byte[] { 0xDE, 0xAD, 0xBE, 0xEF, 0x00, 0x01, 0x02 };
            var sha = PairingCrypto.ToHex(SHA256.HashData(payload));
            var headerBytes = Encoding.UTF8.GetBytes(Protocol.FileHeaderMessage("bin.dat", payload.Length, sha) + "\n");

            await using var wire = new MemoryStream();
            wire.Write(headerBytes);
            wire.Write(payload);
            wire.Position = 0;

            var line = await Protocol.ReadLineExactAsync(wire);
            var (hdr, _, err) = Protocol.ParseIncomingHeader(line);
            AssertTrue(hdr is not null && err is null, "Header parsed cleanly");

            await using var outMs = new MemoryStream();
            var gotSha = await Protocol.ReceiveToFileWithSha256Async(wire, outMs, hdr!.Size);
            AssertTrue(gotSha == sha, "Binary bytes read without loss or over-read");
        });

        Test("GestureMatcher 10s cross-device handshake works both ways", () =>
        {
            var m = new GestureMatcher();
            // Remote phone grab -> local release within 2s => PullFromPeer
            AssertTrue(m.OnRemote(new GestureOffer("grab", 1, 500), 10000) is null, "remote grab stored");
            AssertTrue(m.OnLocal(GestureMatcher.Kind.Release, 11500) == GestureMatcher.Action.PullFromPeer, "local release triggers pull");
            // Consumed offer does not re-trigger
            AssertTrue(m.OnLocal(GestureMatcher.Kind.Release, 12000) is null, "consumed release does not double trigger");

            // Local grab -> remote release within 4s => SendToPeer
            AssertTrue(m.OnLocal(GestureMatcher.Kind.Grab, 20000) is null, "local grab stored");
            AssertTrue(m.OnRemote(new GestureOffer("release", 2, 100), 23000) == GestureMatcher.Action.SendToPeer, "remote release triggers push");
        });

        Test("DesktopAdvertiser builds valid _aavija-win._tcp mDNS packet", () =>
        {
            using var adv = new DesktopAdvertiser();
            adv.Start("Preet-PC", 51234, "Preet-PC");
            var pkt = adv.BuildAnnouncementPacket(120);
            adv.Stop();
            var ascii = Encoding.ASCII.GetString(pkt);
            AssertTrue(ascii.Contains("_aavija-win"), "mDNS packet contains _aavija-win");
            AssertTrue(ascii.Contains("Preet-PC"), "mDNS packet contains instance name");
            AssertTrue(ascii.Contains("platform=windows"), "mDNS packet contains TXT platform");
        });

        Test("Stores persist cleanly in temp dir", () =>
        {
            var tmp = Path.Combine(Path.GetTempPath(), $"aavija-test-{Guid.NewGuid():N}");
            Directory.CreateDirectory(tmp);
            try
            {
                var pStore = new PairingStore(Path.Combine(tmp, "peers.json"));
                pStore.Upsert(new PairedPeer("pixel9", "Pixel 9", "abcd", "1234", "192.168.1.44", 49152));
                var pReloaded = new PairingStore(Path.Combine(tmp, "peers.json"));
                AssertTrue(pReloaded.ActivePeer?.Host == "192.168.1.44", "PairingStore reloaded host");

                var sStore = new AppSettingsStore(Path.Combine(tmp, "settings.json"));
                sStore.Settings.ScreenshotMode = ScreenshotMode.ActiveApp;
                sStore.Save();
                var sReloaded = new AppSettingsStore(Path.Combine(tmp, "settings.json"));
                AssertTrue(sReloaded.Settings.ScreenshotMode == ScreenshotMode.ActiveApp, "Settings persisted");

                var hStore = new TransferHistoryStore(Path.Combine(tmp, "history.json"));
                hStore.Add(new TransferRecord("1", TransferDirection.Sent, "shot.png", 4096, "Pixel 9", "", DateTimeOffset.UtcNow, true));
                var hReloaded = new TransferHistoryStore(Path.Combine(tmp, "history.json"));
                AssertTrue(hReloaded.Items.Count == 1 && hReloaded.Items[0].FileName == "shot.png", "History persisted");
            }
            finally
            {
                Directory.Delete(tmp, true);
            }
        });

        Console.WriteLine($"\nSummary: {_passed} passed, {_failed} failed");
        return _failed == 0 ? 0 : 1;
    }

    private static void Test(string name, Action body)
    {
        try { body(); Console.WriteLine($"PASS: {name}"); _passed++; }
        catch (Exception ex) { Console.WriteLine($"FAIL: {name} -> {ex.Message}"); _failed++; }
    }

    private static async Task TestAsync(string name, Func<Task> body)
    {
        try { await body(); Console.WriteLine($"PASS: {name}"); _passed++; }
        catch (Exception ex) { Console.WriteLine($"FAIL: {name} -> {ex.Message}"); _failed++; }
    }

    private static void AssertTrue(bool cond, string msg)
    {
        if (!cond) throw new InvalidOperationException(msg);
    }
}
