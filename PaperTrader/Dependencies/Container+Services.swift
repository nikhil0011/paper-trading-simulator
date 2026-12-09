import Factory

// The composition root: every service is registered here, behind a protocol,
// with an explicit scope. Singleton for the feed and the database owner;
// cached or unique for the rest. Services are added as their tickets land.
extension Container {}
