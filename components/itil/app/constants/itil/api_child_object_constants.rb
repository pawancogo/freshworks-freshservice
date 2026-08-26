# Handles common constants for child objects such as Notes, Tasks
# frozen_string_literal: true
module Itil::ApiChildObjectConstants
  NO_PARAM_ROUTES = %w(destroy)
  PARENT_MAPPING = {"helpdesk_tickets" => "tickets", "itil_changes" => "itil_changes", "itil_problems" => "problems", "itil_releases" => "releases"}
  TYPE = "type"
  ALLOWED_CONTENT_TYPE_FOR_ACTION = { create: [:json, :multipart_form] }
  FILTER = 'filter'

  module Assets
    IMPACTED_SERVICES = 'impacted_services'
    CMDB_REQUEST_TYPE = %w(cmdb_request_type)
    ASSOCIATE_FIELDS = %w(item_ids) | CMDB_REQUEST_TYPE
    DETACH_FIELDS = %w(cmdb_request_id) | CMDB_REQUEST_TYPE
  end

  # constants specific to Note child objects
  module Notes
    ARRAY_FIELDS = %w(attachments)
    UPDATE_FIELDS = %w(body)
    INDEX_FIELDS = %w(include)
    CREATE_FIELDS = %w(notify_emails) | ARRAY_FIELDS | UPDATE_FIELDS
    CREATE_FIELDS_FOR_ADMIN = %w(created_at updated_at)
    CREATE_PRIVATE_FIELDS = Itil::ApiItilConstants::CLOUD_ATTACHMENTS | CREATE_FIELDS
    UPDATE_PRIVATE_FIELDS = UPDATE_FIELDS | ARRAY_FIELDS | Itil::ApiItilConstants::CLOUD_ATTACHMENTS
    PRIVATE = %w(private)
    SANITIZED_KEYS = { to_emails: 'notify_emails' }
    ALLOWED_INCLUDE_FIELDS = %w(user)
    INCLUDE_PRELOAD_MAPPING = { 'user' => :user }
  end

  # constants specific to Task child objects
  module Tasks
    FIELDS = %w(title user_id description owner_id group_id due_date status notify_before add_to_google br_validation_excludes)
    UPDATE_FIELDS = %w(title description owner_id group_id due_date status notify_before add_to_google br_validation_excludes)
    INDEX_FIELDS = %w(status filter q qf)
    REORDER_PARAMS = %w(stack_rank task_id)
    FILTER_TYPE = %w(autocomplete).freeze
    STATUS_FIELD_KEYS = %w(open_or_inprogress closed unresolved)
    SANITIZED_KEYS = {description: "description"}
    FIELD_MAPPINGS = {owner_id: :agent_id}.freeze
  end

  # Planning fields constants
  module Planning
    PLANNING_FIELD_MODULE_MAPPING = [
      [:problem, Problem::ProblemBlueprint, Itil::ProblemConstants.analysis_names_keys],
      [:itil_change, Change::ChangeBlueprint, Itil::ChangeConstants::ANALYSIS_LIST],
      [:release, Release::ReleaseBlueprint, Itil::ReleaseConstants.analysis_names_keys]
    ]
    BLUEPRINT_MAPPING = PLANNING_FIELD_MODULE_MAPPING.each_with_object({}) { |i, h| h[i[0]] = i[1] }.freeze
    TYPES_MAPPING = PLANNING_FIELD_MODULE_MAPPING.each_with_object({}) { |i, h| h[i[0]] = i[2] }.freeze

    UPDATE_FIELDS = %w(description attachments).freeze
    REQUIRED_PARAMS = %w(id type).freeze
    ATTACHMENT = 'attachments'
  end
end
