import SwiftUI

/// This toolchain has no Xcode, so the SwiftUIMacros plugin that implements @State is missing.
/// An alias of the same property wrapper avoids the macro.
typealias LocalState<T> = State<T>
