//
//  PITLINEApp.swift
//  PITLINE
//
//  App entry — delegates immediately to RootShell.
//  Per whitepaper §7.2:2 the entry stays minimal.
//

import SwiftUI

@main
struct PITLINEApp: App {
    var body: some Scene {
        WindowGroup {
            RootShell()
        }
    }
}
