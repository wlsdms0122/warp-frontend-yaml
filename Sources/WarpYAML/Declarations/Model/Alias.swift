//
//  Alias.swift
//  WarpYAML
//
//  Created by JSilver on 11/2/26.
//

import Foundation

/// The type an alias spells, with the types the head it is given under
/// applies: none for a type declared as an alias, and for a type member
/// those of the head, a struct's or an enum's own type parameters in its
/// declaration and an extension's head in an extension. A head type `some T`
/// is a type parameter the spelling reading the alias gives a type.
struct Alias: Sendable, Hashable {
    // MARK: - Property
    /// The types the head applies, in order.
    let head: [TypeSpelling]

    /// The type spelled, written under the head.
    let type: TypeSpelling

    // MARK: - Initializer
    init(head: [TypeSpelling], type: TypeSpelling) {
        self.head = head
        self.type = type
    }

    // MARK: - Public
    // MARK: - Private
}
