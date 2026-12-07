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
private func decode(_ data: Data) -> (String, String, Double)? {
    let bytes = [UInt8](data); var offset = 0
    func string() -> String? {
        guard offset < bytes.count, let end = bytes[offset...].firstIndex(of: 0) else { return nil }
        let result = String(bytes: bytes[offset..<end], encoding: .utf8)
        offset = ((end + 4) / 4) * 4; return result
    }
    guard let address = string(), let type = string(), [",f", ",i"].contains(type), offset + 4 <= bytes.count else { return nil }
    let bits = bytes[offset..<offset+4].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
    let value = type == ",f" ? Double(Float(bitPattern: bits)) : Double(Int32(bitPattern: bits))
    guard value.isFinite, value >= 0, value <= 1 else { return nil }
    return (address, String(type.dropFirst()), value)
}

final class NativeMixer {
    typealias Reply = (Result<[String: Any], Error>) -> Void
    private var connection: NWConnection?
    private var generation = UUID()
    private var values: [String: Double] = [:]
    private var allowed: [String: String] = [:]
    private var model = "X32"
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
            guard let model = data["model"] as? String, ["X32", "XR18"].contains(model), let ip = data["ip"] as? String, privateIP(ip) else { reply(.failure(failure("Modelo o IPv4 privada inválidos"))); return }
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
                let path = item["path"] as! String
                transmit(packet(path, item["value"] as? Double, item["type"] as! String)); query(path)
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
        let channels = model == "X32" ? 32 : 16, buses = model == "X32" ? 16 : 6
        for i in 1...channels {
            let base = String(format: "/ch/%02d/mix", i)
            allowed[base + "/fader"] = "f"; allowed[base + "/on"] = "i"; allowed[base + "/pan"] = "f"
            for j in 1...buses { allowed[base + String(format: "/%02d/level", j)] = "f" }
        }
        for j in 1...buses {
            let base = model == "X32" ? String(format: "/bus/%02d/mix", j) : "/bus/\(j)/mix"
            allowed[base + "/fader"] = "f"; allowed[base + "/on"] = "i"
        }
        let main = model == "X32" ? "/main/st/mix" : "/lr/mix"
        allowed[main + "/fader"] = "f"; allowed[main + "/on"] = "i"
        let token = generation
        let conn = NWConnection(host: NWEndpoint.Host(ip), port: NWEndpoint.Port(rawValue: model == "X32" ? 10023 : 10024)!, using: .udp)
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
    private func query(_ path: String) { transmit(packet(path)) }
    private func receive(_ token: UUID) {
        connection?.receiveMessage { [weak self] data, _, _, error in
            guard let self = self, self.generation == token else { return }
            if let data = data, let (path, type, value) = decode(data), self.allowed[path] == type {
                self.values[path] = value; self.lastSeen = Date()
            }
            if let error = error { self.fail(error.localizedDescription); return }
            self.receive(token)
        }
    }
    private func readMissing(_ token: UUID, attempt: Int) {
        guard generation == token else { return }
        let missing = allowed.keys.filter { values[$0] == nil }.sorted()
        if missing.isEmpty {
            ready = true; query("/xremote")
            heartbeat = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                self.query("/xremote"); self.query(self.model == "X32" ? "/main/st/mix/fader" : "/lr/mix/fader")
            }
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
