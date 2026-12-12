import Lexic
import SwiftSyntax

extension GenericRequirementSyntax {
    /// Indicates if this requirement counts as a use of the generic parameter `symbol`: a
    /// same-type requirement on either side, or a conformance to a type that references it.
    /// Constraining `symbol` itself does not count.
    func uses(symbol: String) -> Bool {
        switch self.requirement {
        case .sameTypeRequirement:
            return self.contains(symbol: symbol)

        case .conformanceRequirement(let constraint):
            return constraint.rightType.contains(symbol: symbol)

        default:
            return false
        }
    }
}
