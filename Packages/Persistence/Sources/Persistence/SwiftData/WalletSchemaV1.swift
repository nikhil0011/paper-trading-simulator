import Foundation
import SwiftData

typealias WalletModel = WalletSchemaV1.WalletModel
typealias TradeModel = WalletSchemaV1.TradeModel

enum WalletSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(1, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [WalletModel.self, TradeModel.self]
    }

    @Model final class WalletModel {
        var usdBalance: String
        var btcBalance: String
        var averageCost: String

        init(usdBalance: String, btcBalance: String, averageCost: String) {
            self.usdBalance = usdBalance
            self.btcBalance = btcBalance
            self.averageCost = averageCost
        }
    }

    @Model final class TradeModel {
        var orderID: UUID
        var number: Int
        var side: String
        var refusalReason: String?
        var btcAmount: String?
        var usdAmount: String?
        var price: String?
        var realisedProfit: String?
        var executedAt: Date

        init(
            orderID: UUID,
            number: Int,
            side: String,
            refusalReason: String?,
            btcAmount: String?,
            usdAmount: String?,
            price: String?,
            realisedProfit: String?,
            executedAt: Date
        ) {
            self.orderID = orderID
            self.number = number
            self.side = side
            self.refusalReason = refusalReason
            self.btcAmount = btcAmount
            self.usdAmount = usdAmount
            self.price = price
            self.realisedProfit = realisedProfit
            self.executedAt = executedAt
        }
    }
}

enum WalletMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [WalletSchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
