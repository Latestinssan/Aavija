namespace Aavija.Core;

public class GestureMatcher
{
    public enum Kind { Grab, Release }
    public enum Action { PullFromPeer, SendToPeer }

    public const long WindowMs = 10000;

    private long? _localGrabAt;
    private bool _localGrabUsed;
    private long? _localReleaseAt;
    private bool _localReleaseUsed;

    private (long Id, long At)? _remoteGrab;
    private bool _remoteGrabUsed;
    private (long Id, long At)? _remoteRelease;
    private bool _remoteReleaseUsed;

    public void Reset()
    {
        _localGrabAt = null; _localGrabUsed = false;
        _localReleaseAt = null; _localReleaseUsed = false;
        _remoteGrab = null; _remoteGrabUsed = false;
        _remoteRelease = null; _remoteReleaseUsed = false;
    }

    public Action? OnLocal(Kind kind, long atMs)
    {
        if (kind == Kind.Grab)
        {
            _localGrabAt = atMs;
            _localGrabUsed = false;
            return null;
        }

        _localReleaseAt = atMs;
        _localReleaseUsed = false;
        if (_remoteGrab is null || _remoteGrabUsed) return null;
        var age = atMs - _remoteGrab.Value.At;
        if (age < 0 || age > WindowMs) return null;
        _remoteGrabUsed = true;
        _localReleaseUsed = true;
        return Action.PullFromPeer;
    }

    public bool IsNew(GestureOffer offer) => offer.Type switch
    {
        "grab" => _remoteGrab?.Id != offer.Id,
        "release" => _remoteRelease?.Id != offer.Id,
        _ => false,
    };

    public Action? OnRemote(GestureOffer offer, long nowMs)
    {
        var happenedAt = nowMs - offer.AgeMs;
        if (offer.Type == "grab")
        {
            if (_remoteGrab?.Id == offer.Id) return null;
            _remoteGrab = (offer.Id, happenedAt);
            _remoteGrabUsed = false;
            if (_localReleaseAt is null || _localReleaseUsed) return null;
            var age = _localReleaseAt.Value - happenedAt;
            if (age < 0 || age > WindowMs) return null;
            _localReleaseUsed = true;
            _remoteGrabUsed = true;
            return Action.PullFromPeer;
        }

        if (offer.Type == "release")
        {
            if (_remoteRelease?.Id == offer.Id || _remoteReleaseUsed) return null;
            _remoteRelease = (offer.Id, happenedAt);
            _remoteReleaseUsed = false;
            if (_localGrabAt is null || _localGrabUsed) return null;
            var age = happenedAt - _localGrabAt.Value;
            if (age < 0 || age > WindowMs) return null;
            _localGrabUsed = true;
            _remoteReleaseUsed = true;
            return Action.SendToPeer;
        }

        return null;
    }
}
