# frozen_string_literal: true

class AgentMemberObserverTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    member_observer_hash = {}
    if object.is_a?(Agent)
      member_observer_hash.tap do
        member_observer_hash[:member_of] = object.member_group_ids_from_cache || []
        member_observer_hash[:group_ids] = object.member_group_ids_from_cache || [] if !Account.current.block_agent_deprecated_attrs? || Current.private_api?
        member_observer_hash[:observer_of] = object.observer_group_ids_from_cache || [] if Account.current.features_included?(:agent_assignability)
      end
    elsif object.is_a?(Group)
      agent_groups = object.agent_groups.to_a
      members = agent_groups.filter_map { |agent_group| agent_group.user_id unless agent_group.observer }

      member_observer_hash.tap do
        member_observer_hash[:members] = members
        member_observer_hash[:agent_ids] = members if !Account.current.block_agent_deprecated_attrs? || Current.private_api?
        member_observer_hash[:observers] = agent_groups.filter_map { |agent_group| agent_group.user_id if agent_group.observer } if Account.current.features_included?(:agent_assignability)
        member_observer_hash[:leaders] = agent_groups.filter_map { |agent_group| agent_group.user_id if agent_group.leader } if Account.current.features_included?(:secret_groups)
      end
    end
    result_hash.merge!(member_observer_hash)
  end
end
