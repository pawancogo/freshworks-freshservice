class Integrations::MsteamsRemoteId < RemoteIntegrationsMapping
	validates_uniqueness_of :remote_id
end
