class Integrations::SharepointRemoteIntegration < RemoteIntegrationsMapping
  validates :remote_id, presence: true
end
