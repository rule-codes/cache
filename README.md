# cache

Use this package when many tasks may ask for the same expensive async value by key and it should be computed once, then kept: start from Cache<Key, Value>.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/cache", branch: "main")`
- `.product(name: "Cache", package: "cache")`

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
