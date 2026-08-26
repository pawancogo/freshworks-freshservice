# frozen_string_literal: true
module FormService
  module Field
    class Constants
      CHOICE_ID_TABLE = 'formserv_field_choice_id_generator'
      FIELD_ID_TABLE = 'formserv_field_id_generator'
      FIELD_TYPE_BY_NAME = {
        category: 'default_category',
        status: 'default_status'
      }.freeze
      LEGACY_TO_FORMSERV_FIELD_TYPE = {
        'nested_field' => 'custom_dropdown',
        'nested_child' => 'custom_dropdown',
        'default_agent' => 'custom_dropdown',
        'default_category' => 'custom_dropdown',
        'default_department' => 'custom_dropdown',
        'default_description' => 'custom_paragraph',
        'default_group' => 'custom_dropdown',
        'default_impact' => 'custom_dropdown',
        'default_planned_effort' => 'custom_text',
        'default_planned_end_date' => 'custom_date',
        'default_planned_start_date' => 'custom_date',
        'default_priority' => 'custom_dropdown',
        'default_requester' => 'custom_dropdown',
        'default_status' => 'custom_dropdown',
        'default_subject' => 'custom_text',
        'default_workspace' => 'custom_dropdown'
      }.freeze
    end
  end
end
