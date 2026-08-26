# frozen_string_literal: true
class CabDelegator < BaseDelegator
  validate :common_members?, if: -> { self[:add_members].present? && self[:remove_members].present? }
  validate :valid_members?, if: -> { self[:add_members].present? || self[:remove_members].present? }

  def common_members?
    common_user_ids = self[:add_members].to_a & self[:remove_members].to_a
    return if common_user_ids.blank?
    errors.add(:members, :same_id_in_add_and_remove_members, list: common_user_ids.join(', '))
  end

  def valid_members?
    user_ids = self[:add_members].to_a | self[:remove_members].to_a
    valid_members = Account.current.users.where(id: user_ids).ids
    invalid_members = user_ids - valid_members
    return if invalid_members.blank?
    errors.add(:members, :invalid_list, list: invalid_members.join(', '))
  end
end
