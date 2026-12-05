import Foundation
import SwiftData
import SwiftUI

// MARK: - History (SwiftData)

@Model
final class DebateRecord {
    @Attribute(.unique) var id: UUID
    var topic: String
    var date: Date
    var rounds: Int
    var participantNames: String
    var messagesData: Data
    var summary: String

    init(topic: String, rounds: Int, participantNames: String, messages: [DebateMessage], summary: String = "") {
        self.id = UUID()
        self.topic = topic
        self.date = Date()
        self.rounds = rounds
        self.participantNames = participantNames
        self.messagesData = (try? JSONEncoder().encode(messages)) ?? Data()
        self.summary = summary
    }

    var messages: [DebateMessage] {
        (try? JSONDecoder().decode([DebateMessage].self, from: messagesData)) ?? []
    }
}

@MainActor
final class HistoryStore: ObservableObject {
    @Published var records: [DebateRecord] = []
    private var context: ModelContext?

    func attach(_ context: ModelContext) {
        self.context = context
        fetch()
    }

    func fetch() {
        guard let context else { return }
        let descriptor = FetchDescriptor<DebateRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        records = (try? context.fetch(descriptor)) ?? []
    }

    func save(topic: String, rounds: Int, participants: [AgentRole], messages: [DebateMessage]) {
        guard let context else { return }
        let summary = messages.first(where: { $0.phase == .summary })?.content ?? ""
        let record = DebateRecord(topic: topic, rounds: rounds,
                                  participantNames: participants.map(\.name).joined(separator: "、"),
                                  messages: messages, summary: summary)
        context.insert(record)
        try? context.save()
        fetch()
    }

    func delete(_ record: DebateRecord) {
        context?.delete(record)
        try? context?.save()
        fetch()
    }

    func rename(_ record: DebateRecord, to topic: String) {
        record.topic = topic
        try? context?.save()
        fetch()
    }
}

// MARK: - Providers & roles (UserDefaults JSON; keys stay in Keychain)

@MainActor
final class ProviderStore: ObservableObject {
    @Published var configs: [ProviderConfig] = []
    @Published var roles: [AgentRole] = []

    private let configsKey = "glassmind.providers.v1"
    private let rolesKey = "glassmind.roles.v1"

    init() {
        load()
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: configsKey),
           let decoded = try? JSONDecoder().decode([ProviderConfig].self, from: data) {
            configs = decoded
        }
        if let data = UserDefaults.standard.data(forKey: rolesKey),
           let decoded = try? JSONDecoder().decode([AgentRole].self, from: data) {
            roles = decoded
        }
        if roles.isEmpty { roles = AgentRole.defaultRoles }
    }

    private func persist() {
        UserDefaults.standard.set(try? JSONEncoder().encode(configs), forKey: configsKey)
        UserDefaults.standard.set(try? JSONEncoder().encode(roles), forKey: rolesKey)
    }

    // MARK: Providers

    func addProvider(_ config: ProviderConfig) {
        configs.append(config)
        persist()
    }

    func updateProvider(_ config: ProviderConfig) {
        guard let index = configs.firstIndex(where: { $0.id == config.id }) else { return }
        configs[index] = config
        persist()
    }

    func deleteProvider(_ config: ProviderConfig) {
        configs.removeAll { $0.id == config.id }
        KeychainStore.shared.delete(forKey: config.keychainKey)
        persist()
    }

    func setKey(_ key: String, for config: ProviderConfig) {
        _ = KeychainStore.shared.save(key, forKey: config.keychainKey)
    }

    func clearKey(for config: ProviderConfig) {
        KeychainStore.shared.delete(forKey: config.keychainKey)
    }

    func testConnection(_ config: ProviderConfig) async -> Result<String, Error> {
        let provider = ProviderFactory.make(config: config)
        do {
            let result = try await provider.test()
            return .success(result)
        } catch {
            return .failure(error)
        }
    }

    // MARK: Roles

    func addRole(_ role: AgentRole) {
        roles.append(role)
        persist()
    }

    func updateRole(_ role: AgentRole) {
        guard let index = roles.firstIndex(where: { $0.id == role.id }) else { return }
        roles[index] = role
        persist()
    }

    func deleteRole(_ role: AgentRole) {
        roles.removeAll { $0.id == role.id }
        persist()
    }
}
