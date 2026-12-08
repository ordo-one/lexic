import Configurator

extension Configurators {
    struct Autoclosure {
        var x: Int
        var y: Int

        @Configurator init(
            x: @autoclosure () throws -> Int,
            y: @autoclosure () -> Int,
            body: (inout Self) throws -> ()
        ) rethrows {
            self.x = try x()
            self.y = y()
            try body(&self)
        }
    }
}
extension Configurators.Autoclosure {
    struct Failure: Error {}
}
