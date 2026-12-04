//
//  main.swift
//  AkashaCommandLine
//

import Akasha
import Foundation

let result = Command(arguments: Array(CommandLine.arguments.dropFirst())).run {
    Array(try FileHandle.standardInput.readToEnd() ?? Data())
}
FileHandle.standardOutput.write(Data(result.standardOutput.utf8))
exit(result.status)
