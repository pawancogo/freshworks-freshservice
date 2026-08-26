module ChangeManagementConstants

	LOAD_OBJECT_EXCEPT = [:create_draft, :status_list, :used_status_list, :draft_and_publish, :get_fields_data, :matching_lifecycle, :matching_lifecycle_info].freeze

	ERROR_MESSAGE_MAP = {
      :empty_parent => "parent_id is null".freeze,
      :draft_parent => "parent life cycle is in draft state".freeze,
      :duplicate_draft => "parent life cycle already has draft".freeze,
      :not_a_draft => "life cycle is not in draft status".freeze,
      :draft_parent_change => "changing parent of existing draft".freeze,
      :draft_toggle_state => "life cycle is in draft state".freeze,
      :item_not_draft => "life cycle is not in draft state".freeze,
      :item_not_in_sync => "lifecycle_out_of_sync".freeze,
      :lifecycle_already_published => "lifecycle_already_published".freeze
    }

  REQUIRED_PARAM = :state_flow
  PERMITTED_PARAMS = [:name, :description, :parent_id, :workspace_id, :condition_data, :state_list, state_properties: {}, transitions:{}]
  ENTITY_FIELD_TYPES = %w[requester owner department group change_window]

end