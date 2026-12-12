import Testing

@Suite struct Configurators {
    @Test static func TypedError() {
        let typed: Typed = .init(x: 1)
        #expect(typed.x == 1)
    }

    @Test static func RethrowingInitializer() {
        let rethrowing: Rethrowing = .init(x: 2)
        #expect(rethrowing.x == 2)
    }

    @Test static func UnconditionalThrows() throws {
        let unconditional: Unconditional = try .init(x: 3)
        #expect(unconditional.x == 3)
    }

    @Test static func AsynchronousInitializer() async {
        let asynchronous: Asynchronous = await .init(x: 4)
        #expect(asynchronous.x == 4)
    }

    @Test static func Convenience() {
        let object: Object = .init(x: 5)
        #expect(object.x == 5)
    }

    @Test static func FailableInitializer() {
        let failable: Failable? = .init(x: 6)
        #expect(failable?.x == 6)
        #expect(Failable.init(x: -1) == nil)
    }

    @Test static func MultipleGenerics() {
        let generic: Generic = .init(x: 7 as UInt8)
        #expect(generic.x == 7)
    }

    @Test static func ForwardedParameters() {
        var d: Int = 3
        let forwarding: Forwarding = .init(1, b: 2, d: &d)
        #expect(forwarding.sum == 6)
        #expect(forwarding.e == "e")
        #expect(forwarding.default == 0)
        #expect(d == 4)
    }

    @Test static func OtherThrowingClosure() throws {
        let other: Other = .init(x: 8) { 9 }
        #expect(other.x == 8)
        #expect(other.y == 9)

        #expect(throws: Other.Failure.self) {
            try Other.init(x: 8) { throw Other.Failure.init() }
        }
    }

    @Test static func AttributedClosure() {
        let attributed: Attributed = .init(x: 10)
        #expect(attributed.x == 10)
    }

    @Test static func UnlabeledClosure() {
        let unlabeled: Unlabeled = .init(x: 11)
        #expect(unlabeled.x == 11)
    }

    @Test static func OverridingInitializer() {
        let subclass: Overriding.Subclass = .init(x: 12)
        #expect(subclass.x == 12)
        #expect(subclass.y == 24)
    }

    @Test static func OptionalThrowingClosure() {
        let absent: OptionalClosure = .init(x: 14, first: nil)
        #expect(absent.x == 14)
        #expect(absent.y == 0)

        let present: OptionalClosure = .init(x: 14, first: { 15 })
        #expect(present.y == 15)
    }

    @Test static func ShadowedNever() {
        let shadowed: Shadowed = .init(x: 16)
        #expect(shadowed.x == 16)
    }

    @Test static func NestedOptionalThrowingClosure() throws {
        let absent: NestedOptional = .init(x: 17, first: nil)
        #expect(absent.y == 0)

        let present: NestedOptional = .init(x: 17, first: { 18 })
        #expect(present.y == 18)

        #expect(throws: Other.Failure.self) {
            try NestedOptional.init(x: 17, first: { throw Other.Failure.init() })
        }
    }

    @Test static func VariadicClosureParameter() {
        let variadic: Variadic = .init(x: 19)
        #expect(variadic.x == 19)
    }

    @Test static func AutoclosureParameters() throws {
        let autoclosure: Autoclosure = .init(x: 20, y: 21)
        #expect(autoclosure.x == 20)
        #expect(autoclosure.y == 21)

        func fail() throws -> Int { throw Autoclosure.Failure.init() }
        #expect(throws: Autoclosure.Failure.self) {
            try Autoclosure.init(x: try fail(), y: 21)
        }
    }

    @Test static func ParenthesizedError() {
        let parenthesized: Parenthesized = .init(x: 22)
        #expect(parenthesized.x == 22)
    }

    @Test static func ParameterPack() {
        let pack: Pack = .init(x: 23, "a", true)
        #expect(pack.count == 3)

        let empty: Pack = .init()
        #expect(empty.count == 0)
    }
}
