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
        let bits = type == "i" ? UInt32(value) : Float(value).bitPattern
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

final class NativeMixer {
    typealias Reply = (Result<[String: Any], Error>) -> Void
    private var connection: NWConnection?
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
        let reply = connectReply; connectReply = nil
        reply?(.failure(failure("Conexión cancelada")))
    }
    func handle(_ action: String, _ data: [String: Any], reply: @escaping Reply) {
        switch action {
        case "health": reply(.success(["ok": true]))
        case "state": reply(.success(snapshot()))
        case "disconnect": stop(); reply(.success(["ok": true]))
        case "connect":
            guard connectReply == nil else { reply(.failure(failure("Conexión en curso"))); return }
            guard let model = data["model"] as? String, models[model] != nil, let ip = data["ip"] as? String, privateIP(ip) else { reply(.failure(failure("Modelo o IPv4 privada inválidos"))); return }
            start(model, ip, reply)
        case "set":
            guard connected else { reply(.failure(failure("La consola no responde; reconecta"))); return }
            guard let batch = data["batch"] as? [[String: Any]], batch.count <= 64 else { reply(.failure(failure("Lote inválido"))); return }
            for item in batch {
                guard let path = item["path"] as? String, let type = item["type"] as? String, allowed[path] == type,
                      let value = item["value"] as? Double, value.isFinite, value >= 0, value <= 1,
                      type != "i" || value.rounded() == value else { reply(.failure(failure("Parámetro inválido"))); return }
            }
            for item in batch {
                let path = item["path"] as! String, value = item["value"] as! Double
                if isWing, let w = wingAddress(path) { let (v, t) = toWing(w.kind, value); transmit(packet(w.address, v, t)) }
                else { transmit(packet(path, value, item["type"] as! String)) }
                query(path)
            }
            reply(.success(["sent": batch.count]))
        default: reply(.failure(failure("Operación no disponible")))
        }
    }
    private func privateIP(_ ip: String) -> Bool {
        let parts = ip.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy({ $0 >= "0" && $0 <= "9" }) }) else { return false }
        let a = parts.compactMap { Int($0) }
        guard a.count == 4, a.allSatisfy({ $0 <= 255 }), a[3] > 0, a[3] < 255 else { return false }
        return a[0] == 10 || (a[0] == 192 && a[1] == 168) || (a[0] == 172 && (16...31).contains(a[1]))
    }
    private func start(_ model: String, _ ip: String, _ reply: @escaping Reply) {
        stop(); self.model = model; connectReply = reply; values = [:]; allowed = [:]; lastSeen = .distantPast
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
    private func keepAlive() { transmit(packet(isWing ? "/*s" : "/xremote")); query((models[model]?.main ?? "/main/st/mix") + "/fader") }
    private func receive(_ token: UUID) {
        connection?.receiveMessage { [weak self] data, _, _, error in
            guard let self = self, self.generation == token else { return }
            if let data = data, let d = decode(data) {
                if self.isWing {
                    // ",sff"/",sfi": the third item is the value; a bare ",f"/",i" also counts.
                    if let w = self.wing[d.address] {
                        if w.kind == "name" {
                            if let text = d.strings.first { self.values[w.path] = String(text.prefix(16)); self.lastSeen = Date() }
                        } else if let v: Double = d.numbers.count >= 2 ? Optional(d.numbers[1]) : d.numbers.first, v.isFinite {
                            self.values[w.path] = fromWing(w.kind, v); self.lastSeen = Date()
                        }
                    }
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
