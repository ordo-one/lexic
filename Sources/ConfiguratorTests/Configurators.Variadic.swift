import Configurator

extension Configurators {
    struct Variadic {
        var x: Int

        @Configurator init<E>(
            x: Int,
            body: (inout Self, Int...) throws(E) -> ()
        ) throws(E) {
            self.x = x
            try body(&self, 1, 2)
        }
    }
}
