import SwiftUI
import UniformTypeIdentifiers

struct BackupItem: Codable {
    var name: String
    var amount: Double
    var firstDue: Date
    var months: Int
    var paid: [Int]
    var type: String
    var bank: String
    var last4: String
    var limit: Double
    var remind: Bool
    var image: Data?

    init(_ emi: EMI) {
        name = emi.name; amount = emi.amount; firstDue = emi.firstDue; months = emi.months
        paid = emi.paid; type = emi.type; bank = emi.bank; last4 = emi.last4
        limit = emi.limit; remind = emi.remind; image = emi.cardImage
    }

    func makeEMI() -> EMI {
        let emi = EMI(name: name, amount: amount, firstDue: firstDue, months: months, alreadyPaid: 0,
                      type: LoanType(rawValue: type) ?? .personal, bank: bank, last4: last4, limit: limit)
        emi.paid = paid
        emi.remind = remind
        emi.cardImage = image
        return emi
    }
}

struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var items: [BackupItem]

    init(items: [BackupItem]) { self.items = items }

    init(configuration: ReadConfiguration) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        items = try decoder.decode([BackupItem].self, from: configuration.file.regularFileContents ?? Data())
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .prettyPrinted
        return FileWrapper(regularFileWithContents: try encoder.encode(items))
    }
}
