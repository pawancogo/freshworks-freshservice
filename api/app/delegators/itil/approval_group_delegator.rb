# frozen_string_literal: true
module Itil
  class ApprovalGroupDelegator < BaseDelegator
    attr_reader :params

    validate :validate_self_approval_restriction, if: -> { Account.current.block_self_approvals? && approver_ids.present? }
    validate :validate_approvers, if: -> { errors.blank? && approver_ids.present? }

    def initialize(params:)
      @params = params
    end

    private

    def validate_approvers
      approvers = Account.current.users.where(id: approver_ids)
      errors.add(approver_field_key, :notified_to_error) unless approvers.size.eql?(approver_ids.size)
    end

    def validate_self_approval_restriction
      current_user = User.current
      errors.add(approver_field_key, :self_approval_error) if approver_ids.include?(current_user.id) && !(current_user.privilege?(:view_admin) && current_user.privilege?(:admin_tasks))
    end

    def approver_ids
      @approver_ids ||= params.pluck(:notified_to).flatten.uniq.compact
    end

    def approver_field_key
      Current.private_api? ? :notified_to : :approver_ids
    end
  end
end
