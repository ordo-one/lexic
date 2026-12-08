import Lexic
import SwiftSyntax
import SwiftSyntaxMacros

struct ProjectionMacro {}
extension ProjectionMacro: MemberMacro {
    static func expansion(
        of attribute: AttributeSyntax,
        providingMembersOf decl: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) -> [DeclSyntax] {
        guard let decl: EnumDeclSyntax = decl.as(EnumDeclSyntax.self) else {
            context[.error, decl] = "‘@Projection’ must be applied to an enum"
            return []
        }

        guard let configuration: Configuration = .init(decoding: attribute, in: context) else {
            return []
        }

        guard let function: FunctionDeclSyntax = decl.memberBlock.members.compactMap(
            { $0.decl.as(FunctionDeclSyntax.self) }
        ).first(
            where: {
                $0.name.unescaped == configuration.through && $0.modifiers.contains {
                    $0.name.text == "static"
                }
            }
        ) else {
            context[.error, attribute] = """
            enum ‘\(decl.name.text)’ must declare a ‘static func \(
                configuration.through
            )(_:)’ to support projection ‘\(
                configuration.through
            )’
            """
            return []
        }

        guard let returnType: TypeSyntax = function.signature.returnClause?.type.trimmed else {
            context[.error, function] = """
            projection function ‘static func \(configuration.through)(_:)’ \
            must have a return type
            """
            return []
        }

        context[.warning, returnType] = returnType.isUnsugaredOptionalDiagnostic

        var projectionCases: [String] = []
        for element: EnumCaseElementSyntax in decl.cases {
            guard
            let list: EnumCaseParameterListSyntax = element.parameterClause?.parameters,
                list.count == 1,
            let parameter: EnumCaseParameterSyntax = list.first else {
                continue
            }

            context[.warning, parameter.type] = parameter.type.isUnsugaredOptionalDiagnostic

            let pattern: String = if parameter.type.isOptional {
                "let scope?"
            } else {
                "let scope"
            }

            projectionCases.append(
                "case .\(element.name)(\(pattern)): Self.\(configuration.through)(scope)"
            )
        }

        //  The implicit-unwrap marker of a `T!` return is only allowed at the top level of a
        //  declaration’s type, so the property spells it `T?`.
        let projectedType: TypeSyntax
        if  let unwrapped: ImplicitlyUnwrappedOptionalTypeSyntax = returnType.as(
                ImplicitlyUnwrappedOptionalTypeSyntax.self
            ) {
            projectedType = .init(OptionalTypeSyntax(wrappedType: unwrapped.wrappedType))
        } else {
            projectedType = returnType
        }

        let propertyType: TypeSyntax = if configuration.flatten,
            projectedType.isOptional {
            projectedType
        } else {
            "\(projectedType)?"
        }

        let projectionProperty: DeclSyntax = """
        \(decl.attributesForMember)\(decl.modifiersForMember)var \
        \(raw: configuration.through): \(propertyType) {
            switch self {
            \(raw: projectionCases.joined(separator: "\n    "))
            default:
                nil
            }
        }
        """

        return [projectionProperty]
    }
}
