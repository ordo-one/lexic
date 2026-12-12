import Lexic
public import SwiftSyntax

extension TypeSyntax {
    /// This type, looking through redundant parentheses.
    var unparenthesized: TypeSyntax {
        if  let tuple: TupleTypeSyntax = self.as(TupleTypeSyntax.self),
                tuple.elements.count == 1,
            let first: TupleTypeElementSyntax = tuple.elements.first,
                first.firstName == nil,
                first.ellipsis == nil {
            return first.type.unparenthesized
        }
        return self
    }

    /// Indicates if this type is a pack expansion (`repeat each T`), looking through
    /// attributes.
    var isPackExpansion: Bool {
        if  self.is(PackExpansionTypeSyntax.self) {
            return true
        }
        if  let attributed: AttributedTypeSyntax = self.as(AttributedTypeSyntax.self) {
            return attributed.baseType.isPackExpansion
        }
        return false
    }

    /// Indicates if this type carries the `@autoclosure` attribute.
    var autoclosure: Bool {
        guard
        let attributed: AttributedTypeSyntax = self.as(AttributedTypeSyntax.self) else {
            return false
        }
        return attributed.attributes.contains {
            guard
            case .attribute(let attribute) = $0 else {
                return false
            }
            return attribute.attributeName.trimmedDescription == "autoclosure"
        }
    }
}
extension TypeSyntax {
    /// The function type this type denotes, looking through attributes, specifiers such as
    /// `inout`, and redundant parentheses.
    @_spi(testable) public var function: FunctionTypeSyntax? {
        if  let function: FunctionTypeSyntax = self.as(FunctionTypeSyntax.self) {
            return function
        }
        if  let attributed: AttributedTypeSyntax = self.as(AttributedTypeSyntax.self) {
            return attributed.baseType.function
        }
        if  let tuple: TupleTypeSyntax = self.as(TupleTypeSyntax.self),
                tuple.elements.count == 1,
            let first: TupleTypeElementSyntax = tuple.elements.first,
                first.firstName == nil {
            return first.type.function
        }
        return nil
    }

    /// Indicates if this type is spelled as the empty tuple `()`, looking through redundant
    /// parentheses. The spellings `Void` and `Swift.Void` are deliberately not recognized, as
    /// they can be shadowed; see ``isUnsugaredVoid``.
    @_spi(testable) public var isVoid: Bool {
        guard
        let tuple: TupleTypeSyntax = self.as(TupleTypeSyntax.self) else {
            return false
        }
        if  tuple.elements.isEmpty {
            return true
        }
        if  tuple.elements.count == 1,
            let first: TupleTypeElementSyntax = tuple.elements.first,
                first.firstName == nil {
            return first.type.isVoid
        }
        return false
    }

    var isUnsugaredVoidDiagnostic: String? {
        guard self.isUnsugaredVoid else {
            return nil
        }
        return """
        spelling ‘\(self.trimmed)’ is not recognized, as it could refer to a type other than \
        the empty tuple; spell it ‘()’ instead
        """
    }

    /// Indicates if this type is spelled as `Void` or `Swift.Void`, looking through attributes
    /// and redundant parentheses. This is only useful for emitting diagnostics, as either
    /// spelling could refer to a shadowing type.
    @_spi(testable) public var isUnsugaredVoid: Bool {
        self.isSuspected(standard: "Void")
    }

    /// Indicates if this type is spelled as `Error` or `Swift.Error`, looking through
    /// attributes and redundant parentheses. This is only useful for emitting diagnostics, as
    /// either spelling could refer to a shadowing type.
    @_spi(testable) public var isSuspectedError: Bool {
        self.isSuspected(standard: "Error")
    }

    private func isSuspected(standard name: String) -> Bool {
        if  let identifier: IdentifierTypeSyntax = self.as(IdentifierTypeSyntax.self) {
            return identifier.name.unescaped == name
                && identifier.genericArgumentClause == nil
        }
        if  let member: MemberTypeSyntax = self.as(MemberTypeSyntax.self) {
            guard
            member.name.unescaped == name,
            member.genericArgumentClause == nil,
            let base: IdentifierTypeSyntax = member.baseType.as(
                IdentifierTypeSyntax.self
            ) else {
                return false
            }
            return base.name.unescaped == "Swift"
        }
        if  let attributed: AttributedTypeSyntax = self.as(AttributedTypeSyntax.self) {
            return attributed.baseType.isSuspected(standard: name)
        }
        if  let tuple: TupleTypeSyntax = self.as(TupleTypeSyntax.self),
                tuple.elements.count == 1,
            let first: TupleTypeElementSyntax = tuple.elements.first,
                first.firstName == nil {
            return first.type.isSuspected(standard: name)
        }
        return false
    }

    /// The type this optional type wraps, whether spelled `T?` or `T!`, looking through
    /// attributes and redundant parentheses, or nil if this type is not an optional. Only one
    /// layer is unwrapped. The spelling `Optional<T>` is deliberately not recognized, as it
    /// can be shadowed; see `isUnsugaredOptional`.
    @_spi(testable) public var wrapped: TypeSyntax? {
        if  let optional: OptionalTypeSyntax = self.as(OptionalTypeSyntax.self) {
            return optional.wrappedType
        }
        if  let optional: ImplicitlyUnwrappedOptionalTypeSyntax = self.as(
                ImplicitlyUnwrappedOptionalTypeSyntax.self
            ) {
            return optional.wrappedType
        }
        if  let attributed: AttributedTypeSyntax = self.as(AttributedTypeSyntax.self) {
            return attributed.baseType.wrapped
        }
        if  let tuple: TupleTypeSyntax = self.as(TupleTypeSyntax.self),
                tuple.elements.count == 1,
            let first: TupleTypeElementSyntax = tuple.elements.first,
                first.firstName == nil {
            return first.type.wrapped
        }
        return nil
    }

    /// Indicates if this type carries the `inout` specifier.
    @_spi(testable) public var `inout`: Bool {
        guard
        let attributed: AttributedTypeSyntax = self.as(AttributedTypeSyntax.self) else {
            return false
        }
        return attributed.specifiers.contains {
            guard
            case .simpleTypeSpecifier(let specifier) = $0 else {
                return false
            }
            return specifier.specifier.tokenKind == .keyword(.inout)
        }
    }
}
