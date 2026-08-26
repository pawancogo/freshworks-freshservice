# frozen_string_literal: true
module Itil::ApiApprovalsConstants
  INDEX_FIELDS = %w(ticket_id type)
  UPDATE_FIELDS = [approval_status: [:id]]
  CREATE_FIELDS = %w(ticket_id approval_type email_content approver_id notified_to approval_group_id).freeze
  PRIVATE_API_CREATE_FIELDS = (CREATE_FIELDS.without('approval_group_id') | %w(approval_status remark)).freeze
  PRIVATE_API_UPDATE_FIELDS = %w(approval_status remark).freeze
  FIELD_MAPPINGS = { notified_to: :approver_id }.freeze
  PUBLIC_FILTER_API_FILEDS = %w(parent approver_id status parent_id level page delegatee_id).freeze
  PUBLIC_FILTER_API_MANDATORY_FIELDS = %w(approver_id status parent_id delegatee_id).freeze
  INPUT_FIELDS_TO_DB_COLUMNS_MAPPING = {approver_id: 'member_id', status: 'approval_status', parent_id: 'approvable_id', level: 'level_id', delegatee_id: 'delegatee_id'}.freeze
  MODULE_TO_CLASS_MAPPING = {'ticket' => 'Helpdesk::Ticket', 'change' => 'Itil::Change'}.freeze
  PUBLIC_FILTER_APPROVAL_STATUS = %w(requested approved rejected cancelled)
end
