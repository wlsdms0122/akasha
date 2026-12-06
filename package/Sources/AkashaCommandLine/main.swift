//
//  main.swift
//  AkashaCommandLine
//

import Akasha
import Foundation

let command = Command(
    arguments: Array(CommandLine.arguments.dropFirst()),
    environment: ProcessInfo.processInfo.environment
)
let result = command.run {
    Array(try FileHandle.standardInput.readToEnd() ?? Data())
}
FileHandle.standardOutput.write(Data(result.standardOutput.utf8))
FileHandle.standardError.write(Data(result.standardError.utf8))
exit(result.status)
