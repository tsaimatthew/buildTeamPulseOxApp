//
//  Models.swift
//  buildteam
//
//  Created by Matthew Tsai on 3/22/26.
//
import Foundation
import CoreBluetooth

struct DataPoint: Identifiable {
    let id = UUID()
    let timestamp: Date
    let value: Double
}

struct DiscoveredDevice: Identifiable {
    let id: UUID
    let peripheral: CBPeripheral
    let name: String
    let rssi: Int //signal strength
}
