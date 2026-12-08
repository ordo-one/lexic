import Configurator

extension Configurators {
    struct Shadowed {
        /// Shadows `Swift.Never` for the expansion, which must not resolve to it.
        enum Never: Error {}

        var x: Int

        @Configurator init<E>(
            x: Int,
            body: (inout Self) throws(E) -> ()
        ) throws(E) {
            self.x = x
            try body(&self)
        }
    }
}
