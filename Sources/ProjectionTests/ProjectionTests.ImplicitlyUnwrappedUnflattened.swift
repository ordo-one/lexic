import Projection

extension ProjectionTests {
    @Projection(
        through: "tag",
        flatten: false
    ) enum ImplicitlyUnwrappedUnflattened {
        case item(Int!)
        case plain

        @inline(always) static func tag(_ value: some CustomStringConvertible) -> String! {
            let description: String = value.description
            return description.isEmpty ? nil : description
        }
    }
}
