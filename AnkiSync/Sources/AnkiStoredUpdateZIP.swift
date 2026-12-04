import Foundation

// A deliberately narrow reader for our small, stored-only signed update ZIP.
// Never extracts files to disk or trusts paths; the caller verifies signatures.
enum AnkiStoredUpdateZIP {
    struct Invalid: LocalizedError { var errorDescription: String? { "Incomplete or unsupported universal update ZIP." } }
    static func read(_ data: Data) throws -> [String: Data] {
        guard data.count >= 22, data.count <= 20 * 1024 * 1024 else { throw Invalid() }
        let a = [UInt8](data), end = a.count - 22
        func u16(_ p: Int) -> Int { Int(a[p]) | Int(a[p+1]) << 8 }
        func u32(_ p: Int) -> Int { u16(p) | u16(p+2) << 16 }
        guard u32(end) == 0x06054b50, u16(end+4) == 0, u16(end+6) == 0,
              u16(end+8) == u16(end+10), u16(end+20) == 0 else { throw Invalid() }
        let count = u16(end+10), central = u32(end+16), centralSize = u32(end+12)
        guard count > 0, count <= 16, central <= end, centralSize == end-central else { throw Invalid() }
        var p = 0, result: [String: Data] = [:]
        var offsets: [String: Int] = [:]
        while p < central {
            guard central-p >= 30, u32(p) == 0x04034b50, u16(p+6) & ~0x800 == 0,
                  u16(p+8) == 0, u32(p+18) == u32(p+22) else { throw Invalid() }
            let size = u32(p+22), n = u16(p+26), extra = u16(p+28), start = p+30+n+extra
            guard n > 0, n <= 256, size <= 8*1024*1024, start <= central, size <= central-start,
                  let name = String(bytes: a[(p+30)..<(p+30+n)], encoding: .utf8), result[name] == nil else { throw Invalid() }
            result[name] = Data(a[start..<(start+size)]); offsets[name] = p; p = start+size
        }
        guard p == central, result.count == count else { throw Invalid() }
        // Verify directory records agree with the local entry names and lengths.
        var listed = Set<String>()
        for _ in 0..<count {
            guard end-p >= 46, u32(p) == 0x02014b50, u16(p+8) & ~0x800 == 0, u16(p+10) == 0 else { throw Invalid() }
            let n=u16(p+28), extra=u16(p+30), comment=u16(p+32), next=p+46+n+extra+comment
            guard n>0, n<=256, next<=end,
                  let name=String(bytes:a[(p+46)..<(p+46+n)],encoding:.utf8), listed.insert(name).inserted,
                  let value=result[name], let offset=offsets[name], offset==u32(p+42), value.count==u32(p+20), value.count==u32(p+24) else { throw Invalid() }
            p=next
        }
        guard p==end else { throw Invalid() };return result
    }
}
