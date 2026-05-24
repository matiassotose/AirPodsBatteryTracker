//
//  AirPodsBatteryTrackerApp.swift
//  AirPodsBatteryTracker
//
//  Created by Matias Soto Sepulveda on 23-05-26.
//

import SwiftUI

@main
struct AirPodsBatteryTrackerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: AirPodsBatteryViewModel(provider: BatteryProviderFactory.make()))
        }
    }
}
