//
//  ElaboratorTests.swift
//  WarpYAMLTests
//
//  Created by JSilver on 10/24/26.
//

import Foundation
import Testing
import WarpYAML

/// A closure standing where a procedure type is written takes what its
/// signature leaves out from that type.
@Suite("A closure is completed from its slot")
struct ElaboratorTests {
    // MARK: - Property
    private let sut: YAMLFrontend

    // MARK: - Initializer
    init() throws {
        self.sut = try YAMLFrontend()
    }

    // MARK: - Test
    @Test("a closure handed to the text's own procedure takes its parameter types, returns and failing")
    func anArgumentOfTheTextsOwnProcedure() throws {
        // Given
        let text = """
        name: App
        procedures:
          twice:
            parameters: [ step: "(Int) throws(aborted) -> Int", from: Int ]
            returns: Int
            failing: [ aborted ]
            body:
              - let: once
                value: { call: { procedure: { ref: step }, arguments: [ { ref: from } ] } }
            result: { call: { procedure: { ref: step }, arguments: [ { ref: once } ] } }
          entry:
            access: public
            returns: Int
            failing: [ aborted ]
            result:
              call:
                procedure: twice
                arguments:
                  - { closure: { parameters: [ n: {} ], result: { of: { ref: n }, plus: 1 } } }
                  - 5
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: [ Standard.Numeric.plus ]
        procedures:
          App.entry:
            access: public
            returns: Int
            failing: [ aborted ]
            body:
              - value:
                  return:
                    call:
                      procedure: App.twice
                      arguments:
                        - closure:
                            parameters: [ { name: "n", type: Int } ]
                            returns: Int
                            failing: [ aborted ]
                            body:
                              - value:
                                  return:
                                    call: { procedure: Standard.Numeric.plus, arguments: [ { ref: "n" }, 1 ] }
                        - 5
          App.twice:
            parameters: [ { name: step, type: "(Int) throws(aborted) -> Int" }, { name: from, type: Int } ]
            returns: Int
            failing: [ aborted ]
            body:
              - { let: once, value: { call: { procedure: { ref: step }, arguments: [ { ref: from } ] } } }
              - { value: { return: { call: { procedure: { ref: step }, arguments: [ { ref: once } ] } } } }
        """)
    }

    @Test("a closure at an alias of a procedure type takes the type the alias spells")
    func anAliasIsTheTypeItSpells() throws {
        // Given
        let text = """
        name: App
        types:
          Step: "(Int) throws(aborted) -> Int"
          Hop: "Step?"
        procedures:
          run:
            parameters: [ step: Hop ]
            returns: Int
            result: 0
          entry:
            access: public
            returns: Int
            result:
              call:
                procedure: run
                arguments:
                  - { closure: { parameters: [ n: {} ], result: { ref: n } } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: []
        types:
          App.Hop: "App.Step?"
          App.Step: "(Int) throws(aborted) -> Int"
        procedures:
          App.entry:
            access: public
            returns: Int
            body:
              - value:
                  return:
                    call:
                      procedure: App.run
                      arguments:
                        - closure:
                            parameters: [ { name: "n", type: Int } ]
                            returns: Int
                            failing: [ aborted ]
                            body:
                              - value: { return: { ref: "n" } }
          App.run:
            parameters: [ { name: step, type: App.Hop } ]
            returns: Int
            body:
              - { value: { return: 0 } }
        """)
    }

    @Test("a closure at a type member's spelling takes the procedure type the type member gives")
    func aTypeMembersSpellingIsTheTypeItGives() throws {
        // Given
        let text = """
        name: App
        types:
          Box:
            struct: { item: Int }
            types: { Step: "(Int) -> Int" }
        procedures:
          run:
            parameters: [ step: Box.Step ]
            returns: Int
            result: 0
          entry:
            access: public
            returns: Int
            result:
              call:
                procedure: run
                arguments:
                  - { closure: { parameters: [ n: {} ], result: { ref: n } } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: []
        types:
          App.Box:
            struct: { item: Int }
            types: { Step: "(Int) -> Int" }
        procedures:
          App.entry:
            access: public
            returns: Int
            body:
              - value:
                  return:
                    call:
                      procedure: App.run
                      arguments:
                        - closure:
                            parameters: [ { name: "n", type: Int } ]
                            returns: Int
                            body:
                              - value: { return: { ref: "n" } }
          App.run:
            parameters: [ { name: step, type: App.Box.Step } ]
            returns: Int
            body:
              - { value: { return: 0 } }
        """)
    }

    @Test("a closure at an applied type member of a struct's declaration takes its type under the brackets' types")
    func anAppliedTypeMemberOfAStructsDeclaration() throws {
        // Given
        let text = """
        name: App
        types:
          Wrapper:
            typeParameters: [ T ]
            struct: { item: some T }
            types: { Handler: "(some T) -> Bool" }
        procedures:
          run:
            parameters: [ handler: "Wrapper<Int>.Handler" ]
            returns: Int
            result: 0
          entry:
            access: public
            returns: Int
            result:
              call:
                procedure: run
                arguments:
                  - { closure: { parameters: [ n: {} ], result: true } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: []
        types:
          App.Wrapper:
            typeParameters: [ T ]
            struct: { item: some T }
            types: { Handler: "(some T) -> Bool" }
        procedures:
          App.entry:
            access: public
            returns: Int
            body:
              - value:
                  return:
                    call:
                      procedure: App.run
                      arguments:
                        - closure:
                            parameters: [ { name: "n", type: Int } ]
                            returns: Bool
                            body:
                              - value: { return: true }
          App.run:
            parameters: [ { name: handler, type: "App.Wrapper<Int>.Handler" } ]
            returns: Int
            body:
              - { value: { return: 0 } }
        """)
    }

    @Test("a closure at an applied type member given by a dependency's extension under a head with some T takes its type")
    func anAppliedTypeMemberOfAnExtension() throws {
        // Given
        let written = """
        name: Lib
        types:
          Wrapper: { typeParameters: [ T ], struct: { item: some T } }
        extensions:
          "Wrapper<some T>": { types: { Handler: "(some T) -> Array<some T>" } }
        procedures:
          check:
            access: public
            parameters: [ handler: "Lib.Wrapper<String>.Handler" ]
            returns: Int
            result: 0
        """
        let frontend = try YAMLFrontend().depending(on: [.text(written, module: "Lib")])

        // When
        let document = try frontend.document(from: """
        name: App
        procedures:
          entry:
            access: public
            returns: Int
            result: { call: { procedure: check, arguments: [ { closure: { parameters: [ s: {} ], result: [ { ref: s } ] } } ] } }
        uses: [ Lib ]
        """)

        // Then
        try expectDocument(document, is: """
        warp: "0.1"
        imports: [ Lib.check ]
        procedures:
          App.entry:
            access: public
            returns: Int
            body:
              - value:
                  return:
                    call:
                      procedure: Lib.check
                      arguments:
                        - closure:
                            parameters: [ { name: s, type: String } ]
                            returns: "Array<String>"
                            body: [ { value: { return: [ { ref: s } ] } } ]
        """)
    }

    @Test("a closure at an applied type member whose head does not take the brackets' types is left as written")
    func anAppliedTypeMemberTheHeadDoesNotTake() throws {
        // Given. The type member is given under `Wrapper<Int>`, which does
        // not take `Wrapper<String>`
        let text = """
        name: App
        types:
          Wrapper: { typeParameters: [ T ], struct: { item: some T } }
        extensions:
          "Wrapper<Int>": { types: { Handler: "(Int) -> Bool" } }
        procedures:
          run:
            parameters: [ handler: "Wrapper<String>.Handler" ]
            returns: Int
            result: 0
          entry:
            access: public
            returns: Int
            result:
              call:
                procedure: run
                arguments:
                  - { closure: { parameters: [ n: {} ], result: true } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: []
        types:
          App.Wrapper: { typeParameters: [ T ], struct: { item: some T } }
        extensions:
          "App.Wrapper<Int>": { types: { Handler: "(Int) -> Bool" } }
        procedures:
          App.entry:
            access: public
            returns: Int
            body:
              - value:
                  return:
                    call:
                      procedure: App.run
                      arguments:
                        - closure:
                            parameters: [ { name: "n" } ]
                            body:
                              - value: { return: true }
          App.run:
            parameters: [ { name: handler, type: "App.Wrapper<String>.Handler" } ]
            returns: Int
            body:
              - { value: { return: 0 } }
        """)
    }

    @Test("an alias reached again on the way through leaves the closure as it is written")
    func anAliasReachedAgainLeavesTheClosure() throws {
        // Given
        let text = """
        name: App
        types:
          Loop: "Loop?"
        procedures:
          run:
            parameters: [ step: Loop ]
            returns: Int
            result: 0
          entry:
            access: public
            returns: Int
            result:
              call:
                procedure: run
                arguments:
                  - { closure: { parameters: [ n: {} ], result: { ref: n } } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: []
        types:
          App.Loop: "App.Loop?"
        procedures:
          App.entry:
            access: public
            returns: Int
            body:
              - value:
                  return:
                    call:
                      procedure: App.run
                      arguments:
                        - closure:
                            parameters: [ { name: "n" } ]
                            body:
                              - value: { return: { ref: "n" } }
          App.run:
            parameters: [ { name: step, type: App.Loop } ]
            returns: Int
            body:
              - { value: { return: 0 } }
        """)
    }

    @Test("an alias in what a type member's spelling applies, or in its head, is read as the type it spells", arguments: [
        ("Wrapper<Word>.Run", "Int"),
        ("Wrapper<Int>.Go", "Int"),
        ("Wrapper<Num>.Go", "Int"),
        ("Wrapper<Array<Word>>.Deep", "Int"),
        ("Wrapper<Words>.Deep", "Int"),
        ("Wrapper<(Num) -> Word>.Call", "Int"),
        ("Wrapper<Wrapper<Word>.Item>.Run", "Int"),
        ("Wrapper<Wrapper<Step>.Item>.Item", "Int"),
        ("Wrapper<Word>.Handler", "Word"),
        ("Pair<Word, String>.Same", "Word"),
        ("Shelf<Sack>.Each", "Bag.Item"),
        ("Rack<Crate>.Key", "Bag.Item"),
        ("Array<Wrapper<Word>.Run>", "Int")
    ])
    func anAliasUnderAHeadIsTheTypeItSpells(slot: String, type: String) throws {
        try expectFilled(at: slot, with: type)
    }

    @Test("a type parameter within a head is the type standing there, and a bare head takes every type", arguments: [
        ("Wrapper<Array<String>>.Nest", "String"),
        ("Wrapper<Array<Word>>.Nest", "Word"),
        ("Wrapper<Words>.Nest", "String"),
        ("Wrapper<Dictionary<Word, Array<Num>>>.Deeper", "Num"),
        ("Wrapper<Step>.Taking", "Int"),
        ("Wrapper<Int?>.Maybe", "Int"),
        ("Wrapper<Pair<String, Int>>.Paired", "String"),
        ("Wrapper<Wrapper<Word>.Boxed>.Twice", "Word"),
        ("Pair<Words, String>.Lined", "String"),
        ("Wrapper<String>.Plain", "Int"),
        ("Array<Word>.Every", "Int")
    ])
    func aHeadTakesTheTypeStandingInIt(slot: String, type: String) throws {
        try expectFilled(at: slot, with: type)
    }

    @Test("a slot whose head does not take what it applies, or whose alias a used module does not declare, leaves the closure", arguments: [
        "Wrapper<Int>.Run",
        "Pair<Word, Int>.Same",
        "Wrapper<String>.Nest",
        "Wrapper<Pair<String, String>>.Paired",
        "Pair<Words, Int>.Lined",
        "Wrapper<String>.Knot",
        "Wrapper<Other.Str>.Run",
        "Other.Step"
    ])
    func aSlotNoAliasReadsLeavesTheClosure(slot: String) throws {
        // Given
        let sut = try depending(onASlotOf: slot)
        let closure = "{ closure: { parameters: [ n: {} ], result: 7 } }"

        // When
        let document = try sut.document(from: Self.asking(closure))

        // Then
        try expectDocument(document, is: """
        warp: "0.1"
        imports: [ Lib.ask ]
        procedures:
          App.entry:
            access: public
            returns: Int
            body:
              - value:
                  return:
                    call:
                      procedure: Lib.ask
                      arguments:
                        - closure: { parameters: [ { name: "n" } ], body: [ { value: { return: 7 } } ] }
        """)
    }

    @Test("a position whose alias names the callee's type parameter is left to the closure", arguments: [
        ("Wrapper<some T>.Handler", "returns: Int, "),
        ("Wrapper<some T>.Handler?", "returns: Int, "),
        ("Wrapper<some T>.Mapper", ""),
        ("Wrapper<Array<some U>>.Nest", "returns: Int, "),
        ("Shelf<some C: Container>.Each", "returns: Int, "),
        ("Wrapper<Wrapper<some T>.Handler>.Item", "returns: Int, ")
    ])
    func anAliasNamingTheCalleesTypeParameterIsLeft(slot: String, returns: String) throws {
        // Given. The text's own procedure has type parameters of those names
        let sut = try depending(onASlotOf: slot)

        // When
        let document = try sut.document(from: """
        name: App
        uses: [ Lib ]
        procedures:
          entry:
            parameters: [ t: some T, u: some U, c: some C ]
            returns: Int
            result: { call: { procedure: ask, arguments: [ { closure: { parameters: [ n: {} ], result: 7 } } ] } }
        """)

        // Then
        try expectDocument(document, is: """
        warp: "0.1"
        imports: [ Lib.ask ]
        procedures:
          App.entry:
            parameters: [ { name: t, type: some T }, { name: u, type: some U }, { name: c, type: some C } ]
            returns: Int
            body:
              - value:
                  return:
                    call:
                      procedure: Lib.ask
                      arguments:
                        - closure: { parameters: [ { name: "n" } ], \(returns)body: [ { value: { return: 7 } } ] }
        """)
    }

    @Test("a closure bound at an alias naming its own procedure's type parameter takes it")
    func anAliasNamingTheProceduresOwnTypeParameterIsTaken() throws {
        // Given
        let sut = try depending(onASlotOf: "Int")

        // When
        let document = try sut.document(from: """
        name: App
        uses: [ Lib ]
        procedures:
          entry:
            parameters: [ t: some T ]
            body: [ { let: step, type: Wrapper<some T>.Mapper, value: { closure: { parameters: [ n: {} ], result: { ref: n } } } } ]
        """)

        // Then
        try expectDocument(document, is: """
        warp: "0.1"
        imports: [ Lib.Wrapper, Lib.Wrapper.Mapper ]
        procedures:
          App.entry:
            parameters: [ { name: t, type: some T } ]
            body:
              - let: step
                type: Lib.Wrapper<some T>.Mapper
                value:
                  closure:
                    parameters: [ { name: "n", type: some T } ]
                    returns: some T
                    body: [ { value: { return: { ref: "n" } } } ]
        """)
    }

    @Test("a body handed to a dependency's procedure takes the slot's marks, and the types it takes are imported")
    func aBodyHandedToADependencysProcedure() throws {
        // Given
        let written = """
        name: Lib
        types:
          Run: { struct: { id: String } }
        procedures:
          invoke:
            access: public
            parameters: [ body: "isolated (Lib.Run) throws -> String" ]
            returns: String
            failing: anything
            result: { call: { procedure: { ref: body }, arguments: [ { struct: { id: r1 } } ] } }
        """
        let frontend = try YAMLFrontend().depending(on: [.text(written, module: "Lib")])

        // When
        let document = try frontend.document(from: """
        name: App
        procedures:
          entry:
            access: public
            returns: String
            failing: anything
            result: { call: { procedure: invoke, arguments: { body: { closure: { parameters: [ run: {} ], result: { ref: run.id } } } } } }
        uses: [ Lib ]
        """)

        // Then
        try expectDocument(document, is: """
        warp: "0.1"
        imports: [ Lib.Run, Lib.invoke ]
        procedures:
          App.entry:
            access: public
            returns: String
            failing: anything
            body:
              - value:
                  return:
                    call:
                      procedure: Lib.invoke
                      arguments:
                        - closure:
                            isolated: true
                            parameters: [ { name: run, type: Lib.Run } ]
                            returns: String
                            failing: anything
                            body: [ { value: { return: { ref: run.id } } } ]
        """)
    }

    @Test("a fan-out piece writing its returns keeps them, and one leaving them is left without, for the build to refuse")
    func aFanOutPieceLeavesItsGenericReturns() throws {
        // Given
        let written = """
        procedures:
          main:
            access: public
            returns: "Dictionary<String, Int>"
            failing: [concurrent_failed]
            result:
              call:
                procedure: Standard.Concurrent.allKeyed
                arguments:
                  - dictionary:
                      - [left, { closure: { RETURNS result: 1 } }]
                      - [right, { closure: { RETURNS result: 2 } }]
        """

        // When / Then
        try expectDocument(try sut.document(from: written.replacingOccurrences(of: "RETURNS", with: "returns: Int,")), is: """
        warp: "0.1"
        imports: [ Standard.Concurrent.allKeyed ]
        procedures:
          main:
            access: public
            returns: "Dictionary<String, Int>"
            failing: [ concurrent_failed ]
            body:
              - value:
                  return:
                    call:
                      procedure: Standard.Concurrent.allKeyed
                      arguments:
                        - dictionary:
                            - [ left, { closure: { isolated: true, returns: Int, failing: anything, body: [ { value: { return: 1 } } ] } } ]
                            - [ right, { closure: { isolated: true, returns: Int, failing: anything, body: [ { value: { return: 2 } } ] } } ]
        """)
        try expectDocument(try sut.document(from: written.replacingOccurrences(of: "RETURNS", with: "")), is: """
        warp: "0.1"
        imports: [ Standard.Concurrent.allKeyed ]
        procedures:
          main:
            access: public
            returns: "Dictionary<String, Int>"
            failing: [ concurrent_failed ]
            body:
              - value:
                  return:
                    call:
                      procedure: Standard.Concurrent.allKeyed
                      arguments:
                        - dictionary:
                            - [ left, { closure: { isolated: true, failing: anything, body: [ { value: { return: 1 } } ] } } ]
                            - [ right, { closure: { isolated: true, failing: anything, body: [ { value: { return: 2 } } ] } } ]
        """)
    }

    @Test("a position naming the callee's type parameter is left to the closure")
    func aGenericPositionIsLeft() throws {
        // Given
        let text = """
        procedures:
          main:
            access: public
            returns: Array<Int>
            result:
              call:
                procedure: Standard.Collection.map
                arguments:
                  - [ a, b ]
                  - { closure: { parameters: [ item: {} ], returns: Int, result: 1 } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: [ Standard.Collection.map ]
        procedures:
          main:
            access: public
            returns: "Array<Int>"
            body:
              - value:
                  return:
                    call:
                      procedure: Standard.Collection.map
                      arguments:
                        - [ a, b ]
                        - closure:
                            const: true
                            isolated: true
                            parameters: [ { name: item } ]
                            returns: Int
                            body: [ { value: { return: 1 } } ]
        """)
    }

    @Test("a closure bound by a let, a var and a module variable writing a procedure type takes it")
    func aNameWritingAProcedureType() throws {
        // Given
        let text = """
        var:
          double: { type: "(Int) -> Int", value: { closure: { parameters: [ n: {} ], result: { of: { ref: n }, times: 2 } } } }
        procedures:
          main:
            access: public
            returns: Array<Int>
            body:
              - let: add
                type: "(Int) -> Int"
                value: { closure: { parameters: [ n: {} ], result: { of: { ref: n }, plus: 1 } } }
              - var: square
                type: "(Int) -> Int"
                value: { closure: { parameters: [ n: {} ], result: { of: { ref: n }, times: { ref: n } } } }
            result:
              - { call: { procedure: { ref: add }, arguments: [ 3 ] } }
              - { call: { procedure: { ref: square }, arguments: [ 3 ] } }
              - { call: { procedure: { ref: double }, arguments: [ 3 ] } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: [ Standard.Numeric.plus, Standard.Numeric.times ]
        var:
          double:
            type: "(Int) -> Int"
            value:
              closure:
                parameters: [ { name: "n", type: Int } ]
                returns: Int
                body:
                  - value: { return: { call: { procedure: Standard.Numeric.times, arguments: [ { ref: "n" }, 2 ] } } }
        procedures:
          main:
            access: public
            returns: "Array<Int>"
            body:
              - let: add
                type: "(Int) -> Int"
                value:
                  closure:
                    parameters: [ { name: "n", type: Int } ]
                    returns: Int
                    body:
                      - value:
                          return: { call: { procedure: Standard.Numeric.plus, arguments: [ { ref: "n" }, 1 ] } }
              - var: square
                type: "(Int) -> Int"
                value:
                  closure:
                    parameters: [ { name: "n", type: Int } ]
                    returns: Int
                    body:
                      - value:
                          return:
                            call: { procedure: Standard.Numeric.times, arguments: [ { ref: "n" }, { ref: "n" } ] }
              - value:
                  return:
                    - { call: { procedure: { ref: add }, arguments: [ 3 ] } }
                    - { call: { procedure: { ref: square }, arguments: [ 3 ] } }
                    - { call: { procedure: { ref: double }, arguments: [ 3 ] } }
        """)
    }

    @Test("a closure returned where a procedure type is returned takes it")
    func aReturnedClosure() throws {
        // Given
        let text = """
        procedures:
          adder:
            parameters: [ by: Int ]
            returns: "(Int) -> Int"
            result: { closure: { parameters: [ n: {} ], result: { of: { ref: n }, plus: { ref: by } } } }
          main:
            access: public
            returns: Array<Int>
            body:
              - let: add
                value: { call: { procedure: adder, arguments: [ 2 ] } }
            result:
              - { call: { procedure: { ref: add }, arguments: [ 3 ] } }
              - { call: { procedure: { ref: add }, arguments: [ 5 ] } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: [ Standard.Numeric.plus ]
        procedures:
          adder:
            parameters: [ { name: by, type: Int } ]
            returns: "(Int) -> Int"
            body:
              - value:
                  return:
                    closure:
                      parameters: [ { name: "n", type: Int } ]
                      returns: Int
                      body:
                        - value:
                            return:
                              call: { procedure: Standard.Numeric.plus, arguments: [ { ref: "n" }, { ref: by } ] }
          main:
            access: public
            returns: "Array<Int>"
            body:
              - { let: add, value: { call: { procedure: adder, arguments: [ 2 ] } } }
              - value:
                  return:
                    - { call: { procedure: { ref: add }, arguments: [ 3 ] } }
                    - { call: { procedure: { ref: add }, arguments: [ 5 ] } }
        """)
    }

    @Test("a closure returned in a switch's arm and default takes the returned type, and a case literal's field is no slot")
    func aClosureReturnedInASwitch() throws {
        // Given. A struct literal's field is no slot, so a case literal's is
        // none either
        let text = """
        types:
          Op: { enum: { add: { step: "(Int) -> Int" }, none: {} } }
        procedures:
          pick:
            parameters: [ op: Op ]
            returns: "(Int) -> Int"
            body:
              - value:
                  switch:
                    of: { ref: op }
                    cases:
                      add: { binds: { step: s }, then: [ { value: { return: { ref: s } } } ] }
                    default: [ { value: { return: { closure: { parameters: [ n: {} ], result: { ref: n } } } } } ]
          make:
            returns: Op
            result: { case: { add: { step: { closure: { parameters: [ n: {} ], result: { ref: n } } } } } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: []
        types:
          Op: { enum: { add: { step: "(Int) -> Int" }, none: {} } }
        procedures:
          make:
            returns: Op
            body:
              - value:
                  return:
                    case: { add: { step: { closure: { parameters: [ { name: "n" } ], body: [ { value: { return: { ref: "n" } } } ] } } } }
          pick:
            parameters: [ { name: op, type: Op } ]
            returns: "(Int) -> Int"
            body:
              - value:
                  switch:
                    of: { ref: op }
                    cases:
                      add: { binds: { step: s }, then: [ { value: { return: { ref: s } } } ] }
                    default:
                      - value:
                          return:
                            closure:
                              parameters: [ { name: "n", type: Int } ]
                              returns: Int
                              body: [ { value: { return: { ref: "n" } } } ]
        """)
    }

    @Test("a procedure-typed default written as a bare closure is completed")
    func aDefaultsClosure() throws {
        // Given
        let text = """
        name: App
        procedures:
          seven:
            access: public
            parameters: [ make: { type: "() -> Int", default: { closure: { result: 7 } } } ]
            returns: Int
            result: { call: { procedure: { ref: make } } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: [ Standard.Optional.unwrapped ]
        procedures:
          App.seven:
            access: public
            parameters: [ { name: make, type: "(() -> Int)?" } ]
            returns: Int
            body:
              - let: make
                type: "() -> Int"
                value:
                  call:
                    procedure: Standard.Optional.unwrapped
                    arguments:
                      - { ref: make }
                      - closure:
                          const: true
                          isolated: true
                          returns: "() -> Int"
                          body:
                            - { value: { return: { closure: { returns: Int, body: [ { value: { return: 7 } } ] } } } }
              - { value: { return: { call: { procedure: { ref: make } } } } }
        """)
    }

    @Test("what a closure writes stands, an isolated the slot does not ask included")
    func whatAClosureWritesStands() throws {
        // Given
        let text = """
        procedures:
          call:
            parameters: [ body: "() -> Int" ]
            returns: Int
            result: { call: { procedure: { ref: body } } }
          main:
            access: public
            returns: Int
            result: { call: { procedure: call, arguments: [ { closure: { isolated: true, returns: Int, result: 1 } } ] } }
        """

        // When / Then
        try expectDocument(try sut.document(from: text), is: """
        warp: "0.1"
        imports: []
        procedures:
          call:
            parameters: [ { name: body, type: "() -> Int" } ]
            returns: Int
            body: [ { value: { return: { call: { procedure: { ref: body } } } } } ]
          main:
            access: public
            returns: Int
            body:
              - value:
                  return:
                    call:
                      procedure: call
                      arguments: [ { closure: { isolated: true, returns: Int, body: [ { value: { return: 1 } } ] } } ]
        """)
    }

    @Test("a closure parameter written Any stands, and one written with no type takes the slot's")
    func aParameterWrittenAnyStands() throws {
        // Given. The probe's text: `x: Any` is a type the text wrote, `x: {}`
        // leaves the type to the slot
        let text = """
        procedures:
          apply:
            parameters: [ step: "(Int) -> String?", from: Int ]
            returns: String?
          entry:
            returns: String?
            body:
              - let: written
                value: { call: { procedure: apply, arguments: [ { closure: { parameters: [ x: Any ], result: { "as?": { of: { ref: x }, type: String } } } }, 5 ] } }
              - let: left
                value: { call: { procedure: apply, arguments: [ { closure: { parameters: [ x: {} ], result: { "as?": { of: { ref: x }, type: String } } } }, 5 ] } }
            result: { ref: written }
        """

        // When
        let document = try sut.document(from: text)

        // Then
        try expectDocument(document, is: """
        warp: "0.1"
        imports: []
        procedures:
          apply:
            parameters: [ { name: step, type: "(Int) -> String?" }, { name: from, type: Int } ]
            returns: "String?"
          entry:
            returns: "String?"
            body:
              - let: written
                value:
                  call:
                    procedure: apply
                    arguments:
                      - closure:
                          parameters: [ { name: x } ]
                          returns: "String?"
                          body: [ { value: { return: { "as?": { type: String, of: { ref: x } } } } } ]
                      - 5
              - let: left
                value:
                  call:
                    procedure: apply
                    arguments:
                      - closure:
                          parameters: [ { name: x, type: Int } ]
                          returns: "String?"
                          body: [ { value: { return: { "as?": { type: String, of: { ref: x } } } } } ]
                      - 5
              - { value: { return: { ref: written } } }
        """)
    }

    @Test("a closure naming fewer parameters than the slot hands is written as it is, and a place at it reads its line")
    func aCountMismatchIsTheBuilds() throws {
        // Given
        let text = """
        procedures:
          fold:
            parameters: [ step: "(Int, Int) -> Int" ]
            returns: Int
            result: { call: { procedure: { ref: step }, arguments: [ 1, 2 ] } }
          main:
            access: public
            returns: Int
            body:
              - let: folded
                value:
                  call:
                    procedure: fold
                    arguments:
                      - closure: { parameters: [ a: {} ], result: { ref: a } }
            result: { ref: folded }
        """

        // When. The build refuses the closure the call hands
        let reading = try sut.document(from: text).origin.reading(
            ["procedures", "main", "body", 0, "value", "call", "arguments", 0, "closure"]
        )

        // Then
        #expect(reading.exact)
        #expect(reading.position.line == 15)
    }

    // MARK: - Public
    // MARK: - Private
    /// Expects a closure leaving its signature out at the slot to be spent as
    /// the one writing its parameter's type and `returns`.
    private func expectFilled(at slot: String, with type: String) throws {
        // Given
        let sut = try depending(onASlotOf: slot)
        let isListed = slot.hasSuffix(".Run>")
        let handed = { (closure: String) in isListed ? "[ \(closure) ]" : closure }

        // When
        let left = try sut.document(from: Self.asking(handed("{ closure: { parameters: [ n: {} ], result: 7 } }")))
        let written = try sut.document(
            from: Self.asking(handed("{ closure: { parameters: [ n: \"\(type)\" ], returns: Int, result: 7 } }"))
        )

        // Then
        #expect(left.document == written.document)
    }

    /// The front end handed `Lib`, whose `ask` takes one argument of the type,
    /// and `Other`, which `Lib` uses.
    private func depending(onASlotOf type: String) throws -> YAMLFrontend {
        let library = """
        name: Lib
        uses: [ Other ]
        contracts:
          Container: { types: [ Item ] }
          Holder: { types: [ "Item: Container" ] }
        types:
          Word: String
          Num: Int
          Words: "Array<String>"
          Step: "(Int) -> Int"
          Bag: { struct: { item: Int }, satisfies: [ Container ], types: { Item: Int } }
          Sack: Bag
          Crate: { struct: { bag: Bag }, satisfies: [ Holder ], types: { Item: Bag } }
          Shelf:
            typeParameters: [ "T: Container" ]
            struct: { of: some T }
            types: { Each: "(some T.Item) -> Int" }
          Rack:
            typeParameters: [ "T: Holder" ]
            struct: { of: some T }
            types: { Key: "(some T.Item.Item) -> Int" }
          Pair: { typeParameters: [ A, B ], struct: { a: some A, b: some B } }
          Wrapper:
            typeParameters: [ T ]
            struct: { item: some T }
            types: { Handler: "(some T) -> Int", Mapper: "(some T) -> some T", Item: some T, Boxed: Wrapper<some T> }
        extensions:
          "Wrapper<String>": { types: { Run: "(Int) -> Int" } }
          "Wrapper<Num>": { types: { Go: "(Int) -> Int" } }
          "Wrapper<Array<String>>": { types: { Deep: "(Int) -> Int" } }
          "Wrapper<(Int) -> String>": { types: { Call: "(Int) -> Int" } }
          "Wrapper<Array<some T>>": { types: { Nest: "(some T) -> Int" } }
          "Wrapper<Dictionary<String, Array<some T>>>": { types: { Deeper: "(some T) -> Int" } }
          "Wrapper<(some T) -> Int>": { types: { Taking: "(some T) -> Int" } }
          "Wrapper<some T?>": { types: { Maybe: "(some T) -> Int" } }
          "Wrapper<Pair<some T, Num>>": { types: { Paired: "(some T) -> Int" } }
          "Wrapper<Wrapper<some T>.Boxed>": { types: { Twice: "(some T) -> Int" } }
          "Wrapper<Wrapper<String>.Knot>": { types: { Knot: "(Int) -> Int" } }
          "Pair<some T, some T>": { types: { Same: "(some T) -> Int" } }
          "Pair<Array<some T>, some T>": { types: { Lined: "(some T) -> Int" } }
          Wrapper: { types: { Plain: "(Int) -> Int" } }
          Array: { types: { Every: "(Int) -> Int" } }
        procedures:
          ask: { access: public, parameters: [ of: "\(type)" ], returns: Int, result: 0 }
        """
        let other = """
        name: Other
        types: { Str: String, Step: "(Int) -> Int" }
        """

        return try sut.depending(on: [.text(library, module: "Lib"), .text(other, module: "Other")])
    }

    /// A text using `Lib` alone that hands its `ask` the argument.
    private static func asking(_ argument: String) -> String {
        """
        name: App
        uses: [ Lib ]
        procedures:
          entry:
            access: public
            returns: Int
            result: { call: { procedure: ask, arguments: [ \(argument) ] } }
        """
    }
}
