# frozen_string_literal: true
module ReferenceForm
  module FieldConstants
    BASE_FIELDS = [:label, :placeholder, :required, :position, :field_type]
    CHOICES_FIELDS = [:value, :position, :level, :data_temp_id, dependent_ids: [choice: []]]
    FIELD_OPTIONS = [
      :visible_in_portal, :visible_in_agent_portal, :visible_in_public, :prepopulation_value,
      :displayed_to_requester, :requester_can_edit, :content_name, :pdf, :archived,
      :required_for_create, :required_for_closure, :data_source, :displayed_to_approver,
      :same_as_agent, :dependent, :date_only, :max_attachment_limit, :allowed_file_types, :validation_error_message, :validation_constraint, :validation_type, conditions: {}
    ]

    LINK_PARAMS = [:all_forms, :form_ids]

    CHOICES_FIELDS_UPDATE = CHOICES_FIELDS + [:id]

    NESTED_FIELDS = BASE_FIELDS + [
      choices: CHOICES_FIELDS,
      field_options: {},
      fields: BASE_FIELDS + [
        choices: CHOICES_FIELDS,
        field_options: {},
        fields: []
      ]
    ]

    NESTED_FIELDS_UPDATE = BASE_FIELDS + [
      :id, :parent_id, :type,
      choices: CHOICES_FIELDS_UPDATE,
      field_options: {},
      fields: BASE_FIELDS + [
        :id, :parent_id, :type,
        choices: CHOICES_FIELDS_UPDATE,
        field_options: {},
        fields: []
      ]
    ]

    PERMITTED_PARAMS = BASE_FIELDS + [
      fields: NESTED_FIELDS,
      choices: CHOICES_FIELDS,
      field_options: FIELD_OPTIONS,
      link: LINK_PARAMS
    ]

    PERMITTED_PARAMS_UPDATE = BASE_FIELDS + [
      fields: NESTED_FIELDS_UPDATE,
      choices: CHOICES_FIELDS_UPDATE,
      field_options: FIELD_OPTIONS
    ]

    FILTER_TYPES = { all: 'all', archived: 'archived', active: 'active' }
    PERMITTED_PARAMS_PUBLIC = BASE_FIELDS + [
      choices: CHOICES_FIELDS,
      field_options: FIELD_OPTIONS
    ]

    PERMITTED_PARAMS_UPDATE_PUBLIC = BASE_FIELDS + [
      choices: CHOICES_FIELDS_UPDATE,
      field_options: FIELD_OPTIONS
    ]

    SORT_BY_DIRECTIONS = { asc: 'asc', desc: 'desc' }
    SORT_BY_FIELDS = { label:'label', field_type: 'translated_field_type' }

    WS_PARAM = %w(workspace_id).freeze
    PRIVATE_API_INDEX_PARAMS = (WS_PARAM | %w(filter)).freeze

    BULK_ACTION_PARAMS = WS_PARAM + [ids: []]
    LINKED_FORMS_PARAMS = [:id, :workspace_id, :next_token, :prev_token, :per_page]
    CONSOLIDATED_FORMS_PARAMS = [:id, :workspace_id, :page, :per_page, :category_id, :search_term]
  end
end
