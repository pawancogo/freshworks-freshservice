# frozen_string_literal: true
class RoleDelegator < BaseDelegator
  attr_accessor :privilege_list, :item
  validate :validate_copilot_license, if: -> { Account.current.freddy_copilot_addon? && copilot_privilege_added? }

  def initialize(record, params)
    @item = record
    @privilege_list = params[:privilege_list]
    super(record)
  end

=begin
  check available copilot license count with count of users who doesn't have copilot privilege but will get copilot privilege on update
=end
  def validate_copilot_license
    non_copilot_users_cnt = item.non_copilot_users.length
    return true if non_copilot_users_cnt.zero?
    errors.add(:user_roles, message: :copilot_license_limit_error, code: 'operation_not_allowed') if Account.current.available_co_pilot_count < non_copilot_users_cnt
  end

  private

=begin
  role doesnt have copilot privilege currently, but new privilege list has copilot privilege
=end
  def copilot_privilege_added?
    !item.co_pilot_abilities? && (Itil::RolesConstants.co_pilot_privileges & privilege_list.map(&:to_sym)).any?
  end
end
