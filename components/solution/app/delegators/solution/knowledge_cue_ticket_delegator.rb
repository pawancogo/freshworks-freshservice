# frozen_string_literal: true
class Solution::KnowledgeCueTicketDelegator < BaseDelegator
  validate :group_presence, if: -> { group_id }
  validate :responder_presence, if: -> { responder_id }
  validate :group_responder_mapping, if: -> { responder_id && group_id }

  def group_responder_mapping
    mapping_result = Account.current.agent_groups.where(user_id: responder_id, group_id: group_id, observer: false).exists?
    errors.add(:group_responder_mapping, :invalid_group_responder_mapping) unless mapping_result
  end

  def group_presence
    group = Account.current.groups_from_cache.detect { |x| group_id == x.id }
    errors.add(:group, :invalid_agent_group_id) unless group.present?
  end

  def responder_presence
    responder = Account.current.agents_details_from_cache.detect { |x| x.id == responder_id }
    errors.add(:responder, :invalid_responder_id) unless responder.present?
  end
end
