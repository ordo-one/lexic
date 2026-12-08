import SwiftSyntax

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
