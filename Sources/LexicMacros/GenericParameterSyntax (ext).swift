import Lexic
import SwiftSyntax

extension GenericParameterSyntax {
    /// Indicates if the constraint of this generic parameter references `symbol`, which counts
    /// as a use of the generic parameter `symbol` (as in `U: Collection<T>`). A generic
    /// parameter named `symbol` does not reference itself.
    func references(symbol: String) -> Bool {
        guard self.name.unescaped != symbol else {
            return false
        }
        if  case true? = self.inheritedType?.contains(symbol: symbol) {
            return true
        } else {
            return false
        }
    }
}
