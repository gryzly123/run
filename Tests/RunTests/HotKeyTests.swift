import AppKit
import Carbon
import RunCore
import SwiftUI
import Testing
@testable import Run

@Suite struct HotKeyTests {
    @Test func defaultIsControlR() {
        #expect(HotKey.default.displayString == "⌃R")
        #expect(HotKey.default.keyEquivalent == KeyEquivalent("r"))
        #expect(HotKey.default.eventModifiers == .control)
    }

    @Test func recordsModifiersInTheOrderMacOSDisplaysThem() throws {
        let hotKey = try #require(HotKey(
            keyCode: UInt16(kVK_ANSI_K),
            modifierFlags: [.command, .shift, .option, .control],
            unmodifiedCharacters: "k"
        ))

        #expect(hotKey.displayString == "⌃⌥⇧⌘K")
        #expect(hotKey.carbonModifiers == UInt32(cmdKey | shiftKey | optionKey | controlKey))
        #expect(hotKey.eventModifiers == [.command, .shift, .option, .control])
    }

    @Test func namesKeysThatHaveNoPrintableCharacter() throws {
        let space = try #require(HotKey(keyCode: UInt16(kVK_Space), modifierFlags: [.option], unmodifiedCharacters: " "))
        #expect(space.displayString == "⌥Space")
        #expect(space.keyEquivalent == .space)

        let upArrow = try #require(HotKey(keyCode: UInt16(kVK_UpArrow), modifierFlags: [.command], unmodifiedCharacters: "\u{F700}"))
        #expect(upArrow.displayString == "⌘↑")
        #expect(upArrow.keyEquivalent == .upArrow)
    }

    @Test func rejectsKeysThatWouldHijackTyping() {
        #expect(HotKey(keyCode: UInt16(kVK_ANSI_R), modifierFlags: [], unmodifiedCharacters: "r") == nil)
        #expect(HotKey(keyCode: UInt16(kVK_ANSI_R), modifierFlags: [.shift], unmodifiedCharacters: "r") == nil)
        #expect(HotKey(keyCode: UInt16(kVK_ANSI_R), modifierFlags: [.command], unmodifiedCharacters: nil) == nil)
    }

    @Test func acceptsFunctionKeysWithoutModifiers() throws {
        let f5 = try #require(HotKey(keyCode: UInt16(kVK_F5), modifierFlags: [.function], unmodifiedCharacters: "\u{F708}"))
        #expect(f5.displayString == "F5")
        #expect(f5.carbonModifiers == 0)
    }

    @Test func settingsPersistTheHotKeyAndReportChanges() {
        let store = InMemoryKeyValueStore()
        let settings = AppSettings(store: store, loginItem: UnavailableLoginItem())
        #expect(settings.hotKey == .default)

        var changeCount = 0
        settings.onHotKeyChange = { changeCount += 1 }
        let optionSpace = HotKey(keyCode: UInt32(kVK_Space), carbonModifiers: UInt32(optionKey), keyCharacter: " ")
        settings.hotKey = optionSpace
        settings.isRecordingHotKey = true

        #expect(changeCount == 2)
        #expect(AppSettings(store: store, loginItem: UnavailableLoginItem()).hotKey == optionSpace)
    }
}

@Suite struct LanguageSettingTests {
    @Test func choosingALanguageOverridesTheSystemLanguageForTheApp() {
        let store = InMemoryKeyValueStore()
        let settings = AppSettings(store: store, loginItem: UnavailableLoginItem())
        #expect(settings.languageCode == nil)

        settings.languageCode = "pl"
        #expect(store.object(forKey: "AppleLanguages") as? [String] == ["pl"])
        #expect(settings.languageCodeAtLaunch == nil)

        let relaunchedSettings = AppSettings(store: store, loginItem: UnavailableLoginItem())
        #expect(relaunchedSettings.languageCode == "pl")
        #expect(relaunchedSettings.languageCodeAtLaunch == "pl")
    }

    @Test func choosingSystemRemovesTheOverride() {
        let store = InMemoryKeyValueStore()
        let settings = AppSettings(store: store, loginItem: UnavailableLoginItem())
        settings.languageCode = "pl"
        settings.languageCode = nil

        #expect(store.object(forKey: "AppleLanguages") == nil)
        #expect(AppSettings(store: store, loginItem: UnavailableLoginItem()).languageCode == nil)
    }

    @Test func offersEveryTranslationWithEnglishFirst() {
        #expect(AppSettings.availableLanguageCodes == ["en", "pl"])
    }
}
