# frozen_string_literal: true
module Ticket::TicketDelegatorHelper
  def responder_presence
    return unless responder_id
    responder = Account.current.agents_details_from_cache.detect { |x| x.id == responder_id }
    errors.add(:responder_id, 'Invalid Responder') if responder.nil?
  end

  def group_presence
    return unless group_id
    group = bound_context.groups_from_cache.detect { |x| x.id == group_id }
    errors.add(:group_id, 'Invalid Group') if group.nil?
  end

  def department_presence
    return unless department_id
    department = Account.current.departments.find_by(id: department_id)
    errors.add(:department_id, 'Invalid Department') if department.nil?
  end

  def group_responder_mapping
    return unless responder_id && errors[:responder_id].blank? && group_id && errors[:group_id].blank?
    mapping_result = bound_context.agent_groups.participant.where(user_id: responder_id, group_id: group_id).exists?
    errors.add(:responder_id, "Assigned agent isn't a member of the group.") unless mapping_result
  end

  def bound_context # Incase of global workspace we need have account level validation.
    @bound_context ||= current_context.try(:global_workspace?) ? Account.current : current_context
  end
end
