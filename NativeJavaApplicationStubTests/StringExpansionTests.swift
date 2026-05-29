//
//  StringExpansionTests.swift
//  NativeJavaApplicationStubTests
//

import Testing

@testable import NativeJavaApplicationStub

struct StringExpansionTests {
    @Test func expanding_replacesKnownLeavesUnknownAndHandlesAdjacency() {
        #expect(
            "$A-$LONG_VAR-$B".expanding(
                variables: ["A": "1", "LONG_VAR": "xyz", "B": "999"]
            ) == "1-xyz-999"
        )

        #expect(
            "x-$KNOWN-$MISSING-y".expanding(
                variables: ["KNOWN": "k"]
            ) == "x-k-$MISSING-y"
        )

        #expect(
            "$A$B".expanding(
                variables: ["A": "1", "B": "2"]
            ) == "12"
        )

        #expect(
            "plain text".expanding(
                variables: ["A": "1"]
            ) == "plain text"
        )
    }

    @Test func expanding_respectsVariableNameBoundaries() {
        #expect("$A_1".expanding(variables: ["A_1": "ok"]) == "ok")
        #expect("$a".expanding(variables: ["a": "x"]) == "$a")
        #expect("$Afoo".expanding(variables: ["A": "x"]) == "$Afoo")
        #expect("${A}".expanding(variables: ["A": "x"]) == "${A}")
    }
}
