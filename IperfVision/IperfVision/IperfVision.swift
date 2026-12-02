// The Swift Programming Language
// https://docs.swift.org/swift-book
import Ciperf
import SwiftUI
import Foundation


enum TestError: Error {
    case noOutput
    case incorrectOutput
    case JSONDecode
}

@main
struct IperfApp: App {
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .aspectRatio(7.0 / 5.0, contentMode: .fit)
        }
        .defaultSize(width: 700, height: 500)
        .windowResizability(.contentMinSize)
    }
}

struct ContentView: View {

    enum Side: String, CaseIterable, Identifiable {
        case client, server
        var id: Self { self }
    }
    @State private var Bandwidth: Float64 = 0.0
    @State private var isPerformingTask = false
    @State private var selectedSide: Side = .client
    @State private var host: String = ""
    
    var body: some View {
        let baseSize = CGSize(width:700, height:500)
        
        GeometryReader { geo in
            let scale = min(geo.size.width / baseSize.width,
                            geo.size.height / baseSize.height)
            mainContent
                .frame(width: baseSize.width, height: baseSize.height)
                .scaleEffect(scale)
                .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    var mainContent: some View {
        VStack {
            if(selectedSide == Side.server){
                 Button(
                     action: {
                         isPerformingTask = true
                         Task {
                             do { try await Bandwidth = run_server()} catch{print("bruh")}
                             isPerformingTask = false
                         }
                     },
                     label: {
                         Text("START")
                             .padding(.horizontal, 100)
                             .padding(.vertical, 70)
                             .font(.system(size: 46))
                             .background(.pink)
                             .cornerRadius(8)
                     }
                 ).disabled(isPerformingTask)
                    .buttonStyle(.borderless)
            }
            else{
                TextField(
                    "Enter IP or hostname",
                    text: $host
                ).frame(width: 500)
                    .font(Font.system(size:40))
                Button(
                    action: {
                        isPerformingTask = true
                        Task {
                            do { try await Bandwidth = run_client(host: host, )} catch{print("bruh")}
                            isPerformingTask = false
                        }
                    },
                    label: {
                        Text("START")
                            .padding(.horizontal, 100)
                            .padding(.vertical, 70)
                            .font(.system(size: 46))
                            .background(.pink)
                            .cornerRadius(8)
                    }
                ).disabled(isPerformingTask)
                    .buttonStyle(.borderless)
            }
            Picker("", selection: $selectedSide){
                ForEach(Side.allCases) { side in
                    Text(side.rawValue.capitalized)
                        .tag(side)
                }
            }
            .pickerStyle(.segmented)
            .controlSize(.extraLarge)
            .frame(maxWidth: 300)
            Text("Bandwidth: \(Bandwidth, specifier:"%.2f") Mbps")
                .font(.system(size: 46))
        }
        .padding()
    }
}

nonisolated struct Sum_sent: Decodable{
    var bits_per_second: Float64
}
nonisolated struct Sum_received: Decodable{
    var bits_per_second: Float64
}


nonisolated struct End: Decodable{
    let sum_sent: Sum_sent
    let sum_received: Sum_received
}

nonisolated struct Root: Decodable{
    let end: End
}

// What gets written into APV_reading.json (written on the client only)
nonisolated struct APV_reading: Encodable{
    let received_mbps: Float64   // measured by the server (e.g. the Vision Pro)
    let sent_mbps: Float64       // measured by the client (this Mac)
    let server_host: String
    let timestamp: String
}

// Writes the latest result to APV_reading.json in the app's Documents folder.
// Overwrites the file on every run.
nonisolated func write_APV_reading(sent_mbps: Float64, received_mbps: Float64, host: String) {
    let reading = APV_reading(
        received_mbps: received_mbps,
        sent_mbps: sent_mbps,
        server_host: host,
        timestamp: ISO8601DateFormatter().string(from: Date())
    )

    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

    do{
        let data = try encoder.encode(reading)
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = docs.appendingPathComponent("APV_reading.json")
        try data.write(to: fileURL)
        print("Saved reading to \(fileURL.path)")
    } catch{
        print("JSON WRITE ERROR")
    }
}

@concurrent
func run_server() async throws -> Float64 {
    let test = iperf_new_test()
    iperf_defaults(test)
    iperf_set_test_json_output(test, 1)

    let role = "s".utf8.first
    if let unwrap_role = role {
        iperf_set_test_role(test, Int8(unwrap_role))
    } else{
        print("SMTH WRONG LOL")
    }

    iperf_run_server(test)

    // output is first returned as an Optional which requires unwrapping
    // unwrapped_output is a address to actual JSON output
    let output = iperf_get_test_json_output_string(test)
    guard let unwrapped_output = output else {
        print("MISSING OUTPUT")
        throw TestError.noOutput
    }

    let string_output = String(cString: unwrapped_output)
    
    let jsondata = string_output.data(using: .utf8)!
    
    do{
        let decoder = JSONDecoder()
        let root = try decoder.decode(Root.self, from: jsondata)
        let bandwidth = root.end.sum_received.bits_per_second / 1000000
        iperf_free_test(test)
        return bandwidth;
    } catch{
        print("JSON DECODING ERROR")
        throw TestError.JSONDecode
    }
}

@concurrent
func run_client(host: String) async throws -> Float64 {
    let test = iperf_new_test()
    iperf_defaults(test)
    iperf_set_test_json_output(test, 1)
    iperf_set_test_server_hostname( test, host );

    let role = "c".utf8.first
    if let unwrap_role = role {
        iperf_set_test_role(test, Int8(unwrap_role))
    } else{
        print("SMTH WRONG LOL")
    }
    
    iperf_run_client(test)
    
    // output is first returned as an Optional which requires unwrapping
    // unwrapped_output is a address to actual JSON output
    let output = iperf_get_test_json_output_string(test)
    guard let unwrapped_output = output else {
        print("MISSING OUTPUT")
        throw TestError.noOutput
    }

    let string_output = String(cString: unwrapped_output)
    
    let jsondata = string_output.data(using: .utf8)!
    
    do{
        let decoder = JSONDecoder()
        let root = try decoder.decode(Root.self, from: jsondata)
        let bandwidth = root.end.sum_sent.bits_per_second / 1000000
        write_APV_reading(sent_mbps: bandwidth, received_mbps: root.end.sum_received.bits_per_second / 1000000, host: host)
        iperf_free_test(test)
        return bandwidth;
    } catch{
        print("JSON DECODING ERROR")
        throw TestError.JSONDecode
    }
}