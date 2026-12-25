# cache

Use this package when many tasks may ask for the same expensive async value by key and it should be computed once, then kept: start from Cache<Key, Value>.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/cache", branch: "main")`
- `.product(name: "Cache", package: "cache")`

SwiftPM knows a package by the last part of its address, so an app that takes this package, directly or through another, and also wants hyperoslo/Cache must take hyperoslo/Cache as a copy or fork under another name and give its `Cache` module an alias with `moduleAliases`.

Module `Async` here has the same name as the one of vapor/core; to use both, write:

`.product(name: "Async", package: "core", moduleAliases: ["Async": "VaporAsync"])`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Cache` (library)

## Traits

- `Effect`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Cache

- `Cache` (class)
- `Cache.Bounded` (typealias)
- `Cache.Compute` (struct)
- `Cache.Compute.Arguments` (typealias)
- `Cache.Compute.Failure` (typealias)
- `Cache.Compute.Value` (typealias)
- `Cache.Error` (enum)
- `Cache.Evict` (struct)
- `Cache.Evict.Arguments` (typealias)
- `Cache.Evict.Failure` (typealias)
- `Cache.Evict.Reason` (enum)
- `Cache.Evict.Value` (typealias)
- `Cache.Recent` (typealias)
- `Cache.Spans` (typealias)
- `Cache.Traces` (typealias)
- `Cache.Versioned` (typealias)
