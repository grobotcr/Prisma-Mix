import Foundation
import Network

private func failure(_ message: String) -> NSError { NSError(domain: "Prisma", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
private func oscString(_ text: String) -> Data {
    var data = Data(text.utf8); data.append(0)
    while data.count % 4 != 0 { data.append(0) }; return data
}
private func packet(_ address: String, _ value: Double? = nil, _ type: String = "f") -> Data {
    var data = oscString(address)
    if let value = value {
        data.append(oscString("," + type))
        let bits = type == "i" ? UInt32(bitPattern: Int32(value)) : Float(value).bitPattern
        data.append(contentsOf: [UInt8((bits >> 24) & 255), UInt8((bits >> 16) & 255), UInt8((bits >> 8) & 255), UInt8(bits & 255)])
    }; return data
}
// Returns the address and the numeric arguments (f and i), skipping strings.
// WING answers ",sff" or ",sfi" (text, raw 0..1, value); X32 and XR18 answer ",f" or ",i".
private func decode(_ data: Data) -> (address: String, types: String, numbers: [Double], strings: [String])? {
    let bytes = [UInt8](data); var offset = 0
    func string() -> String? {
        guard offset < bytes.count, let end = bytes[offset...].firstIndex(of: 0) else { return nil }
        let result = String(bytes: bytes[offset..<end], encoding: .utf8)
        offset = ((end + 4) / 4) * 4; return result
    }
    guard let address = string(), let types = string(), types.hasPrefix(",") else { return nil }
    var numbers: [Double] = [], strings: [String] = []
    for t in types.dropFirst() {
        if t == "s" { guard let text = string() else { return nil }; strings.append(text); continue }
        guard t == "f" || t == "i", offset + 4 <= bytes.count else { break }
        let bits = bytes[offset..<offset+4].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        numbers.append(t == "f" ? Double(Float(bitPattern: bits)) : Double(Int32(bitPattern: bits))); offset += 4
    }
    return (address, String(types.dropFirst()), numbers, strings)
}

// Every console is shown to the interface with X32-style addresses and 0..1 values.
private struct ModelInfo { let channels: Int; let buses: Int; let port: UInt16; let main: String; let padBus: Bool; let solo: Bool }
private let models: [String: ModelInfo] = [
    "X32": ModelInfo(channels: 32, buses: 16, port: 10023, main: "/main/st/mix", padBus: true, solo: true),
    "XR18": ModelInfo(channels: 16, buses: 6, port: 10024, main: "/lr/mix", padBus: false, solo: true),
    "WING": ModelInfo(channels: 40, buses: 16, port: 2223, main: "/main/st/mix", padBus: true, solo: false)
]
// X32 fader law (0..1 <-> dB). WING faders and sends take dB from -144 (off) to +10.
private func faderToDb(_ f: Double) -> Double {
    if f <= 0 { return -144 }; if f >= 0.5 { return f * 40 - 30 }; if f >= 0.25 { return f * 80 - 50 }
    if f >= 0.0625 { return f * 160 - 70 }; return f * 480 - 90
}
private func dbToFader(_ d: Double) -> Double {
    let f: Double
    if d >= -10 { f = (d + 30) / 40 } else if d >= -30 { f = (d + 50) / 80 } else if d >= -60 { f = (d + 70) / 160 } else if d > -90 { f = (d + 90) / 480 } else { f = 0 }
    return min(1, max(0, f))
}
// Translates an X32-style address to WING. kind: fader, level, on, pan.
private func wingAddress(_ path: String) -> (address: String, kind: String)? {
    let p = path.split(separator: "/").map(String.init)
    if p.count == 4, p[0] == "ch", p[2] == "mix", let n = Int(p[1]) {
        switch p[3] { case "fader": return ("/ch/\(n)/fdr", "fader"); case "on": return ("/ch/\(n)/mute", "on"); case "pan": return ("/ch/\(n)/pan", "pan"); default: return nil }
    }
    if p.count == 5, p[0] == "ch", p[2] == "mix", p[4] == "level", let n = Int(p[1]), let m = Int(p[3]) { return ("/ch/\(n)/send/\(m)/lvl", "level") }
    if p.count == 4, p[0] == "ch", p[3] == "on", ["gate", "eq", "dyn"].contains(p[2]), let n = Int(p[1]) { return ("/ch/\(n)/\(p[2])/on", "flag") }
    if p.count == 4, p[0] == "ch", p[2] == "config", p[3] == "name", let n = Int(p[1]) { return ("/ch/\(n)/name", "name") }
    if p.count == 4, p[0] == "bus", p[2] == "mix", let n = Int(p[1]) { return p[3] == "fader" ? ("/bus/\(n)/fdr", "fader") : ("/bus/\(n)/mute", "on") }
    if path == "/main/st/mix/fader" { return ("/main/1/fdr", "fader") }
    if path == "/main/st/mix/on" { return ("/main/1/mute", "on") }
    return nil
}
private func toWing(_ kind: String, _ v: Double) -> (Double, String) {
    switch kind { case "on": return (v > 0 ? 0 : 1, "i"); case "flag": return (v > 0 ? 1 : 0, "i"); case "pan": return ((v * 200 - 100).rounded(), "f"); default: return (faderToDb(v), "f") }
}
private func fromWing(_ kind: String, _ v: Double) -> Double {
    switch kind { case "on": return v > 0 ? 0 : 1; case "flag": return v > 0 ? 1 : 0; case "pan": return min(1, max(0, (v + 100) / 200)); default: return dbToFader(v) }
}

// ---- Meters (dBFS, nil = silence) ----
// X32: "/meters/1" blob of little-endian floats (linear); first 32 = input channels.
// XR18: "/meters/1" blob of little-endian int16 in 1/256 dB; 0-15 inputs, 36-37 main L/R.
// WING: native protocol (TCP 2222, channel 3) asks for the 40 strips; data comes by UDP, big-endian int16 in 1/256 dB, 8 per strip.
private func meterBlob(_ data: Data) -> (address: String, payload: [UInt8])? {
    let b = [UInt8](data)
    guard b.count >= 20, String(bytes: b[0..<8], encoding: .ascii) == "/meters/", let end = b.firstIndex(of: 0) else { return nil }
    let address = String(bytes: b[0..<end], encoding: .ascii) ?? ""
    var o = ((end + 4) / 4) * 4
    guard o + 8 <= b.count, b[o] == 44, b[o + 1] == 98 else { return nil }
    o += 4
    let size = Int(Int32(bitPattern: UInt32(b[o]) << 24 | UInt32(b[o + 1]) << 16 | UInt32(b[o + 2]) << 8 | UInt32(b[o + 3]))); o += 4
    return (address, Array(b[o..<min(b.count, o + max(0, size))]))
}
private func le32(_ b: [UInt8], _ o: Int) -> UInt32 { UInt32(b[o]) | UInt32(b[o + 1]) << 8 | UInt32(b[o + 2]) << 16 | UInt32(b[o + 3]) << 24 }
private func q2db(_ v: Int16) -> Any { if Int(v) <= -90 * 256 { return NSNull() }; return Double(v) / 256 }
private func x32Meters(_ b: [UInt8]) -> [Any] {
    guard b.count >= 8 else { return [] }
    let n = min(Int(Int32(bitPattern: le32(b, 0))), (b.count - 4) / 4)
    return (0..<max(0, min(32, n))).map { i -> Any in
        let v = Double(Float(bitPattern: le32(b, 4 + i * 4)))
        if v > 1e-6 { return max(-90, 20 * log10(v)) }
        return NSNull()
    }
}
private func xairMeters(_ b: [UInt8]) -> (ch: [Any], main: [Any]?) {
    guard b.count >= 4 else { return ([], nil) }
    let n = min(Int(Int32(bitPattern: le32(b, 0))), (b.count - 4) / 2)
    func v(_ i: Int) -> Any {
        if i >= n { return NSNull() }
        return q2db(Int16(bitPattern: UInt16(b[4 + i * 2]) | UInt16(b[5 + i * 2]) << 8))
    }
    return ((0..<16).map { v($0) }, n > 37 ? [v(36), v(37)] : nil)
}
private func wingMeterRequest(_ port: UInt16) -> Data {
    var bytes: [UInt8] = [0xdf, 0xd3, 0xd3, UInt8(port >> 8), UInt8(port & 255), 0xd4, 0, 0, 0, 1, 0xdc, 0xa0]
    for i in 0..<40 { bytes.append(UInt8(i)) }
    bytes += [0xde, 0xdf, 0xd1]
    return Data(bytes)
}
private func wingMeters(_ data: Data) -> [Any]? {
    let b = [UInt8](data)
    guard b.count >= 20, b[0] == 0, b[1] == 0, b[2] == 0, b[3] == 1 else { return nil }
    func be(_ o: Int) -> Any { q2db(Int16(bitPattern: UInt16(b[o]) << 8 | UInt16(b[o + 1]))) }
    var out: [Any] = []; var o = 4
    while o + 16 <= b.count && out.count < 40 {
        let l = be(o), r = be(o + 2)
        if let a = l as? Double, let c = r as? Double { out.append(max(a, c)) } else { out.append(l is Double ? l : r) }
        o += 16
    }
    return out
}

// ---- Channel processing, DCA, FX returns: native console paths (same families as bridge.mjs) ----
private let x32Param = try! NSRegularExpression(pattern: #"^(/ch/(0[1-9]|[12]\d|3[0-2])/(preamp/(trim|invert|hpon|hpf)|delay/(on|time)|gate/(on|mode|thr|range|attack|hold|release)|dyn/(on|mode|det|thr|ratio|knee|mgain|attack|hold|release)|eq/(on|[1-4]/(type|f|g|q))|mix/st|grp/(dca|mute)|config/(color|name)|insert/(on|pos|sel))|/headamp/(0[0-9]\d|1[01]\d|12[0-7])/(gain|phantom)|/-ha/(0\d|[12]\d|3[01])/index|/dca/[1-8]/(fader|on|config/(name|color))|/fxrtn/0[1-8]/mix/(fader|on)|/fx/[1-8]/(type|par/\d\d)|/fx/[1-4]/source/(l|r)|/config/mute/[1-6]|/-stat/talk/(A|B)|/mtx/0[1-6]/mix/(fader|on)|/(bus/(0[1-9]|1[0-6])|main/st)/mix/0[1-6]/level|/config/routing/IN/(1-8|9-16|17-24|25-32)|/-prefs/rta/(source|pos|det|decay|peakhold)|/-stat/selidx|(/(bus/(0[1-9]|1[0-6])|main/st|mtx/0[1-6])/(eq/(on|[1-6]/(type|f|g|q))|dyn/(on|mode|det|thr|ratio|knee|mgain|attack|hold|release))))$"#)
private let xr18Param = try! NSRegularExpression(pattern: #"^(/ch/(0[1-9]|1[0-6])/(preamp/(invert|hpon|hpf|rtnsw)|gate/(on|thr|range|attack|hold|release)|dyn/(on|mode|det|thr|ratio|knee|mgain|attack|hold|release)|eq/(on|[1-4]/(type|f|g|q))|mix/lr|mix/(0[7-9]|10)/level|grp/(dca|mute)|config/(color|name))|/headamp/(0[1-9]|1[0-6])/(gain|phantom)|/dca/[1-4]/(fader|on|config/(name|color))|/rtn/[1-4]/mix/(fader|on)|/fx/[1-4]/(type|par/\d\d)|/fxsend/[1-4]/mix/(fader|on)|/config/mute/[1-4]|/-stat/rta/(source|pos)|/-stat/selidx|(/(bus/[1-6]|lr)/(eq/(on|[1-6]/(type|f|g|q))|dyn/(on|mode|det|thr|ratio|knee|mgain|attack|hold|release))))$"#)
private let wingParam = try! NSRegularExpression(pattern: #"^(/ch/([1-9]|[1-3]\d|40)/(in/set/(\$g|\$vph|trim|inv|dlyon|dly)|in/conn/grp|flt/(lc|lcf)|gate/(on|mdl|thr|range|att|hld|rel|ratio)|dyn/(on|mdl|thr|ratio|knee|det|att|hld|rel|gain)|eq/(on|[1-4lh][gfq]|leq|heq)|main/1/on|name|tags|col)|/dca/([1-9]|1[0-6])/(fdr|mute|name|col)|/(bus/([1-9]|1[0-6])|main/1|mtx/[1-8])/(eq/(on|[1-6][gfq])|dyn/(on|mdl|thr|ratio|knee|det|att|hld|rel|gain))|/mtx/[1-8]/(fdr|mute)|/(bus/([1-9]|1[0-6])|main/1)/send/MX[1-8]/lvl|/mgrp/[1-8]/mute|/cfg/talk/(A|B)/\$on|/fx/[1-8]/(mdl|fxmix|[a-z][a-z0-9]{0,7})|/\$ctl/lib/(\$action|\$active|\$actidx))$"#)
private let wingStr = try! NSRegularExpression(pattern: #"(/in/conn/grp|/eq/[lh]eq|/name|/tags|/gate/(mdl|ratio)|/dyn/(mdl|det)|/ch/\d+/dyn/ratio|/fx/\d/mdl|/\$ctl/lib/\$(action|active))$"#)
private let wingLists: [(NSRegularExpression, [String])] = [
    (try! NSRegularExpression(pattern: #"/ch/\d+/dyn/ratio$"#), ["1.1","1.2","1.3","1.5","1.7","2.0","2.5","3.0","3.5","4.0","5.0","6.0","8.0","10","20","50","100"]),
    (try! NSRegularExpression(pattern: #"/gate/ratio$"#), ["1:1.5","1:2","1:3","1:4","GATE"]),
    (try! NSRegularExpression(pattern: #"/gate/mdl$"#), ["GATE","DUCK"]),
    (try! NSRegularExpression(pattern: #"/dyn/mdl$"#), ["COMP","EXP"]),
    (try! NSRegularExpression(pattern: #"/dyn/det$"#), ["PEAK","RMS"]),
    (try! NSRegularExpression(pattern: #"/in/conn/grp$"#), ["LCL","USB"]),
    (try! NSRegularExpression(pattern: #"/ch/\d+/eq/[lh]eq$"#), ["PEQ","SHV"]),
    (try! NSRegularExpression(pattern: #"/\$ctl/lib/\$action$"#), ["IDLE","GOPREV","GONEXT","GO","PREV","NEXT"])
]
private func matches(_ r: NSRegularExpression, _ s: String) -> Bool { r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }
private func isParam(_ model: String, _ path: String) -> Bool { matches(model == "WING" ? wingParam : model == "XR18" ? xr18Param : x32Param, path) }
private func paramValueOK(_ model: String, _ path: String, _ type: String, _ value: Any?) -> Bool {
    guard isParam(model, path) else { return false }
    if type == "s" {
        guard let v = value as? String else { return false }
        let printable = v.unicodeScalars.allSatisfy { ($0.value >= 0x20 && $0.value <= 0x7e) || ($0.value >= 0xa0 && $0.value <= 0xff) }
        if model == "WING" {
            if let list = wingLists.first(where: { matches($0.0, path) }) { return list.1.contains(v) }
            if path.hasSuffix("/tags") { return v.count <= 80 && printable }
            if path.hasSuffix("/name") { return v.count <= 16 && printable }
            if path.hasPrefix("/fx/") { return !v.isEmpty && v.count <= 16 && v.unicodeScalars.allSatisfy { $0.value >= 0x20 && $0.value <= 0x7e } }
            return false
        }
        guard path.hasSuffix("/name") else { return false }
        return v.count <= (model == "X32" ? 12 : 16) && printable
    }
    guard let v = value as? Double, v.isFinite else { return false }
    if model == "WING" { return type == "f" ? (v >= -150 && v <= 20000) : (type == "i" && v.rounded() == v && v >= 0 && v <= 16384) }
    return type == "f" ? (v >= 0 && v <= 1) : (type == "i" && v.rounded() == v && v >= 0 && v <= 255)
}
private let scenePath = try! NSRegularExpression(pattern: #"^(/-show/showfile/scene/\d{3}/(name|hasdata)|/-snap/\d\d/name)$"#)
private enum OscArg { case i(Int32), s(String) }
private func argsPacket(_ address: String, _ args: [OscArg]) -> Data {
    var data = oscString(address), tags = ",", body = Data()
    for a in args {
        switch a {
        case .i(let v): tags += "i"; let b = UInt32(bitPattern: v); body.append(contentsOf: [UInt8(b >> 24), UInt8((b >> 16) & 255), UInt8((b >> 8) & 255), UInt8(b & 255)])
        case .s(let v): tags += "s"; body.append(oscString(v))
        }
    }
    data.append(oscString(tags)); data.append(body); return data
}
private func stringPacket(_ address: String, _ value: String) -> Data { var d = oscString(address); d.append(oscString(",s")); d.append(oscString(value)); return d }

final class NativeMixer {
    typealias Reply = (Result<[String: Any], Error>) -> Void
    private var connection: NWConnection?
    private var ip = ""
    private var meterCh: [Any] = [], meterMain: [Any]? = nil, meterAt = Date.distantPast
    private var meterListener: NWListener?, meterTcp: NWConnection?
    private var rtaBands: [Double] = [], rtaAt = Date.distantPast, rtaWanted = Date.distantPast, rtaSub = Date.distantPast
    private var rtaAddress: String { model == "XR18" ? "/meters/4" : "/meters/15" }
    private var generation = UUID()
    private var values: [String: Any] = [:]
    private var allowed: [String: String] = [:]
    private var model = "X32"
    private var wing: [String: (path: String, kind: String)] = [:]
    private var isWing: Bool { model == "WING" }
    private var lastSeen = Date.distantPast
    private var ready = false
    private var heartbeat: Timer?
    private var connectReply: Reply?
    private var connected: Bool { ready && Date().timeIntervalSince(lastSeen) < 6 }
    private func snapshot() -> [String: Any] { ["connected": connected, "model": model, "values": values] }
    func stop() {
        generation = UUID(); ready = false
        heartbeat?.invalidate(); heartbeat = nil
        connection?.cancel(); connection = nil
        meterTcp?.cancel(); meterTcp = nil; meterListener?.cancel(); meterListener = nil; meterCh = []; meterMain = nil
        let reply = connectReply; connectReply = nil
        reply?(.failure(failure("Conexión cancelada")))
    }
    func handle(_ action: String, _ data: [String: Any], reply: @escaping Reply) {
        switch action {
        case "health": reply(.success(["ok": true]))
        case "state": reply(.success(snapshot()))
        case "read":
            guard connected, let paths = data["paths"] as? [String], paths.count <= 2000 else { reply(.failure(failure("Lista inválida"))); return }
            let ok = paths.filter { allowed[$0] != nil || isParam(model, $0) }
            for p in ok { transmit(packet(isWing && allowed[p] != nil ? (wingAddress(p)?.address ?? p) : p)) }
            let token = generation
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                guard let self = self, self.generation == token else { reply(.failure(failure("Conexión cambiada"))); return }
                var out: [String: Any] = [:]
                for p in ok {
                    if let v = self.values[p] { out[p] = v }
                    else if self.isWing, let w = self.wing[p], let v = self.values[w.path] { out[p] = v }
                }
                reply(.success(["values": out]))
            }
        case "rta":
            rtaWanted = Date()
            if !isWing && Date().timeIntervalSince(rtaSub) > 4 { rtaSub = Date(); transmit(stringPacket("/meters", rtaAddress)) }
            let fresh = Date().timeIntervalSince(rtaAt) < 1.5
            reply(.success(["bands": fresh ? rtaBands : []]))
        case "meters":
            let fresh = Date().timeIntervalSince(meterAt) < 1.5
            let ch: [Any] = fresh ? meterCh : []
            let main: Any = fresh ? (meterMain.map { $0 as Any } ?? NSNull()) : NSNull()
            reply(.success(["ch": ch, "main": main]))
        case "scene": scene(data, reply)
        case "disconnect": stop(); reply(.success(["ok": true]))
        case "connect":
            guard connectReply == nil else { reply(.failure(failure("Conexión en curso"))); return }
            guard let model = data["model"] as? String, models[model] != nil, let ip = data["ip"] as? String, privateIP(ip) else { reply(.failure(failure("Modelo o IPv4 privada inválidos"))); return }
            start(model, ip, reply)
        case "set":
            guard connected else { reply(.failure(failure("La consola no responde; reconecta"))); return }
            guard let batch = data["batch"] as? [[String: Any]], batch.count <= 64 else { reply(.failure(failure("Lote inválido"))); return }
            var native: [Bool] = []
            for item in batch {
                guard let path = item["path"] as? String, let type = item["type"] as? String else { reply(.failure(failure("Parámetro inválido"))); return }
                let v = item["value"] as? Double
                let base = allowed[path] == type && v != nil && v!.isFinite && v! >= 0 && v! <= 1 && (type != "i" || v!.rounded() == v!)
                var arg: Any? = v
                if type == "s" { arg = item["value"] }
                guard base || paramValueOK(model, path, type, arg) else { reply(.failure(failure("Parámetro inválido"))); return }
                native.append(!base)
            }
            for (k, item) in batch.enumerated() {
                let path = item["path"] as! String, type = item["type"] as! String
                if native[k] {
                    if type == "s", let text = item["value"] as? String { transmit(stringPacket(path, text)) }
                    else if let value = item["value"] as? Double { transmit(packet(path, value, type)) }
                    transmit(packet(path))
                } else {
                    let value = item["value"] as! Double
                    if isWing, let w = wingAddress(path) { let (v, t) = toWing(w.kind, value); transmit(packet(w.address, v, t)) }
                    else { transmit(packet(path, value, type)) }
                    query(path)
                }
            }
            reply(.success(["sent": batch.count]))
        default: reply(.failure(failure("Operación no disponible")))
        }
    }
    // Console scenes: X32 100 scenes (/-action/goscene, "/save scene N name note"), XR18 64 snapshots (/-snap/...).
    private func scene(_ data: [String: Any], _ reply: @escaping Reply) {
        guard model == "X32" || model == "XR18" else { reply(.failure(failure("Esta consola no admite escenas desde la app"))); return }
        guard connected else { reply(.failure(failure("La consola no responde"))); return }
        let op = data["op"] as? String ?? "", token = generation, xr = model == "XR18"
        if op == "list" {
            let paths: [String] = xr ? (1...64).map { String(format: "/-snap/%02d/name", $0) } : (0..<100).flatMap { [String(format: "/-show/showfile/scene/%03d/name", $0), String(format: "/-show/showfile/scene/%03d/hasdata", $0)] }
            for (i, p) in paths.enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i / 100) * 0.04) { [weak self] in if self?.generation == token { self?.transmit(packet(p)) } } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4 + Double(paths.count / 100) * 0.04) { [weak self] in
                guard let self = self, self.generation == token else { reply(.failure(failure("Conexión cambiada"))); return }
                var list: [[String: Any]] = []
                if xr { for n in 1...64 { list.append(["n": n, "name": self.values[String(format: "/-snap/%02d/name", n)] as? String ?? ""]) } }
                else { for n in 0..<100 { let has = (self.values[String(format: "/-show/showfile/scene/%03d/hasdata", n)] as? Double) ?? 0; list.append(["n": n, "name": self.values[String(format: "/-show/showfile/scene/%03d/name", n)] as? String ?? "", "has": has > 0]) } }
                reply(.success(["scenes": list]))
            }
            return
        }
        guard let nd = data["n"] as? Double, nd.rounded() == nd else { reply(.failure(failure("Número de escena inválido"))); return }
        let n = Int(nd)
        guard xr ? (1...64).contains(n) : (0...99).contains(n) else { reply(.failure(failure("Número de escena inválido"))); return }
        if op == "load" {
            transmit(packet(xr ? "/-snap/load" : "/-action/goscene", Double(n), "i"))
            let keys = allowed.keys.sorted()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self = self, self.generation == token else { return }
                for (i, p) in keys.enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.003) { [weak self] in if self?.generation == token { self?.query(p) } } }
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(keys.count) * 0.003 + 0.3) { [weak self] in
                    guard let self = self, self.generation == token else { return }
                    reply(.success(["ok": true, "values": self.values]))
                }
            }
            return
        }
        if op == "delete" {
            if xr { transmit(packet("/-snap/delete", Double(n), "i")); values[String(format: "/-snap/%02d/name", n)] = "" }
            else { transmit(argsPacket("/delete", [.s("scene"), .i(Int32(n))])); values[String(format: "/-show/showfile/scene/%03d/name", n)] = ""; values[String(format: "/-show/showfile/scene/%03d/hasdata", n)] = 0.0 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { reply(.success(["ok": true])) }
            return
        }
        guard op == "save", let name = data["name"] as? String, !name.trimmingCharacters(in: .whitespaces).isEmpty, name.count <= 32,
              name.unicodeScalars.allSatisfy({ ($0.value >= 0x20 && $0.value <= 0x7e) || ($0.value >= 0xa0 && $0.value <= 0xff) }) else { reply(.failure(failure("Nombre inválido"))); return }
        if xr { transmit(stringPacket(String(format: "/-snap/%02d/name", n), name)); transmit(stringPacket("/-snap/name", name)); transmit(packet("/-snap/save", Double(n), "i")) }
        else { transmit(argsPacket("/save", [.s("scene"), .i(Int32(n)), .s(name), .s("")])) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { reply(.success(["ok": true])) }
    }
    private func privateIP(_ ip: String) -> Bool {
        let parts = ip.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy({ $0 >= "0" && $0 <= "9" }) }) else { return false }
        let a = parts.compactMap { Int($0) }
        guard a.count == 4, a.allSatisfy({ $0 <= 255 }), a[3] > 0, a[3] < 255 else { return false }
        return a[0] == 10 || (a[0] == 192 && a[1] == 168) || (a[0] == 172 && (16...31).contains(a[1]))
    }
    private func start(_ model: String, _ ip: String, _ reply: @escaping Reply) {
        stop(); self.model = model; self.ip = ip; connectReply = reply; values = [:]; allowed = [:]; lastSeen = .distantPast
        let info = models[model]!; wing = [:]
        for i in 1...info.channels {
            let base = String(format: "/ch/%02d/mix", i)
            allowed[base + "/fader"] = "f"; allowed[base + "/on"] = "i"; allowed[base + "/pan"] = "f"
            for j in 1...info.buses { allowed[base + String(format: "/%02d/level", j)] = "f" }
            let ch = String(format: "/ch/%02d", i)
            for k in ["gate", "eq", "dyn"] { allowed[ch + "/" + k + "/on"] = "i" }
            allowed[ch + "/config/name"] = "s"
            if info.solo { allowed[String(format: "/-stat/solosw/%02d", i)] = "i" }
        }
        for j in 1...info.buses {
            let base = info.padBus ? String(format: "/bus/%02d/mix", j) : "/bus/\(j)/mix"
            allowed[base + "/fader"] = "f"; allowed[base + "/on"] = "i"
        }
        allowed[info.main + "/fader"] = "f"; allowed[info.main + "/on"] = "i"
        if model == "WING" { for path in allowed.keys { if let w = wingAddress(path) { wing[w.address] = (path, w.kind) } } }
        let token = generation
        let conn = NWConnection(host: NWEndpoint.Host(ip), port: NWEndpoint.Port(rawValue: info.port)!, using: .udp)
        connection = conn
        conn.stateUpdateHandler = { [weak self] state in
            guard let self = self, self.generation == token else { return }
            switch state {
            case .ready: self.receive(token); self.readMissing(token, attempt: 0)
            case .failed(let error): self.fail(error.localizedDescription)
            default: break
            }
        }
        conn.start(queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + 18) { [weak self] in
            guard let self = self, self.generation == token, self.connectReply != nil else { return }
            self.fail("No se recibió el estado completo. Revisa IP, Wi-Fi y permiso de red local.")
        }
    }
    private func fail(_ message: String) {
        let reply = connectReply; connectReply = nil; stop(); reply?(.failure(failure(message)))
    }
    private func transmit(_ data: Data) {
        let token = generation
        connection?.send(content: data, completion: .contentProcessed { [weak self] error in
            if let self = self, self.generation == token, let error = error { self.fail(error.localizedDescription) }
        })
    }
    private func query(_ path: String) { transmit(packet(isWing ? (wingAddress(path)?.address ?? path) : path)) }
    // X32/XR18: /xremote keeps updates coming. WING: /*s subscription, which expires after 10 s.
    private func keepAlive() {
        transmit(packet(isWing ? "/*s" : "/xremote")); query((models[model]?.main ?? "/main/st/mix") + "/fader")
        if isWing { wingMeterKeep() } else {
            transmit(stringPacket("/meters", "/meters/1"))
            if model == "X32" { transmit(stringPacket("/meters", "/meters/2")) }
            if Date().timeIntervalSince(rtaWanted) < 5 { rtaSub = Date(); transmit(stringPacket("/meters", rtaAddress)) }
        }
    }
    // WING meters are optional: control keeps working if this link fails.
    private func wingMeterKeep() {
        let token = generation
        guard let listener = meterListener else {
            guard let l = try? NWListener(using: .udp, on: .any) else { return }
            meterListener = l
            l.newConnectionHandler = { [weak self] c in
                guard let self = self, self.generation == token else { c.cancel(); return }
                c.start(queue: .main); self.receiveMeters(c, token)
            }
            l.stateUpdateHandler = { [weak self] state in
                if case .ready = state, let self = self, self.generation == token { self.wingMeterKeep() }
            }
            l.start(queue: .main); return
        }
        guard let port = listener.port?.rawValue else { return }
        guard let tcp = meterTcp else {
            let t = NWConnection(host: NWEndpoint.Host(ip), port: 2222, using: .tcp)
            meterTcp = t
            t.stateUpdateHandler = { [weak self] state in
                guard let self = self, self.generation == token else { return }
                switch state {
                case .ready: t.send(content: wingMeterRequest(port), completion: .idempotent); self.drain(t)
                case .failed, .cancelled: if self.meterTcp === t { self.meterTcp = nil }
                default: break
                }
            }
            t.start(queue: .main); return
        }
        if case .ready = tcp.state { tcp.send(content: Data([0xdf, 0xd3, 0xd4, 0, 0, 0, 1, 0xdf, 0xd1]), completion: .idempotent) }
    }
    private func drain(_ t: NWConnection) {
        t.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] _, _, done, error in
            if !done && error == nil { self?.drain(t) }
        }
    }
    private func receiveMeters(_ c: NWConnection, _ token: UUID) {
        c.receiveMessage { [weak self] data, _, _, error in
            guard let self = self, self.generation == token else { c.cancel(); return }
            if let data = data, let ch = wingMeters(data) { self.meterCh = ch; self.meterMain = nil; self.meterAt = Date() }
            if error == nil { self.receiveMeters(c, token) }
        }
    }
    private func receive(_ token: UUID) {
        connection?.receiveMessage { [weak self] data, _, _, error in
            guard let self = self, self.generation == token else { return }
            if let data = data, !self.isWing, let m = meterBlob(data) {
                if m.address == self.rtaAddress, m.payload.count >= 4 {
                    let n = min(100, (m.payload.count - 4) / 2)
                    self.rtaBands = (0..<n).map { i in max(-128, Double(Int16(bitPattern: UInt16(m.payload[4 + i * 2]) | UInt16(m.payload[5 + i * 2]) << 8)) / 256) }
                    self.rtaAt = Date()
                } else if m.address == "/meters/2" && self.model == "X32" {
                    let b = m.payload
                    if b.count >= 4 + 24 * 4 {
                        func lin(_ i: Int) -> Any { let v = Double(Float(bitPattern: le32(b, 4 + i * 4))); if v > 1e-6 { return max(-90, 20 * log10(v)) }; return NSNull() }
                        self.meterMain = [lin(22), lin(23)]
                    }
                } else if m.address == "/meters/1" {
                    if self.model == "XR18" { let x = xairMeters(m.payload); self.meterCh = x.ch; self.meterMain = x.main }
                    else { self.meterCh = x32Meters(m.payload) }
                    self.meterAt = Date()
                }
            } else if let data = data, let d = decode(data) {
                if self.isWing {
                    // ",sff"/",sfi": the third item is the value; a bare ",f"/",i" also counts.
                    if self.wing[d.address] == nil, isParam("WING", d.address) {
                        if matches(wingStr, d.address) || d.types == "s" { if let t = d.strings.first { self.values[d.address] = String(t.prefix(256)); self.lastSeen = Date() } }
                        else if let v: Double = d.numbers.count >= 2 ? Optional(d.numbers[1]) : d.numbers.first, v.isFinite { self.values[d.address] = v; self.lastSeen = Date() }
                    } else if let w = self.wing[d.address] {
                        if w.kind == "name" {
                            if let text = d.strings.first { self.values[w.path] = String(text.prefix(16)); self.lastSeen = Date() }
                        } else if let v: Double = d.numbers.count >= 2 ? Optional(d.numbers[1]) : d.numbers.first, v.isFinite {
                            self.values[w.path] = fromWing(w.kind, v); self.lastSeen = Date()
                        }
                    }
                } else if matches(scenePath, d.address) {
                    if let t = d.strings.first { self.values[d.address] = t } else if let v = d.numbers.first { self.values[d.address] = v }
                } else if self.allowed[d.address] == nil, (d.types == "f" || d.types == "i"), isParam(self.model, d.address), let v = d.numbers.first, v.isFinite {
                    self.values[d.address] = v; self.lastSeen = Date()
                } else if self.allowed[d.address] == "s", d.types == "s", let text = d.strings.first {
                    self.values[d.address] = String(text.prefix(16)); self.lastSeen = Date()
                } else if (d.types == "f" || d.types == "i"), self.allowed[d.address] == d.types, let v = d.numbers.first, v.isFinite, v >= 0, v <= 1 {
                    self.values[d.address] = v; self.lastSeen = Date()
                }
            }
            if let error = error { self.fail(error.localizedDescription); return }
            self.receive(token)
        }
    }
    private func readMissing(_ token: UUID, attempt: Int) {
        guard generation == token else { return }
        let missing = allowed.keys.filter { values[$0] == nil }.sorted()
        if missing.isEmpty {
            ready = true; keepAlive()
            heartbeat = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.keepAlive() }
            let reply = connectReply; connectReply = nil; reply?(.success(snapshot())); return
        }
        guard attempt < 3 else { fail("Estado incompleto (\(values.count)/\(allowed.count)). Reconecta."); return }
        for (i, path) in missing.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.005) { [weak self] in
                guard let self = self, self.generation == token else { return }; self.query(path)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(missing.count) * 0.005 + 0.4) { [weak self] in self?.readMissing(token, attempt: attempt + 1) }
    }
}
