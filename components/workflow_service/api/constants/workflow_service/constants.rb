# frozen_string_literal: true
module WorkflowService
  module Constants
    PERMITTED_PARAMS = %i(workspace_id module_id status workflow_type page per_page search_term filter)
    DELETE_ACTIONS = %i(trash_index restore delete_forever)
    LOAD_OBJECT_EXCEPT = %i(trash_index bulk_restore bulk_delete_forever empty_trash)
    ALLOWED_SORT_BY_FIELDS = %w[last_updated workspace_id status name].freeze
    ALLOWED_ORDER_TYPES = %w[asc desc ASC DESC].freeze
    DEFAULT_SORT_BY_FIELD = 'last_updated'.freeze
    DEFAULT_ORDER_TYPE = 'desc'.freeze
  end
end
