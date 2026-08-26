# frozen_string_literal: true

class SecretGroupDelegator < BaseDelegator
  include AgentsHelper

  validate :validate_only_group_leader, if: -> { Account.current.secret_groups_enabled? && [:destroy, :forget, :convert_to_requester].include?(@action) }

  def initialize(record, item = nil, current_user, action)
    @user_id = item.user_id
    @current_user = current_user
    @item = item
    @action = action.to_sym
    super(item.user)
  end

  def validate_only_group_leader
    only_leader_groups = @item.only_leader_groups.map(&:id)
    return if only_leader_groups.blank?
    errors.add(:base, message: "only_group_leader_#{@action}", user_type: Account.current.msp_enabled? ? 'contact' : 'requester', only_group_ids: only_leader_groups.join(', '), code: 'operation_not_allowed')
  end
end
