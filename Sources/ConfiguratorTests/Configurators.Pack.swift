import Configurator

extension Configurators {
    struct Pack {
        var count: Int

        @Configurator init<each T>(
            x: repeat each T,
            body: (inout Self) throws -> ()
        ) rethrows {
            var count: Int = 0
            for _ in repeat each x {
                count += 1
            }
            self.count = count
            try body(&self)
        }
    }
}
