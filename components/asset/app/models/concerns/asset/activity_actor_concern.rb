# frozen_string_literal: true
module Asset
  module ActivityActorConcern
    extend ActiveSupport::Concern

    included do
      after_commit :set_actor
    end
    def set_actor
      actor_hash = {}
      if Thread.current[:"va_action_#{id}_#{Account.current.id}"].present?
        actor_hash = { type: 19, id: 0, name: Enrichment::Constant::AUTOMATION_NAME_BY_TYPES[19] }
      elsif RequestStore.store[:discovery_author].present?
        actor_hash = { type: Enrichment::Constant::DISCOVERY_TYPE, id: 0, name: RequestStore.store[:discovery_author] }
      end
      @actor = Enrichment::Actor.new(actor_hash)
    end
  end
end
