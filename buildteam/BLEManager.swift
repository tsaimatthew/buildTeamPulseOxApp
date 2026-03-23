//
//  BLEManager.swift
//  buildteam
//
//  Created by Matthew Tsai on 3/22/26.
//
import Foundation
import CoreBluetooth
import Combine

class BLEManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    
    var centralManager: CBCentralManager!
    var sensorPeripheral: CBPeripheral?
    
    // --- Published UI Data ---
    @Published var ppgData: [DataPoint] = []
    @Published var spo2Data: [DataPoint] = []
    @Published var currentBPM: Double = 0.0
    @Published var currentSpO2: Double = 0.0
    
    @Published var discoveredDevices: [DiscoveredDevice] = []
    @Published var isConnected: Bool = false
    
    // --- UUIDs ---
    let plxServiceUUID = CBUUID(string: "1822")
    let plxCharacteristicUUID = CBUUID(string: "2A5F")
    
    //TODO: CHANGEME
    let rawDataServiceUUID = CBUUID(string: "f10cae14-7337-4372-9154-e1fd14b6b725")
    let ppgCharacteristicUUID = CBUUID(string: "92dce908-b66d-4fa4-902d-99d74266e74c")
    
    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
    }
    
    // MARK: - CoreBluetooth Delegate Methods
    
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            print("Bluetooth is On. Scanning...")
            centralManager.scanForPeripherals(withServices: [plxServiceUUID, rawDataServiceUUID], options: nil)
        } else {
            print("Bluetooth is turned off.")
        }
    }
    
    // 1. Discover Devices (Builds the list for the Scanner screen)
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        let deviceName = peripheral.name ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? "Unknown Device"
        
        // Prevent duplicates in the scanner list
        if !discoveredDevices.contains(where: { $0.id == peripheral.identifier }) {
            let newDevice = DiscoveredDevice(
                id: peripheral.identifier,
                peripheral: peripheral,
                name: deviceName,
                rssi: RSSI.intValue
            )
            
            DispatchQueue.main.async {
                self.discoveredDevices.append(newDevice)
            }
        }
    }
    
    // 2. Custom function called when a user taps a device in the UI
    func connect(to device: DiscoveredDevice) {
        centralManager.stopScan()
        self.sensorPeripheral = device.peripheral
        centralManager.connect(device.peripheral, options: nil)
    }
    
    // 3. Connected!
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        print("Connected!")
        
        DispatchQueue.main.async {
            self.isConnected = true // Triggers the UI to switch to the Dashboard
        }
        
        peripheral.delegate = self
        peripheral.discoverServices([plxServiceUUID, rawDataServiceUUID])
    }
    
    // 4. Disconnected (Handles manual disconnects or dropped signals)
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        print("Disconnected!")
        
        DispatchQueue.main.async {
            self.isConnected = false // Kicks the user back to the Scanner
            self.discoveredDevices.removeAll()
            self.ppgData.removeAll()
            self.spo2Data.removeAll()
        }
        
        // Start scanning again automatically
        centralManager.scanForPeripherals(withServices: [plxServiceUUID, rawDataServiceUUID], options: nil)
    }
    
    // 5. Discover Services
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services {
            if service.uuid == plxServiceUUID {
                peripheral.discoverCharacteristics([plxCharacteristicUUID], for: service)
            } else if service.uuid == rawDataServiceUUID {
                peripheral.discoverCharacteristics([ppgCharacteristicUUID], for: service)
            }
        }
    }
    
    // 6. Discover Characteristics & Subscribe
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics {
            if characteristic.uuid == plxCharacteristicUUID || characteristic.uuid == ppgCharacteristicUUID {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }
    
    // 7. Receive & Parse Live Data
    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        let now = Date()
        
        DispatchQueue.main.async {
            // -- Handle Pulse Ox Data (5 Bytes) --
            if characteristic.uuid == self.plxCharacteristicUUID && data.count >= 5 {
                let spo2Value = Double(UInt16(data[1]) | (UInt16(data[2]) << 8))
                let prValue = Double(UInt16(data[3]) | (UInt16(data[4]) << 8))
                
                self.currentSpO2 = spo2Value
                self.currentBPM = prValue
                self.spo2Data.append(DataPoint(timestamp: now, value: spo2Value))
            }
            
            // -- Handle Raw PPG Data (2 Bytes) --
            else if characteristic.uuid == self.ppgCharacteristicUUID && data.count == 2 {
                let rawPpg = Double(UInt16(data[0]) | (UInt16(data[1]) << 8))
                self.ppgData.append(DataPoint(timestamp: now, value: rawPpg))
            }
            
            // -- Keep only the last 5 seconds --
            let fiveSecondsAgo = now.addingTimeInterval(-5)
            self.ppgData.removeAll(where: { $0.timestamp < fiveSecondsAgo })
            self.spo2Data.removeAll(where: { $0.timestamp < fiveSecondsAgo })
        }
    }
}
