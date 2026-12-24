//
//  AliasResolver.swift
//  WarpYAML
//
//  Created by JSilver on 12/25/26.
//

import Foundation

/// Resolves an alias to the type it spells, over the aliases it is given to
/// look up. A type member's spelling after an applied type is one, read under
/// the head the type member is given under. The head takes what the spelling
/// applies where the two are one type with every alias in them read.
struct AliasResolver {
    // MARK: - Property
    /// The alias declared under a full name.
    private let lookup: (Name) -> Alias?

    // MARK: - Initializer
    init(_ lookup: @escaping (Name) -> Alias?) {
        self.lookup = lookup
    }

    // MARK: - Public
    /// The type an alias comes to, through every alias on the way, and any
    /// other type itself. What the type holds is as written, its own aliases
    /// among it. An alias that comes back to itself spells no type and stands.
    func underlying(_ type: TypeSpelling) -> TypeSpelling {
        guard
            let (name, arguments) = Self.mention(type),
            let alias = lookup(name),
            (try? resolved(type)) != nil,
            let spelled = try? self.type(of: alias, named: name, under: arguments)
        else {
            return type
        }

        return underlying(spelled)
    }

    // MARK: - Private
    /// The type with every alias in it read, at any depth. One whose head does
    /// not take what it applies stands. `read` holds the aliases being read,
    /// and one met again throws.
    private func resolved(_ type: TypeSpelling, through read: Set<Name> = []) throws(Cycle) -> TypeSpelling {
        let type = try type.mapParts { part throws(Cycle) in try resolved(part, through: read) }

        guard let (name, arguments) = Self.mention(type), let alias = lookup(name) else { return type }
        guard !read.contains(name) else { throw Cycle() }

        guard let spelled = try self.type(of: alias, named: name, under: arguments, through: read) else { return type }

        return try resolved(spelled, through: read.union([name]))
    }

    /// The type the alias spells, each type parameter of its head read as the
    /// type at its position, as written there. Nothing where the head does not
    /// take the types: a count apart, or a position holding another type.
    /// Whether a type meets a type parameter's bounds is not read.
    private func type(
        of alias: Alias,
        named name: Name,
        under arguments: [TypeSpelling],
        through read: Set<Name> = []
    ) throws(Cycle) -> TypeSpelling? {
        guard alias.head.count == arguments.count else { return nil }

        var bindings: [String: TypeSpelling] = [:]

        for (written, argument) in zip(alias.head, arguments) {
            let expected: TypeSpelling

            if case let .parameter(parameter, _) = written {
                guard let bound = bindings[parameter] else {
                    bindings[parameter] = argument

                    continue
                }

                expected = try resolved(bound, through: read)
            } else {
                expected = try resolved(written, through: read.union([name]))
            }

            guard try resolved(argument, through: read) == expected else { return nil }
        }

        return alias.type.substituting(bindings, resolving: underlying)
    }

    /// The full name an alias of this spelling is declared under, with the
    /// types it is read under: a name applying no types, and a type member's
    /// after an applied type under the types between the brackets. Nothing
    /// for a type no alias is spelled as.
    private static func mention(_ type: TypeSpelling) -> (name: Name, arguments: [TypeSpelling])? {
        switch type {
        case let .named(spelling, arguments: []):
            (try? Name(spelling)).map { name in (name, []) }

        case let .member(applied, member):
            applied.extendedType
                .flatMap { owner in try? Name("\(owner).\(member)") }
                .map { name in (name, applied.arguments) }

        case .named, .array, .dictionary, .optional, .composition, .parameter, .inout, .variable, .procedure,
            .unsaidProcedure:
            nil
        }
    }

    /// An alias that comes back to itself.
    private struct Cycle: Error { }
}
