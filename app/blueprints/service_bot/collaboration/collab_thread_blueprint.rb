class ServiceBot::Collaboration::CollabThreadBlueprint < ApplicationBlueprint
  view :thread_notification do
    fields 'id', 'members', 'conversation', 'realm_thread_url'
    field :initiator do |thread, options|
      agent = Account.current.agents_from_cache.detect { |agent| agent.user_id == options.dig(:created_by) }
      agent.present? ? agent.user_id : nil
    end
  end
end
