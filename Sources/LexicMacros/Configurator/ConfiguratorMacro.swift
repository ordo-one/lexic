import Lexic
import SwiftSyntax
import SwiftSyntaxMacros

struct ConfiguratorMacro {}
extension ConfiguratorMacro: PeerMacro {
    static func expansion(
        of attribute: AttributeSyntax,
        providingPeersOf decl: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) -> [DeclSyntax] {
        guard let decl: InitializerDeclSyntax = decl.as(InitializerDeclSyntax.self) else {
            context[.error, attribute] = "‘@Configurator’ must be applied to an initializer"
            return []
        }

        if  case true? = context.lexicalContext.first?.is(ProtocolDeclSyntax.self) {
            context[.error, attribute] = """
            ‘@Configurator’ cannot be applied to a protocol requirement
            """
            return []
        }

        //  The generated initializer would be nonisolated, and could not delegate to an
        //  isolated one. Only the standard global actor can be recognized by name, and only to
        //  refuse it; isolation attributes are never mirrored, as they cannot be told apart
        //  from other attributes by syntax.
        if  let isolation: AttributeSyntax = decl.attributes.first(named: "MainActor") {
            context[.error, isolation] = """
            ‘@Configurator’ does not mirror actor isolation onto the generated initializer; \
            isolate the enclosing type instead, or write the overload by hand
            """
            return []
        }

        let parameters: FunctionParameterListSyntax = decl.signature.parameterClause.parameters

        guard let closure: FunctionParameterSyntax = parameters.last else {
            context[.error, decl.signature.parameterClause] = """
            ‘@Configurator’ initializer must declare a trailing closure parameter
            """
            return []
        }

        guard let function: FunctionTypeSyntax = closure.type.function else {
            context[.error, closure.type] = """
            final parameter of ‘@Configurator’ initializer must be a closure
            """
            return []
        }

        if  closure.type.autoclosure {
            context[.error, closure.type] = """
            configuration closure cannot be an autoclosure, as it takes no arguments to configure
            """
            return []
        }

        guard function.returnClause.type.isVoid else {
            if  let diagnostic: String = function.returnClause.type.isUnsugaredVoidDiagnostic {
                context[.error, function.returnClause.type] = diagnostic
            } else {
                context[.error, function.returnClause.type] = """
                configuration closure must return ‘()’
                """
            }
            return []
        }

        guard let thrown: ThrowsClauseSyntax = function.effectSpecifiers?.throwsClause else {
            context[.error, closure.type] = """
            configuration closure does not throw; provide a default argument ‘= { _ in }’ \
            instead of using ‘@Configurator’
            """
            return []
        }

        for parameter: FunctionParameterSyntax in parameters {
            if  let ellipsis: TokenSyntax = parameter.ellipsis {
                context[.error, ellipsis] = """
                ‘@Configurator’ cannot forward variadic parameters
                """
                return []
            }
        }

        let preceding: Slice<FunctionParameterListSyntax> = parameters.dropLast()

        for parameter: FunctionParameterSyntax in preceding {
            if  case .wildcard = (parameter.secondName ?? parameter.firstName).tokenKind {
                context[.error, parameter] = """
                ‘@Configurator’ cannot forward unnamed parameters
                """
                return []
            }
        }

        //  Determine whether the closure throws a generic error type declared on the
        //  initializer, which can be substituted with `Never` and removed from the peer.
        let error: GenericParameterSyntax?
        if  let generics: GenericParameterClauseSyntax = decl.genericParameterClause,
            let type: IdentifierTypeSyntax = thrown.type?.unparenthesized.as(
                IdentifierTypeSyntax.self
            ),
            case nil = type.genericArgumentClause {
            error = generics.parameters.first { $0.name.unescaped == type.name.unescaped }
        } else {
            error = nil
        }

        var generics: GenericParameterClauseSyntax? = decl.genericParameterClause

        if  let error: GenericParameterSyntax,
            let clause: GenericParameterClauseSyntax = generics {
            let symbol: String = .init(error.name.unescaped)

            if  let inherited: TypeSyntax = error.inheritedType {
                if  inherited.isSuspectedError {
                    context[.error, inherited] = """
                    constraint ‘\(symbol): \(inherited.trimmed)’ is inferred from \
                    ‘throws(\(symbol))’ and cannot be verified by ‘@Configurator’; remove it
                    """
                } else {
                    context[.error, inherited] = """
                    error type ‘\(symbol)’ of configuration closure is constrained to \
                    ‘\(inherited.trimmed)’, which ‘Never’ is not known to conform to, and \
                    cannot be removed from the generated initializer
                    """
                }
                return []
            }
            for parameter: FunctionParameterSyntax in preceding
                where parameter.type.contains(symbol: symbol) {
                context[.error, parameter.type] = """
                error type ‘\(symbol)’ of configuration closure is referenced by another \
                parameter and cannot be removed from the generated initializer
                """
                return []
            }
            for element: TupleTypeElementSyntax in function.parameters
                where element.type.contains(symbol: symbol) {
                context[.error, element.type] = """
                error type ‘\(symbol)’ of configuration closure is referenced by a closure \
                parameter and cannot be removed from the generated initializer
                """
                return []
            }
            for parameter: GenericParameterSyntax in clause.parameters
                where parameter.name.unescaped != error.name.unescaped {
                if  case true? = parameter.inheritedType?.contains(symbol: symbol) {
                    context[.error, parameter] = """
                    error type ‘\(symbol)’ of configuration closure is referenced by another \
                    generic parameter and cannot be removed from the generated initializer
                    """
                    return []
                }
            }
            if  let requirements: GenericRequirementListSyntax = decl.genericWhereClause?
                    .requirements {
                for requirement: GenericRequirementSyntax in requirements
                    where requirement.contains(symbol: symbol) {
                    if  case .conformanceRequirement(let constraint) = requirement.requirement,
                        let constrained: IdentifierTypeSyntax = constraint.leftType
                            .unparenthesized.as(IdentifierTypeSyntax.self),
                        case nil = constrained.genericArgumentClause,
                        constrained.name.unescaped == symbol,
                        constraint.rightType.isSuspectedError {
                        let spelling: String = "\(symbol): \(constraint.rightType.trimmed)"
                        context[.error, requirement] = """
                        constraint ‘\(spelling)’ is inferred from ‘throws(\(symbol))’ and \
                        cannot be verified by ‘@Configurator’; remove it
                        """
                        return []
                    }
                    context[.error, requirement] = """
                    error type ‘\(symbol)’ of configuration closure is constrained in a \
                    ‘where’ clause and cannot be removed from the generated initializer
                    """
                    return []
                }
            }

            var remaining: [GenericParameterSyntax] = clause.parameters.filter {
                $0.name.unescaped != error.name.unescaped
            }
            if  remaining.isEmpty {
                generics = nil
            } else {
                remaining[remaining.endIndex - 1].trailingComma = nil
                generics = clause.with(\.parameters, .init(remaining))
            }
        }

        //  Determine the effects of the peer initializer.
        let effects: FunctionEffectSpecifiersSyntax? = decl.signature.effectSpecifiers

        //  Whether the peer can keep `rethrows` depends on whether an earlier parameter is a
        //  throwing closure, which may be wrapped in any number of optionals. The spelling
        //  `Optional<T>` could refer to a shadowing type, so it is refused rather than
        //  looked through.
        if  case .keyword(.rethrows)? = effects?.throwsClause?.throwsSpecifier.tokenKind {
            for parameter: FunctionParameterSyntax in preceding {
                var type: TypeSyntax? = parameter.type
                while let layer: TypeSyntax = type {
                    if  layer.isUnsugaredOptional {
                        context[.error, layer] = """
                        spelling ‘\(layer.trimmed)’ is not recognized, as it could refer to a \
                        type other than ‘Swift.Optional’; spell it with ‘?’ instead
                        """
                        return []
                    }
                    type = layer.wrapped
                }
            }
        }

        let otherThrowingClosures: Bool = preceding.contains {
            var type: TypeSyntax = $0.type
            while let wrapped: TypeSyntax = type.wrapped {
                type = wrapped
            }
            return type.function?.effectSpecifiers?.throwsClause != nil
        }

        let throwsClause: ThrowsClauseSyntax?
        if  let clause: ThrowsClauseSyntax = effects?.throwsClause {
            switch clause.throwsSpecifier.tokenKind {
            case .keyword(.rethrows):
                throwsClause = otherThrowingClosures ? clause : nil

            case .keyword(.throws):
                if  let error: GenericParameterSyntax,
                    let type: IdentifierTypeSyntax = clause.type?.unparenthesized.as(
                        IdentifierTypeSyntax.self
                    ),
                    case nil = type.genericArgumentClause,
                    type.name.unescaped == error.name.unescaped {
                    throwsClause = nil
                } else if
                    let error: GenericParameterSyntax,
                    case true? = clause.type?.contains(symbol: .init(error.name.unescaped)) {
                    context[.error, clause] = """
                    error type ‘\(error.name.unescaped)’ of configuration closure is \
                    referenced by the thrown error type of the initializer and cannot be \
                    removed from the generated initializer
                    """
                    return []
                } else {
                    throwsClause = clause
                }

            default:
                throwsClause = clause
            }
        } else {
            throwsClause = nil
        }

        //  A generic parameter that only the configuration closure used could not be inferred
        //  by the peer. The compiler counts a generic parameter as used when it appears in a
        //  parameter type, the thrown type, another generic parameter’s constraint, or a
        //  same-type requirement, but not when it is merely constrained.
        if  let clause: GenericParameterClauseSyntax = generics {
            for parameter: GenericParameterSyntax in clause.parameters {
                let symbol: String = .init(parameter.name.unescaped)
                if  preceding.contains(where: { $0.type.contains(symbol: symbol) }) {
                    continue
                }
                if  case true? = throwsClause?.type?.contains(symbol: symbol) {
                    continue
                }
                if  clause.parameters.contains(where: { $0.references(symbol: symbol) }) {
                    continue
                }
                if  case true? = decl.genericWhereClause?.requirements.contains(
                        where: { $0.uses(symbol: symbol) }
                    ) {
                    continue
                }
                context[.error, parameter] = """
                generic parameter ‘\(symbol)’ is only used by the configuration closure, and \
                could not be inferred by the generated initializer
                """
                return []
            }
        }

        let async: Bool = effects?.asyncSpecifier != nil

        //  Assemble the declaration.
        var modifiers: [String] = decl.modifiers.filter {
            $0.name.tokenKind != .keyword(.override)
        }.map { "\($0.trimmed)" }

        if  case true? = context.lexicalContext.first?.is(ClassDeclSyntax.self),
           !modifiers.contains("convenience") {
            modifiers.append("convenience")
        }

        let attributes: [String] = decl.attributes.mirroredAsMemberForMember.map {
            "\($0.trimmed)"
        }

        var prefix: String = attributes.joined(separator: " ")
        if !prefix.isEmpty {
            prefix += " "
        }
        if !modifiers.isEmpty {
            prefix += modifiers.joined(separator: " ")
            prefix += " "
        }

        var signature: String = "("
        signature += preceding.map { "\($0.with(\.trailingComma, nil).trimmed)" }
            .joined(separator: ", ")
        signature += ")"

        if  async {
            signature += " async"
        }
        if  let throwsClause: ThrowsClauseSyntax {
            signature += " \(throwsClause.trimmed)"
        }
        if  let whereClause: GenericWhereClauseSyntax = decl.genericWhereClause {
            signature += " \(whereClause.trimmed)"
        }

        var arguments: [String] = preceding.map {
            let name: TokenSyntax = $0.secondName ?? $0.firstName
            let reference: String
            if  $0.type.`inout` {
                reference = "&\(name.text)"
            } else if $0.type.autoclosure {
                //  Forwarding the autoclosure itself would wrap it in another autoclosure.
                let effects: TypeEffectSpecifiersSyntax? = $0.type.function?.effectSpecifiers
                var call: String = "\(name.text)()"
                if  effects?.asyncSpecifier != nil {
                    call = "await \(call)"
                }
                if  effects?.throwsClause != nil {
                    call = "try \(call)"
                }
                reference = call
            } else if $0.type.isPackExpansion {
                reference = "repeat each \(name.text)"
            } else {
                reference = name.text
            }
            if  case .wildcard = $0.firstName.tokenKind {
                return reference
            } else {
                return "\($0.firstName.unescaped): \(reference)"
            }
        }

        let closureParameters: String = function.parameters.map {
            "_: \($0.type.trimmed)\($0.ellipsis?.text ?? "")"
        }.joined(separator: ", ")

        let closureLiteral: String = "{ (\(closureParameters)) throws(Swift.Never) -> () in }"

        if  case .wildcard = closure.firstName.tokenKind {
            arguments.append(closureLiteral)
        } else {
            arguments.append("\(closure.firstName.unescaped): \(closureLiteral)")
        }

        var call: String = ""
        if  throwsClause != nil {
            call += "try "
        }
        if  async {
            call += "await "
        }

        let peer: DeclSyntax = """
        \(raw: prefix)init\(raw: decl.optionalMark?.text ?? "")\
        \(raw: generics.map { "\($0.trimmed)" } ?? "")\(raw: signature) {
            \(raw: call)self.init(\(raw: arguments.joined(separator: ", ")))
        }
        """

        return [peer]
    }
}
