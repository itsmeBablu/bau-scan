import XCTest
@testable import RoomScanner

final class AppDefaultsTests:XCTestCase {
    func testPhoneAndTabletDefaultsAndSavedChoices() throws {
        for phone in [true,false] {
            let name = "AppDefaultsTests-"+UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName:name))
            defer { defaults.removePersistentDomain(forName:name) }
            AppDefaults.register(in:defaults,isPhone:phone)
            XCTAssertEqual(defaults.string(forKey:"ui.projects.layout"),"list")
            for key in ["ui.houseLibrary.layout","ui.technicalLibrary.layout"] {
                XCTAssertEqual(defaults.string(forKey:key),phone ? "fullWidth" : "grid")
            }
            XCTAssertEqual(defaults.string(forKey:"ui.studioLibrary.layout"),"grid")
            XCTAssertEqual(defaults.string(forKey:"ui.appearance"),"system")
            XCTAssertEqual(defaults.string(forKey:AppLanguage.preferenceKey),"system")
            XCTAssertEqual(defaults.string(forKey:"measurementUnit"),"m")
            XCTAssertEqual(defaults.integer(forKey:"measurementDecimalPlaces"),2)
            defaults.set("dark",forKey:"ui.appearance"); defaults.set("mm",forKey:"measurementUnit")
            AppDefaults.register(in:defaults,isPhone:phone)
            XCTAssertEqual(defaults.string(forKey:"ui.appearance"),"dark")
            XCTAssertEqual(defaults.string(forKey:"measurementUnit"),"mm")
        }
    }
}
