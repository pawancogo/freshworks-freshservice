# frozen_string_literal: true

module Workload::WlmEntityHelper
  private

  def initialize_entity(args)
    @entity = wlm_entity(args[:entity_id], args[:entity_type])
    @entity_id = args[:entity_id]
    @entity_type = args[:entity_type]
    @owner_id = @entity&.owner_id || args[:owner_id]
  end

  def wlm_entity(id, entity_type)
    return if entity_type == 'ProjectTask'
    @account.send(Workload::Constants::WLM_ENTITY_TYPE_BY_RELATION[entity_type.to_sym]).find_by(id: id)
  end
end
