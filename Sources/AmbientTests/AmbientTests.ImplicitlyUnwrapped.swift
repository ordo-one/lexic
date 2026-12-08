import Ambient

extension AmbientTests {
    @ambient enum ImplicitlyUnwrapped: Equatable {
        case reset(Int!)
        case labeled(value: String!)
    }
}
