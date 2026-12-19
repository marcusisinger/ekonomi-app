#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import Foundation

/// Tracks external API connection health. Use this to show a status light in the UI.
final class APIStatus: ObservableObject {
    
    @MainActor
    @Published var skatteverket: ConnectionState = .checking
    @MainActor
    @Published var scb: ConnectionState = .checking
    
    private let session: URLSession
    private var skatteTask: Task<Void, Never>?
    private var scbTask: Task<Void, Never>?
    private let checkInterval: TimeInterval = 30_000 // 30s
    
    enum ConnectionState: String {
        case checking = "🟡"
        case healthy = "🟢"
        case unhealthy = "🔴"
    }
    
    init(session: URLSession = .shared) {
        self.session = session
        startPeriodicChecks()
    }
    
    deinit {
        skatteTask?.cancel()
        scbTask?.cancel()
    }
    
    /// Start periodic health checks
    private func startPeriodicChecks() {
        checkSkatteverket()
        checkSCB()
        
        Timer.scheduledTimer(withTimeInterval: checkInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkSkatteverket()
                self?.checkSCB()
            }
        }
    }
    
    /// Check Skatteverket API
    private func checkSkatteverket() {
        skatteTask?.cancel()
        skatteTask = Task { @MainActor in
            let url = URL(string: "https://skatteverket.entryscape.net/rowstore/dataset/c67b320b-ffee-4876-b073-dd9236cd2a99?kommun=STOCKHOLM&%C3%A5r=2025&_limit=1&_offset=0")!
            
            do {
                let (_, response) = try await session.data(from: url)
                if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                    skatteverket = .healthy
                } else {
                    skatteverket = .unhealthy
                }
            } catch {
                skatteverket = .unhealthy
            }
        }
    }
    
    /// Check SCB API
    private func checkSCB() {
        scbTask?.cancel()
        scbTask = Task { @MainActor in
            let url = URL(string: "https://api.scb.se/ov0104/v1/doris/sv/ssd/START/PR/PR0101/PR0101E/Basbeloppet")!
            
            do {
                let (_, response) = try await session.data(from: url)
                if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                    scb = .healthy
                } else {
                    scb = .unhealthy
                }
            } catch {
                scb = .unhealthy
            }
        }
    }
    
    /// Manually check and update status (useful on app launch)
    @MainActor
    func checkAll() async {
        checkSkatteverket()
        checkSCB()
    }
}

#endif
