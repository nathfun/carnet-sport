import SwiftUI
import MetalKit
import simd

// MARK: - Le mannequin 3D : un corps qui tourne, onze muscles qui s'allument
//
// Un volume et une photo par angle (huit en tout). En tournant, on passe continûment d'un couple au suivant.
// Forme de départ : MakeHuman (CC0). Fichiers : Mannequin/mannequin.bin (volumes, contours des muscles) et mannequin.jpg (les huit vues).

/// Prêt à poser n'importe où : `V3Mannequin(lit: ["Pecs": .orange])`. Chaque muscle a sa couleur, on tourne le corps du doigt.
struct V3Mannequin: View {
    var lit: [String: Color]
    /// Le muscle à montrer : le corps se tourne vers lui.
    var facing: String? = nil
    /// Un muscle touché, ou nil quand on touche à côté.
    var onTap: ((String?) -> Void)? = nil
    @StateObject private var body3D = V3Body3D()
    var body: some View {
        ZStack {
            if body3D.failed { BodyPair(muscles: Array(lit.keys), height: 180) }
            V3BodyCanvas(body3D: body3D).allowsHitTesting(false)
            V3BodyTouch(body3D: body3D)
        }
        .onAppear { body3D.light(lit); if let facing { body3D.face(facing) } }
        .onChange(of: lit) { _, v in body3D.light(v) }
        .onChange(of: facing) { _, v in if let v { body3D.face(v) } }
        .background { Color.clear.onAppear { body3D.onTap = onTap } }
    }
}

extension V3Palette {
    /// La couleur d'un muscle allumé sur le mannequin.
    var muscle: Color {
        switch self {
        case .orange: return Color(red: 1, green: 0.48, blue: 0.18)
        case .rouge: return Color(red: 1, green: 0.32, blue: 0.21)
        case .bleu: return Color(red: 0.07, green: 0.79, blue: 0.71)
        case .rose: return Color(red: 1, green: 0.35, blue: 0.74)
        case .or: return Color(red: 1, green: 0.68, blue: 0.2)
        case .carbone: return Color(red: 1, green: 0.35, blue: 0.21)
        }
    }
}

// MARK: - Ce qui est chargé une fois

final class V3BodyAsset {
    static let groups = ["Pecs", "Dos", "Épaules", "Biceps", "Triceps", "Quadriceps", "Ischios", "Fessiers", "Mollets", "Abdos", "Avant-bras"]
    let device: MTLDevice, queue: MTLCommandQueue, bodyPipe: MTLRenderPipelineState, shadowPipe: MTLRenderPipelineState
    let depthOn: MTLDepthStencilState, depthOff: MTLDepthStencilState, sampler: MTLSamplerState
    let n: Int, indexCount: Int, indices: MTLBuffer
    let pos: [MTLBuffer], nor: [MTLBuffer], uv: [MTLBuffer], vis: MTLBuffer, pairs: MTLBuffer, zones: MTLBuffer
    let skin: MTLTexture, masks: [MTLTexture], yaws: [Float], step: SIMD2<Float>

    /// Partagé tant qu'un mannequin est à l'écran, libéré ensuite.
    @MainActor private static weak var shared: V3BodyAsset?
    @MainActor private static var loading: Task<V3BodyAsset?, Never>?
    @MainActor static func get() async -> V3BodyAsset? {
        if let shared { return shared }
        if loading == nil { loading = Task.detached(priority: .userInitiated) { V3BodyAsset() } }
        let a = await loading?.value
        shared = a; loading = nil
        return a
    }

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let url = Bundle.main.url(forResource: "mannequin", withExtension: "bin"), let packed = NSData(contentsOf: url),
              let raw = try? packed.decompressed(using: .lzma) as Data,
              let photo = Bundle.main.url(forResource: "mannequin", withExtension: "jpg"),
              let src = CGImageSourceCreateWithURL(photo as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
              let lib = try? device.makeLibrary(source: Self.shader, options: nil) else { return nil }
        self.device = device; self.queue = queue
        func pipe(_ v: String, _ f: String, blend: Bool) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: v); d.fragmentFunction = lib.makeFunction(name: f)
            d.rasterSampleCount = 4; d.depthAttachmentPixelFormat = .depth32Float
            let c = d.colorAttachments[0]!
            c.pixelFormat = .bgra8Unorm
            if blend { c.isBlendingEnabled = true; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha }
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        guard let bp = pipe("bodyV", "bodyF", blend: false), let sp = pipe("shadowV", "shadowF", blend: true) else { return nil }
        bodyPipe = bp; shadowPipe = sp
        let dd = MTLDepthStencilDescriptor(); dd.depthCompareFunction = .less; dd.isDepthWriteEnabled = true
        let sd = MTLSamplerDescriptor(); sd.minFilter = .linear; sd.magFilter = .linear; sd.mipFilter = .linear; sd.maxAnisotropy = 4
        guard let on = device.makeDepthStencilState(descriptor: dd), let off = device.makeDepthStencilState(descriptor: MTLDepthStencilDescriptor()),
              let sam = device.makeSamplerState(descriptor: sd), raw.count > 252 else { return nil }
        depthOn = on; depthOff = off; sampler = sam

        // En-tête : 15 entiers puis 8 appareils photo de 6 nombres.
        let head = raw.withUnsafeBytes { b in (0..<15).map { Int(b.loadUnaligned(fromByteOffset: $0 * 4, as: Int32.self)) } }
        let cams = raw.withUnsafeBytes { b in (0..<48).map { b.loadUnaligned(fromByteOffset: 60 + $0 * 4, as: Float.self) } }
        let n = head[0], quads = head[1], L = head[2], HA = head[3], Y0 = head[4], mw = head[5], mh = head[6]
        guard n > 0, raw.count == 252 + n * 48 + quads * 8 + n * 8 + n * 64 + n * 8 + n * 12 + mw * mh * 11 else { return nil }
        self.n = n; indexCount = quads * 6
        step = SIMD2(127 / 6 / Float(8 * L), 127 / 6 / Float(HA))

        var o = 252
        func take(_ k: Int) -> Int { defer { o += k }; return o }
        let oPos = take(n * 48), oFace = take(quads * 8), oVis = take(n * 8), oPair = take(n * 64), oDec = take(n * 8), oZone = take(n * 12), oMask = take(mw * mh * 11)
        func shared(_ size: Int) -> MTLBuffer? { device.makeBuffer(length: size, options: .storageModeShared) }
        guard let ib = shared(quads * 24), let vb = shared(n * 8), let pb = shared(n * 64), let zb = shared(n * 12) else { return nil }
        var P: [MTLBuffer] = [], N: [MTLBuffer] = [], U: [MTLBuffer] = []
        for _ in 0..<8 { guard let a = shared(n * 12), let b = shared(n * 12), let c = shared(n * 8) else { return nil }; P.append(a); N.append(b); U.append(c) }
        raw.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            let base = b.baseAddress!
            memcpy(vb.contents(), base + oVis, n * 8); memcpy(pb.contents(), base + oPair, n * 64); memcpy(zb.contents(), base + oZone, n * 12)
            let ix = ib.contents().bindMemory(to: UInt32.self, capacity: quads * 6)
            for q in 0..<quads {
                func v(_ k: Int) -> UInt32 { UInt32(b.loadUnaligned(fromByteOffset: oFace + q * 8 + k * 2, as: UInt16.self)) }
                let a = v(0), c = v(2)
                ix[q * 6] = a; ix[q * 6 + 1] = v(1); ix[q * 6 + 2] = c; ix[q * 6 + 3] = a; ix[q * 6 + 4] = c; ix[q * 6 + 5] = v(3)
            }
            DispatchQueue.concurrentPerform(iterations: 8) { k in
                let p = P[k].contents().bindMemory(to: Float.self, capacity: n * 3), m = N[k].contents().bindMemory(to: Float.self, capacity: n * 3), u = U[k].contents().bindMemory(to: Float.self, capacity: n * 2)
                for i in 0..<n * 3 { p[i] = Float(b.loadUnaligned(fromByteOffset: oPos + (k * n * 3 + i) * 2, as: Int16.self)) / 3200; m[i] = 0 }
                for t in 0..<quads * 2 {
                    let i = Int(ix[t * 3]) * 3, j = Int(ix[t * 3 + 1]) * 3, l = Int(ix[t * 3 + 2]) * 3
                    let ax = p[j] - p[i], ay = p[j + 1] - p[i + 1], az = p[j + 2] - p[i + 2], bx = p[l] - p[i], by = p[l + 1] - p[i + 1], bz = p[l + 2] - p[i + 2]
                    let x = ay * bz - az * by, y = az * bx - ax * bz, z = ax * by - ay * bx
                    m[i] += x; m[i + 1] += y; m[i + 2] += z; m[j] += x; m[j + 1] += y; m[j + 2] += z; m[l] += x; m[l + 1] += y; m[l + 2] += z
                }
                // Où chaque point du corps se trouve sur la photo k.
                let c = cams[k * 6], pitch = cams[k * 6 + 1], kk = cams[k * 6 + 2], cx = cams[k * 6 + 3], cy = cams[k * 6 + 4], D = cams[k * 6 + 5]
                let co = cos(c), si = sin(c), cp = cos(pitch), sp = sin(pitch), x0 = Float(head[7 + k])
                for i in 0..<n {
                    let X = p[i * 3], Y = p[i * 3 + 1], Z = p[i * 3 + 2]
                    let r = max(sqrt(m[i * 3] * m[i * 3] + m[i * 3 + 1] * m[i * 3 + 1] + m[i * 3 + 2] * m[i * 3 + 2]), 1e-9)
                    m[i * 3] /= r; m[i * 3 + 1] /= r; m[i * 3 + 2] /= r
                    let x = X * co + Z * si, z = -X * si + Z * co, y2 = Y * cp - z * sp, z2 = Y * sp + z * cp, e = kk * D / (D - z2)
                    let dec = Float(b.loadUnaligned(fromByteOffset: oDec + k * n + i, as: Int8.self)) / 6
                    u[i * 2] = (cx + e * x - x0 + 0.5 + Float(k * L)) / Float(8 * L)
                    u[i * 2 + 1] = (cy - e * y2 + dec - Float(Y0) + 0.5) / Float(HA)
                }
            }
        }
        indices = ib; vis = vb; pairs = pb; zones = zb; pos = P; nor = N; uv = U
        let turn = 2 * Float.pi
        yaws = (0..<8).map { k in let y = cams[k * 6].truncatingRemainder(dividingBy: turn), w = y < 0 ? y + turn : y; return k == 0 && w > 5 ? w - turn : w }

        // Les huit vues, lues sans conversion de couleur.
        let w = img.width, h = img.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: img.colorSpace?.model == .rgb ? img.colorSpace! : CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let px = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        var grey = [UInt8](repeating: 0, count: w * h)
        grey.withUnsafeMutableBufferPointer { g in for i in 0..<w * h { g[i] = px[i * 4] } }
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: h, mipmapped: true)
        guard let tex = device.makeTexture(descriptor: td) else { return nil }
        tex.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: grey, bytesPerRow: w)
        if let cb = queue.makeCommandBuffer(), let e = cb.makeBlitCommandEncoder() { e.generateMipmaps(for: tex); e.endEncoding(); cb.commit() }
        skin = tex

        // Onze contours rangés à quatre par image.
        var M: [MTLTexture] = []
        for t in 0..<3 {
            var four = [UInt8](repeating: 0, count: mw * mh * 4)
            raw.withUnsafeBytes { (b: UnsafeRawBufferPointer) -> Void in four.withUnsafeMutableBufferPointer { f in
                for c in 0..<4 where t * 4 + c < 11 {
                    let s = oMask + (t * 4 + c) * mw * mh
                    for y in 0..<mh { var v: UInt8 = 0; for x in 0..<mw { v = v &+ b[s + y * mw + x]; f[(y * mw + x) * 4 + c] = v } }
                }
            } }
            guard let x = device.makeTexture(descriptor: .texture2DDescriptor(pixelFormat: .rgba8Unorm, width: mw, height: mh, mipmapped: false)) else { return nil }
            x.replace(region: MTLRegionMake2D(0, 0, mw, mh), mipmapLevel: 0, withBytes: four, bytesPerRow: mw * 4)
            M.append(x)
        }
        masks = M
    }

    /// Le dessin lui-même. Il est préparé par l'iPhone à l'ouverture, sans outil supplémentaire dans Xcode.
    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct U { float4x4 mvp; float4 a; float4 vd; float4 glow[11]; }; // a : avancement, mélange, pas du recalage
    struct V { float4 p [[position]]; float3 n; float4 x0, x1, x2, v, li; };
    struct Pair { packed_char2 dA, dB; };
    vertex V bodyV(uint i [[vertex_id]], constant U &u [[buffer(0)]],
        const device packed_float3 *pA [[buffer(1)]], const device packed_float3 *pB [[buffer(2)]], const device packed_float3 *nA [[buffer(3)]], const device packed_float3 *nB [[buffer(4)]],
        const device float2 *uA [[buffer(5)]], const device float2 *uB [[buffer(6)]], const device float2 *uC [[buffer(7)]], const device float2 *uD [[buffer(8)]],
        const device uchar *vA [[buffer(9)]], const device uchar *vB [[buffer(10)]], const device uchar *vC [[buffer(11)]], const device uchar *vD [[buffer(12)]],
        const device char *pr [[buffer(13)]], const device uchar *zo [[buffer(14)]], constant uint &n [[buffer(15)]]) {
        V o; float t = u.a.x;
        float2 dA = float2(pr[2*i], pr[2*i+1]) / 127., dB = float2(pr[2*n+2*i], pr[2*n+2*i+1]) / 127.;
        o.x0 = float4(uA[i], uB[i]);
        o.x1 = float4(uA[i] + dA * u.a.zw * 2. * t, uB[i] + dB * u.a.zw * 2. * (1. - t));
        o.x2 = float4(uC[i], uD[i]);
        o.v = float4(vA[i], vB[i], vC[i], vD[i]) / 255.;
        o.li = float4(float(pr[4*n+i]) / 382.5, float(((const device uchar*)pr)[5*n+i]) / 255., float(pr[6*n+i]) / 382.5, float(pr[7*n+i]) / 382.5);
        o.n = normalize(mix(float3(nA[i]), float3(nB[i]), t));
        float g = 0.; for (int k = 0; k < 11; k++) { float z = (float(zo[12*i+k]) - 128.) / 420.; g += u.glow[k].w * (1. - exp(-max(z, 0.) / .09)); }
        o.p = u.mvp * float4(mix(float3(pA[i]), float3(pB[i]), t) + o.n * .02 * min(g, 1.), 1.);
        return o;
    }
    static float3 lit(float3 c, float g, float F, float4 tint, bool shorts, float3 n, float3 vd) {
        float k = tint.w * smoothstep(-.008, .01, F) * (shorts ? smoothstep(.4, .52, g) : 1.);
        if (k < .004) return c;
        float skin = smoothstep(.45, .6, g);
        float om = mix(.62 + .42 * smoothstep(-.1, 1., dot(normalize(n), vd)), clamp((g - .42) / .4, .4, 1.15), skin);
        float3 l = mix(tint.rgb * .86, mix(tint.rgb, float3(1.), .14), .45) * om * mix(.68, 1., smoothstep(0., .06, F));
        return mix(c, l, k);
    }
    fragment float4 bodyF(V i [[stage_in]], constant U &u [[buffer(0)]], texture2d<float> skin [[texture(0)]],
        texture2d<float> m0 [[texture(1)]], texture2d<float> m1 [[texture(2)]], texture2d<float> m2 [[texture(3)]], sampler s [[sampler(0)]]) {
        float t = u.a.x, m = u.a.y;
        float4 w = i.v * float4(1. - m, m, 0., 0.); float k = 1. - smoothstep(0., .15, w.x + w.y);
        w.zw = i.v.zw * i.v.zw * .3 * k * k; float e = .09 * k * k + 1e-5, S = w.x + w.y + w.z + w.w + e; w /= S; e /= S;
        float mid = i.li.x * (t - .5);
        float g = w.x * (skin.sample(s, i.x1.xy).r + i.li.x * t) + w.y * (skin.sample(s, i.x1.zw).r - i.li.x * (1. - t))
            + w.z * (skin.sample(s, i.x2.xy).r + i.li.z + mid) + w.w * (skin.sample(s, i.x2.zw).r + i.li.w + mid) + e * (i.li.y + mid);
        float4 q = float4(1. - m, m, 0., 0.) * i.v * i.v * i.v + float4(0., 0., w.zw) * .2 + 1e-5; q /= q.x + q.y + q.z + q.w;
        float3 c = float3(g);
        texture2d<float> M[3] = { m0, m1, m2 };
        for (int j = 0; j < 3; j++) {
            float any = 0.; for (int c4 = 0; c4 < 4 && j * 4 + c4 < 11; c4++) any = max(any, u.glow[j * 4 + c4].w);
            if (any < .003) continue;
            float4 F = (q.x * M[j].sample(s, i.x0.xy, level(0)) + q.y * M[j].sample(s, i.x0.zw, level(0)) + q.z * M[j].sample(s, i.x2.xy, level(0)) + q.w * M[j].sample(s, i.x2.zw, level(0)) - .502) * .607;
            for (int c4 = 0; c4 < 4 && j * 4 + c4 < 11; c4++) { int a = j * 4 + c4; c = lit(c, g, F[c4], u.glow[a], a == 5 || a == 6, i.n, u.vd.xyz); }
        }
        return float4(saturate(c), 1.);
    }
    struct Sh { float4 p [[position]]; float2 q; };
    vertex Sh shadowV(uint i [[vertex_id]], constant U &u [[buffer(0)]]) {
        float2 q = float2(i & 1, i >> 1) * 2. - 1.; Sh o; o.q = q; o.p = u.mvp * float4(q.x * 4.75, -8.12 + q.y * .45, -6., 1.); return o;
    }
    fragment float4 shadowF(Sh i [[stage_in]], constant float &force [[buffer(0)]]) { return float4(0., 0., 0., force * saturate(1. - length(i.q)) * .8); }
    """
}

// MARK: - Le corps à l'écran : angle, élan, muscles allumés

@MainActor
final class V3Body3D: NSObject, ObservableObject, MTKViewDelegate {
    /// Le mannequin ne peut pas s'afficher : la page montre l'ancien dessin.
    @Published private(set) var failed = false
    var onTap: ((String?) -> Void)?
    /// Place réservée en haut et en bas de la vue : le corps se cadre entre les deux.
    var top: CGFloat = 0 { didSet { if top != oldValue { wake() } } }
    var bottom: CGFloat = 0 { didSet { if bottom != oldValue { wake() } } }

    private weak var view: MTKView?
    private var asset: V3BodyAsset?
    private var angle: Float = 0.45, speed: Float = 0, aim: Float?, held = false
    private var now = [SIMD4<Float>](repeating: .zero, count: 11), goal = [SIMD4<Float>](repeating: .zero, count: 11)
    private var last: CFTimeInterval = 0, msaa: MTLTexture?, depth: MTLTexture?, sized = CGSize.zero
    /// L'angle qui montre le mieux chaque muscle.
    private static let best: [String: Float] = ["Pecs": -0.25, "Dos": -3.4, "Épaules": -0.6, "Biceps": -0.35, "Triceps": -3.6, "Quadriceps": -0.3, "Ischios": -3.4, "Fessiers": -3.45, "Mollets": -3.5, "Abdos": -0.2, "Avant-bras": -0.4]

    // Commandes
    func light(_ muscles: [String: Color]) {
        for (k, g) in V3BodyAsset.groups.enumerated() {
            if let c = muscles[g] {
                var r: CGFloat = 0, v: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                UIColor(c).getRed(&r, green: &v, blue: &b, alpha: &a)
                goal[k] = SIMD4(Float(r), Float(v), Float(b), 1)
                if now[k].w < 0.01 { now[k] = SIMD4(goal[k].x, goal[k].y, goal[k].z, now[k].w) }
            } else { goal[k].w = 0 }
        }
        wake()
    }
    func face(_ muscle: String) {
        guard let b = Self.best[muscle] else { return }
        let turn = 2 * Float.pi, a = b + ((angle - b) / turn).rounded() * turn
        speed = 0
        if V3Motion.calm { angle = a; aim = nil } else { aim = a }
        wake()
    }
    fileprivate func grab() { held = true; speed = 0; aim = nil }
    fileprivate func drag(_ dx: CGFloat) { angle += Float(dx) * 0.0095; wake() }
    fileprivate func drop(_ velocity: CGFloat) { held = false; speed = V3Motion.calm ? 0 : Float(velocity) * 0.0095; wake() }
    fileprivate func nudge(_ side: Float) { speed = 0; if V3Motion.calm { angle += side * .pi / 4 } else { aim = (aim ?? angle) + side * .pi / 4 }; wake() }

    // Affichage
    fileprivate func attach(_ v: MTKView) {
        view = v; v.delegate = self
        if asset != nil { wake(); return }
        Task { [weak self] in
            let a = await V3BodyAsset.get()
            guard let self else { return }
            if let a { self.asset = a; self.view?.device = a.device; self.view?.isHidden = false; self.wake()
                self.view?.alpha = 0; UIView.animate(withDuration: 0.35) { self.view?.alpha = 1 }
            } else { self.failed = true }
        }
    }
    fileprivate func wake() { guard asset != nil, let view, view.isPaused else { return }; last = 0; view.isPaused = false }

    /// Une image : fait avancer les mouvements ; renvoie vrai quand plus rien ne bouge.
    private func advance() -> Bool {
        let t = CACurrentMediaTime(), dt = last == 0 ? 1 / 60 : Float(min(t - last, 0.1)); last = t
        func ease(_ k: Float) -> Float { 1 - pow(1 - k, dt * 60) }
        var still = !held
        if !held, speed != 0 { angle += speed * dt; speed *= pow(0.94, dt * 60); if abs(speed) < 0.03 { speed = 0 } else { still = false } }
        if let a = aim { angle += (a - angle) * ease(0.12); if abs(a - angle) < 0.002 { angle = a; aim = nil } else { still = false } }
        for k in 0..<11 {
            let d = goal[k] - now[k]
            if V3Motion.calm || simd_length(d) < 0.004 { now[k] = goal[k] } else {
                // En s'éteignant, un muscle garde sa couleur.
                now[k] += (goal[k].w == 0 ? SIMD4(0, 0, 0, d.w) : d) * ease(0.16); if abs(d.w) > 0.004 || goal[k].w > 0 { still = false }
            }
        }
        return still
    }

    private struct Frame { var u: [Float]; var a: Int; var t: Float; var scale: Float; var cy: Float; var far: Float }
    private func frame(_ asset: V3BodyAsset, _ size: CGSize) -> Frame {
        // Les deux photos qui entourent l'angle.
        let turn = 2 * Float.pi, y0 = asset.yaws[0], r = (angle - y0).truncatingRemainder(dividingBy: turn), a = (r < 0 ? r + turn : r) + y0
        var k = 7; while k > 0, asset.yaws[k] > a { k -= 1 }
        let end = k == 7 ? y0 + turn : asset.yaws[k + 1], t = (a - asset.yaws[k]) / (end - asset.yaws[k]), q = max(0, min(1, (t - 0.12) / 0.76)), m = q * q * (3 - 2 * q)
        // Cadrage : le corps entier entre `top` et `bottom`, sans jamais toucher les bords.
        let H = Float(size.height), W = Float(size.width), up = Float(top), low = H - Float(bottom), room = max(low - up, 80)
        let scale = max(18.2 / room, 8.4 / W), half = tan(Float.pi / 36), dist = H * scale / 2 / half, cy = 0.45 + ((up + low) / 2 - H / 2) * scale
        let c = cos(angle), s = sin(angle), f = 1 / half, near = dist - 12, far = dist + 12
        let P = simd_float4x4(columns: (SIMD4(f * H / W, 0, 0, 0), SIMD4(0, f, 0, 0), SIMD4(0, 0, far / (near - far), -1), SIMD4(0, 0, near * far / (near - far), 0)))
        let T = simd_float4x4(columns: (SIMD4(1, 0, 0, 0), SIMD4(0, 1, 0, 0), SIMD4(0, 0, 1, 0), SIMD4(0, -cy, -dist, 1)))
        let R = simd_float4x4(columns: (SIMD4(c, 0, -s, 0), SIMD4(0, 1, 0, 0), SIMD4(s, 0, c, 0), SIMD4(0, 0, 0, 1)))
        func flat(_ x: simd_float4x4) -> [Float] { [x.columns.0, x.columns.1, x.columns.2, x.columns.3].flatMap { [$0.x, $0.y, $0.z, $0.w] } }
        let rest: [Float] = [t, m, asset.step.x, asset.step.y, -s, 0, c, 0] + now.flatMap { [$0.x, $0.y, $0.z, $0.w] }
        ground = flat(P * T) + rest
        return Frame(u: flat(P * T * R) + rest, a: k, t: t, scale: scale, cy: cy, far: dist)
    }
    private var ground: [Float] = []

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { MainActor.assumeIsolated { wake() } }
    nonisolated func draw(in view: MTKView) { MainActor.assumeIsolated { render(view) } }
    private func render(_ view: MTKView) {
        guard let asset, view.bounds.width > 1, view.bounds.height > 1 else { view.isPaused = true; return }
        // Sans image disponible, on réessaie au prochain tour : la vue ne s'endort qu'après avoir dessiné l'état final.
        guard let out = view.currentDrawable, let cb = asset.queue.makeCommandBuffer() else { return }
        let still = advance()
        defer { if still { view.isPaused = true } }
        encode(asset, view.bounds.size, out.texture, cb)
        cb.present(out); cb.commit()
    }
    func encode(_ asset: V3BodyAsset, _ size: CGSize, _ target: MTLTexture, _ cb: MTLCommandBuffer) {
        let px = CGSize(width: target.width, height: target.height)
        if sized != px {
            func scratch(_ f: MTLPixelFormat) -> MTLTexture? {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: target.width, height: target.height, mipmapped: false)
                d.textureType = .type2DMultisample; d.sampleCount = 4; d.usage = .renderTarget; d.storageMode = asset.device.supportsFamily(.apple1) ? .memoryless : .private
                return asset.device.makeTexture(descriptor: d)
            }
            msaa = scratch(.bgra8Unorm); depth = scratch(.depth32Float); sized = px
        }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = msaa; pass.colorAttachments[0].resolveTexture = target
        pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .multisampleResolve; pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
        pass.depthAttachment.texture = depth; pass.depthAttachment.loadAction = .clear; pass.depthAttachment.storeAction = .dontCare; pass.depthAttachment.clearDepth = 1
        guard let e = cb.makeRenderCommandEncoder(descriptor: pass) else { return }
        let f = frame(asset, size), a = f.a, n = asset.n, len = f.u.count * 4
        func v(_ k: Int) -> Int { (k + 8) % 8 }
        var force: Float = V3C.light ? 0.4 : 1, count = UInt32(n)
        e.setRenderPipelineState(asset.shadowPipe); e.setDepthStencilState(asset.depthOff)
        e.setVertexBytes(ground, length: len, index: 0); e.setFragmentBytes(&force, length: 4, index: 0)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        e.setRenderPipelineState(asset.bodyPipe); e.setDepthStencilState(asset.depthOn); e.setCullMode(.back); e.setFrontFacing(.counterClockwise)
        e.setVertexBytes(f.u, length: len, index: 0); e.setFragmentBytes(f.u, length: len, index: 0)
        for (i, b) in [asset.pos[a], asset.pos[v(a + 1)], asset.nor[a], asset.nor[v(a + 1)], asset.uv[a], asset.uv[v(a + 1)], asset.uv[v(a - 1)], asset.uv[v(a + 2)]].enumerated() { e.setVertexBuffer(b, offset: 0, index: i + 1) }
        for (i, k) in [a, v(a + 1), v(a - 1), v(a + 2)].enumerated() { e.setVertexBuffer(asset.vis, offset: k * n, index: 9 + i) }
        e.setVertexBuffer(asset.pairs, offset: a * n * 8, index: 13); e.setVertexBuffer(asset.zones, offset: 0, index: 14); e.setVertexBytes(&count, length: 4, index: 15)
        e.setFragmentTexture(asset.skin, index: 0); for (i, m) in asset.masks.enumerated() { e.setFragmentTexture(m, index: i + 1) }
        e.setFragmentSamplerState(asset.sampler, index: 0)
        e.drawIndexedPrimitives(type: .triangle, indexCount: asset.indexCount, indexType: .uint32, indexBuffer: asset.indices, indexBufferOffset: 0)
        e.endEncoding()
    }

    // Le muscle sous le doigt
    fileprivate func tap(_ point: CGPoint, in other: UIView) {
        guard let view else { return }
        onTap?(muscle(at: view.convert(point, from: other)))
    }
    func muscle(at p: CGPoint) -> String? {
        guard let asset, let size = view?.bounds.size else { return nil }
        return muscle(at: p, size, asset)
    }
    func muscle(at p: CGPoint, _ size: CGSize, _ asset: V3BodyAsset) -> String? {
        let f = frame(asset, size), c = cos(angle), s = sin(angle), n = asset.n
        // Rayon parti de l'œil, ramené dans le repère du corps.
        func local(_ v: SIMD3<Float>) -> SIMD3<Float> { SIMD3(v.x * c - v.z * s, v.y, v.x * s + v.z * c) }
        let eye = local(SIMD3(0, f.cy, f.far)), dir = local(SIMD3((Float(p.x) - Float(size.width) / 2) * f.scale, -(Float(p.y) - Float(size.height) / 2) * f.scale, -f.far))
        let A = asset.pos[f.a].contents().bindMemory(to: Float.self, capacity: n * 3), B = asset.pos[(f.a + 1) % 8].contents().bindMemory(to: Float.self, capacity: n * 3)
        let ix = asset.indices.contents().bindMemory(to: UInt32.self, capacity: asset.indexCount), z = asset.zones.contents().bindMemory(to: UInt8.self, capacity: n * 12)
        func at(_ i: Int) -> SIMD3<Float> { SIMD3(A[i * 3] + (B[i * 3] - A[i * 3]) * f.t, A[i * 3 + 1] + (B[i * 3 + 1] - A[i * 3 + 1]) * f.t, A[i * 3 + 2] + (B[i * 3 + 2] - A[i * 3 + 2]) * f.t) }
        var near = Float.infinity
        for t in stride(from: 0, to: asset.indexCount, by: 3) {
            let a = at(Int(ix[t])), e1 = at(Int(ix[t + 1])) - a, e2 = at(Int(ix[t + 2])) - a, h = simd_cross(dir, e2), d = simd_dot(e1, h)
            if d < 1e-9 { continue }
            let q = eye - a, u = simd_dot(q, h) / d; if u < 0 || u > 1 { continue }
            let r = simd_cross(q, e1), v = simd_dot(dir, r) / d; if v < 0 || u + v > 1 { continue }
            let k = simd_dot(e2, r) / d; if k > 0, k < near { near = k }
        }
        guard near < .infinity else { return nil }
        let hit = eye + dir * near
        var best: Float = 0.5, found: Int?
        for i in 0..<n {
            let d = simd_distance(at(i), hit); if d >= best { continue }
            var top: UInt8 = 128, g: Int?; for k in 0..<11 where z[i * 12 + k] > top { top = z[i * 12 + k]; g = k }
            if let g { best = d; found = g }
        }
        return found.map { V3BodyAsset.groups[$0] }
    }
}

/// La vue qui dessine le corps. Elle dort dès que plus rien ne bouge.
struct V3BodyCanvas: UIViewRepresentable {
    let body3D: V3Body3D
    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame: .zero, device: nil)
        v.isOpaque = false; v.backgroundColor = .clear; v.colorPixelFormat = .bgra8Unorm; v.framebufferOnly = true
        v.enableSetNeedsDisplay = false; v.isPaused = true; v.isHidden = true; v.isUserInteractionEnabled = false; v.isAccessibilityElement = false
        (v.layer as? CAMetalLayer)?.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        body3D.attach(v)
        return v
    }
    func updateUIView(_ v: MTKView, context: Context) {}
}

/// Le doigt : sur le côté il tourne le corps, vers le haut ou le bas il laisse défiler la page, un toucher choisit un muscle.
struct V3BodyTouch: UIViewRepresentable {
    let body3D: V3Body3D
    func makeUIView(context: Context) -> Pad { let p = Pad(); p.body3D = body3D; return p }
    func updateUIView(_ v: Pad, context: Context) {}

    final class Pad: UIView, UIGestureRecognizerDelegate {
        weak var body3D: V3Body3D?
        private var x: CGFloat = 0
        override init(frame: CGRect) {
            super.init(frame: frame)
            let pan = UIPanGestureRecognizer(target: self, action: #selector(turn)); pan.delegate = self; pan.maximumNumberOfTouches = 1
            addGestureRecognizer(pan); addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
            isAccessibilityElement = true; accessibilityTraits = .adjustable
            accessibilityLabel = "Mannequin en 3D"; accessibilityHint = "Balaie vers le haut ou le bas pour le tourner. Choisis un muscle avec les boutons."
        }
        required init?(coder: NSCoder) { nil }
        override func accessibilityIncrement() { body3D?.nudge(1) }
        override func accessibilityDecrement() { body3D?.nudge(-1) }
        override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let p = g as? UIPanGestureRecognizer else { return true }
            let v = p.velocity(in: self); return abs(v.x) > abs(v.y)
        }
        /// Le défilement attend de savoir si le doigt part sur le côté.
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { other is UIPanGestureRecognizer && other.view is UIScrollView }
        @objc private func turn(_ p: UIPanGestureRecognizer) {
            let t = p.translation(in: self).x
            switch p.state {
            case .began: x = t; body3D?.grab()
            case .changed: body3D?.drag(t - x); x = t
            case .ended: body3D?.drop(p.velocity(in: self).x)
            case .cancelled, .failed: body3D?.drop(0)
            default: break
            }
        }
        @objc private func tap(_ g: UITapGestureRecognizer) { body3D?.tap(g.location(in: self), in: self) }
    }
}
