#!/usr/bin/env swift
import Foundation

guard CommandLine.arguments.count == 3 else {
    FileHandle.standardError.write(Data(
        "usage: create-icns.swift INPUT.iconset OUTPUT.icns\n".utf8
    ))
    exit(64)
}

let input = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let output = URL(fileURLWithPath: CommandLine.arguments[2])
let elements = [
    ("icp4", "icon_16x16.png"),
    ("ic11", "icon_16x16@2x.png"),
    ("icp5", "icon_32x32.png"),
    ("ic12", "icon_32x32@2x.png"),
    ("ic07", "icon_128x128.png"),
    ("ic13", "icon_128x128@2x.png"),
    ("ic08", "icon_256x256.png"),
    ("ic14", "icon_256x256@2x.png"),
    ("ic09", "icon_512x512.png"),
    ("ic10", "icon_512x512@2x.png"),
]

func bigEndianData(_ value: UInt32) -> Data {
    var value = value.bigEndian
    return Data(bytes: &value, count: MemoryLayout<UInt32>.size)
}

do {
    var chunks = Data()
    for (type, filename) in elements {
        let payload = try Data(contentsOf: input.appendingPathComponent(filename))
        chunks.append(Data(type.utf8))
        chunks.append(bigEndianData(UInt32(payload.count + 8)))
        chunks.append(payload)
    }

    var icon = Data("icns".utf8)
    icon.append(bigEndianData(UInt32(chunks.count + 8)))
    icon.append(chunks)
    try icon.write(to: output, options: .atomic)
} catch {
    FileHandle.standardError.write(Data("could not create icns: \(error)\n".utf8))
    exit(1)
}
