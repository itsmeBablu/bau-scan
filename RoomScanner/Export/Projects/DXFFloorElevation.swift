import Foundation

enum DXFFloorElevation {
    /// Existing plan writers emit local Z=0. Translate only entity coordinate
    /// groups; header values, dimensions and non-coordinate metadata are retained.
    static func applying(_ elevation:Double?,to dxf:String) throws -> String {
        guard let elevation else { return dxf }
        guard elevation.isFinite else { throw CocoaError(.fileWriteInvalidFileName) }
        var lines = dxf.components(separatedBy:"\n"),inside = false
        var i = 0
        while i+1 < lines.count {
            let code = lines[i].trimmingCharacters(in:.whitespacesAndNewlines)
            let value = lines[i+1].trimmingCharacters(in:.whitespacesAndNewlines)
            if code == "2",value == "ENTITIES" { inside = true }
            if code == "0",value == "ENDSEC" { inside = false }
            if inside,["30","31","32","38"].contains(code),let z = Double(value) {
                lines[i+1] = String(format:"%.9f",locale:Locale(identifier:"en_US_POSIX"),z+elevation)
            }
            i += 2
        }
        return lines.joined(separator:"\n")
    }
}
