//
//  ContentView.swift
//  buildteam
//
//  Created by Matthew Tsai on 3/22/26.
//
import SwiftUI
import Charts
import CoreBluetooth

struct ContentView: View {
    @StateObject var bleManager = BLEManager()
    
    var body: some View {
        // Automatically switch screens based on connection status
        if bleManager.isConnected {
            DashboardView(bleManager: bleManager)
        } else {
            ScannerView(bleManager: bleManager)
        }
    }
}

// MARK: - 1. The Scanner Screen
struct ScannerView: View {
    @ObservedObject var bleManager: BLEManager
    
    var body: some View {
        NavigationView {
            ZStack {
                // Show a list of devices if we found any
                List(bleManager.discoveredDevices) { device in
                    Button(action: {
                        bleManager.connect(to: device)
                    }) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(device.name)
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                Text("Tap to connect")
                                    .font(.caption)
                                    .foregroundColor(.blue)
                            }
                            Spacer()
                            // Show signal strength
                            Text("\(device.rssi) dBm")
                                .foregroundColor(device.rssi > -60 ? .green : .orange)
                                .font(.subheadline)
                        }
                        .padding(.vertical, 4)
                    }
                }
                
                // Show a loading spinner if the list is empty
                if bleManager.discoveredDevices.isEmpty {
                    VStack {
                        ProgressView()
                            .scaleEffect(1.5)
                            .padding()
                        Text("Searching for Pulse Ox...")
                            .foregroundColor(.gray)
                    }
                }
            }
            .navigationTitle("Available Devices")
        }
    }
}

// MARK: - 2. The Dashboard Screen (Your Graphs)
struct DashboardView: View {
    @ObservedObject var bleManager: BLEManager
    
    var body: some View {
        VStack(spacing: 20) {
            
            // Header with Disconnect Button
            HStack {
                Text("Live Monitor")
                    .font(.largeTitle)
                    .bold()
                Spacer()
                Button(action: {
                    if let peripheral = bleManager.sensorPeripheral {
                        bleManager.centralManager.cancelPeripheralConnection(peripheral)
                    }
                }) {
                    Text("Disconnect")
                        .foregroundColor(.red)
                        .fontWeight(.semibold)
                }
            }
            .padding(.horizontal)
            .padding(.top)
            
            // --- TOP GRAPH: RAW PPG ---
            VStack(alignment: .leading) {
                Text("Raw PPG Signal")
                    .font(.headline)
                    .foregroundColor(.red)
                
                Chart(bleManager.ppgData) { point in
                    LineMark(
                        x: .value("Time", point.timestamp),
                        y: .value("PPG", point.value)
                    )
                    .foregroundStyle(.red)
                }
                .chartYScale(domain: 0...4096)
                .chartXAxis(.hidden)
                .frame(height: 200)
            }
            .padding(.horizontal)
            
            // --- BOTTOM GRAPH: SpO2 ---
            VStack(alignment: .leading) {
                Text("SpO2 History")
                    .font(.headline)
                    .foregroundColor(.blue)
                
                Chart(bleManager.spo2Data) { point in
                    LineMark(
                        x: .value("Time", point.timestamp),
                        y: .value("SpO2", point.value)
                    )
                    .foregroundStyle(.blue)
                    .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: 80...100)
                .frame(height: 200)
            }
            .padding(.horizontal)
            
            Spacer()
            
            // --- CURRENT VALUES DASHBOARD ---
            HStack(spacing: 40) {
                VStack {
                    Text("BPM")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                    Text("\(Int(bleManager.currentBPM))")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                }
                
                VStack {
                    Text("SpO2")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                    Text("\(Int(bleManager.currentSpO2))%")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                }
            }
            .padding(.bottom, 30)
        }
    }
}
