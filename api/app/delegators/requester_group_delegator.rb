# frozen_string_literal: true

class RequesterGroupDelegator < BaseDelegator
  validate :valid_requester, if: -> { self[:requester_id].present? }
  validate :check_manual_group
  validate :validate_workspace_id, if: -> { self[:workspace_id].present? }

  def initialize(params, requester_group)
    @requester_group = requester_group
    super(params)
  end

  private

  attr_reader :requester_group

  def valid_requester
    requester_details = Contacts::FetchService.new(workspace_id: requester_group.workspace_id).call.exists?(self[:requester_id].to_i)
    errors.add(:member_id, :requester_not_found) unless requester_details
  end

  def check_manual_group
    errors.add(:group_type, :only_manual_groups_can_be_updated) unless requester_group.manual_addition
  end

  def validate_workspace_id
    errors.add(:workspace_id, message: :invalid_group_workspace_id_param, group_id: requester_group.id, ws_id: self[:workspace_id] ) unless requester_group.workspace_id.eql?(self[:workspace_id])
  end
end
