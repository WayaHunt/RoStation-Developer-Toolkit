"""Independent local joint tracks for stylized or realistic game animation."""
import bisect
import math

ZERO = [0.0, 0.0, 0.0]
PRIORITIES = {"Core", "Idle", "Movement", "Action", "Action2", "Action3", "Action4"}


def number(x):
    if isinstance(x, bool) or not isinstance(x, (int, float)) or not math.isfinite(x):
        raise ValueError("Expected a finite number")
    return float(x)


def vector(x, limit):
    if not isinstance(x, list) or len(x) != 3:
        raise ValueError("Expected a three-component list")
    result = [number(v) for v in x]
    if any(abs(v) > limit for v in result):
        raise ValueError("Vector exceeds limit")
    return result


def text_field(x, lo, hi):
    if not isinstance(x, str) or not lo <= len(x.encode("utf-8")) <= hi:
        raise ValueError("Invalid text field length")
    return x


def _slope(left, right, h0, h1):
    # Shape-preserving nonuniform cubic interpolation (PCHIP interior tangent).
    if left == 0 or right == 0 or left * right < 0:
        return 0.0
    w1, w2 = 2*h1+h0, h1+2*h0
    return (w1+w2)/(w1/left+w2/right)


def _tangents(times, values, loop):
    h = [b-a for a,b in zip(times,times[1:])]
    sec = [(b-a)/dt for a,b,dt in zip(values,values[1:],h)]
    interior = [_slope(sec[i-1],sec[i],h[i-1],h[i]) for i in range(1,len(sec))]
    edge = _slope(sec[-1],sec[0],h[-1],h[0]) if loop else 0.0
    return [edge,*interior,edge]


def _curve(times, values, tangents, t, mode):
    if t <= times[0]:
        return values[0]
    if t >= times[-1]:
        return values[-1]
    i = bisect.bisect_right(times,t)-1
    dt = times[i+1]-times[i]
    u = (t-times[i])/dt
    a,b = values[i],values[i+1]
    if mode == "linear":
        return a+(b-a)*u
    if mode == "smoothstep":
        return a+(b-a)*u*u*(3-2*u)
    x = ((2*u**3-3*u**2+1)*a + (u**3-2*u**2+u)*dt*tangents[i]
         + (-2*u**3+3*u**2)*b + (u**3-u**2)*dt*tangents[i+1])
    return min(max(x,min(a,b)),max(a,b))


def build_clip(allowed, name, duration, tracks, markers=None, fps=30,
               loop=False, priority="Action", interpolation="cubic"):
    """Build independent joint tracks, preserving authored pose and event times.

    Each joint maps to a list of {"time": seconds, "rotation": [x,y,z] degrees,
    "translation": [x,y,z] local studs}. Omitted channels hold the prior value.
    All joint tracks start at 0 and end at duration; rotations are XYZ Euler
    channels, not quaternion splines. Large wrap crossings must be re-authored.
    """
    text_field(name,1,80)
    duration = number(duration)
    if not 0.01 <= duration <= 30:
        raise ValueError("Duration must be 0.01-30 seconds")
    if isinstance(fps,bool) or not isinstance(fps,int) or not 1 <= fps <= 60:
        raise ValueError("FPS must be an integer from 1-60")
    if not isinstance(loop,bool) or priority not in PRIORITIES or interpolation not in {"linear","smoothstep","cubic"}:
        raise ValueError("Invalid loop, priority or interpolation")
    if not isinstance(tracks,dict) or not tracks or len(tracks)>63:
        raise ValueError("Expected 1-63 joint tracks")
    samples = {0.0,duration}
    if math.ceil(duration*fps)>240:
        raise ValueError("Reduce duration or FPS to fit 240 frames")
    samples.update(i/fps for i in range(1,math.ceil(duration*fps)) if i/fps<duration)
    compiled = {}
    for joint,keys in tracks.items():
        if joint not in allowed or not isinstance(keys,list) or not 2<=len(keys)<=240:
            raise ValueError("Unknown joint or invalid key count: "+str(joint))
        times, rotations, offsets = [],[],[]
        rotation, offset = ZERO,ZERO
        for key in keys:
            t = number(key["time"])
            if not 0<=t<=duration or (times and t-times[-1]<0.000001):
                raise ValueError("Key times must increase by at least 1 microsecond")
            if "rotation" in key:
                rotation = vector(key["rotation"],180)
            if "translation" in key:
                offset = vector(key["translation"],10)
            if rotations and any(abs(a-b)>180 for a,b in zip(rotations[-1],rotation)):
                raise ValueError("Euler wrap crossing: add intermediate keys or re-author axes")
            times.append(t)
            rotations.append(rotation)
            offsets.append(offset)
        if times[0]!=0 or times[-1]!=duration:
            raise ValueError("Every track must start at zero and end at duration")
        if loop and (rotations[0]!=rotations[-1] or offsets[0]!=offsets[-1]):
            raise ValueError("Loop endpoints must match for every joint")
        samples.update(times)
        channels = [list(c) for c in zip(*[r+p for r,p in zip(rotations,offsets)])]
        compiled[joint] = (times,channels,[_tangents(times,c,loop) for c in channels])
    event_map = {}
    if markers is None:
        markers = []
    if not isinstance(markers,list) or len(markers)>128:
        raise ValueError("Expected at most 128 timeline markers")
    for marker in markers:
        t = number(marker["time"])
        if not 0<=t<=duration:
            raise ValueError("Marker outside clip")
        marks = event_map.setdefault(t,[])
        if len(marks)>=16:
            raise ValueError("At most 16 markers at a single time")
        marks.append({"name":text_field(marker["name"],1,64),
                      "value":text_field(marker.get("value",""),0,256)})
        samples.add(t)
    # Merge numerically indistinguishable authored and uniform times; keep events
    # exact by rejecting near-identical distinct event/pose times after sampling.
    authored = {0.0,duration,*event_map}
    for times,_,_ in compiled.values():
        authored.update(times)
    ordered = sorted(authored)
    if any(b-a<0.000001 for a,b in zip(ordered,ordered[1:])):
        raise ValueError("Distinct authored times are too close; align their timestamps")
    for t in list(samples-authored):
        i = bisect.bisect_left(ordered,t)
        if any(abs(ordered[j]-t)<0.000001 for j in (i-1,i) if 0<=j<len(ordered)):
            samples.remove(t)
    samples = sorted(samples)
    if len(samples)>240:
        raise ValueError("Too many authored and sampled times; reduce FPS")
    frames = []
    for t in samples:
        rotations, translations = {},{}
        for joint,(times,channels,tangents) in compiled.items():
            vals = [round(_curve(times,c,m,t,interpolation),6) for c,m in zip(channels,tangents)]
            rotations[joint] = vals[:3]
            if any(vals[3:]):
                translations[joint] = vals[3:]
        frame = {"time":t,"rotations":rotations}
        if translations:
            frame["translations"] = translations
        if t in event_map:
            frame["markers"] = event_map[t]
        frames.append(frame)
    return {"schema":"rostation.animation.v2","name":name,"loop":loop,
            "priority":priority,"frames":frames}
