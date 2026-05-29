//
//  PathHelpersTests.swift
//  NativeJavaApplicationStubTests
//

import Testing

@testable import NativeJavaApplicationStub

struct PathHelpersTests {
    @Test func appendingPathComponent_handlesEdgeCases() {
        #expect("/a/b".appending(pathComponent: "c") == "/a/b/c")
        #expect("/a/b/".appending(pathComponent: "c") == "/a/b/c")
        #expect("".appending(pathComponent: "c") == "/c")
        #expect("/a".appending(pathComponent: "") == "/a/")
    }
}
