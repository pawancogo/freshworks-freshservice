# frozen_string_literal: true
module Itil
  module ApiApprovalGroupsConstants
    PRIVATE_APPROVAL_GROUP_FIELDS = %w(name approval_type email_content notified_to).freeze
    PUBLIC_APPROVAL_GROUP_FIELDS = %w(approval_status name approval_type email_content approver_ids).freeze

    PRIVATE_CREATE_FIELDS = { 'approval_groups' => PRIVATE_APPROVAL_GROUP_FIELDS }.freeze

    PRIVATE_UPDATE_FIELDS = PRIVATE_APPROVAL_GROUP_FIELDS.freeze
    PUBLIC_UPDATE_FIELDS = PUBLIC_APPROVAL_GROUP_FIELDS.freeze
    PUBLIC_CREATE_FIELDS = PUBLIC_APPROVAL_GROUP_FIELDS.freeze
  end
end
