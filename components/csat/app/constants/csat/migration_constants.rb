# frozen_string_literal: true

module Csat
  module MigrationConstants
    S_DISPLAY_OPERATOR_MAPPING = {
      'is' => 'IS',
      'is_not' => 'IS_NOT',
      'includes' => 'INCLUDES',
      'does_not_include' => 'NOT_INCLUDES',
      'is_empty' => 'EMPTY',
      'is_not_empty' => 'NOT_EMPTY'
    }

    S_ACTION_MAPPING = {
      'hide' => 'HIDE',
      'show' => 'SHOW'
    }

    S_SCALE_RANGE = {
      3 => [
        { 'id': '1', 'min': 1, 'max': 1, 'label': 'negative' },
        { 'id': '2', 'min': 2, 'max': 2, 'label': 'neutral' },
        { 'id': '3', 'min': 3, 'max': 3, 'label': 'positive' }
      ],
      4 => [
        { 'id': '1', 'min': 1, 'max': 2, 'label': 'negative' },
        { 'id': '2', 'min': 3, 'max': 3, 'label': 'neutral' },
        { 'id': '3', 'min': 4, 'max': 4, 'label': 'positive' }
      ],
      5 => [
        { 'id': '1', 'min': 1, 'max': 2, 'label': 'negative' },
        { 'id': '2', 'min': 3, 'max': 4, 'label': 'neutral' },
        { 'id': '3', 'min': 5, 'max': 5, 'label': 'positive' }
      ]
    }

    S_EMOJI_ICON = {
      101 => '😃',
      102 => '😊',
      201 => '😐',
      301 => '😟',
      302 => '😡'
    }

    S_VALUE_CONVERTION_FOR_DATATYPE = {
      'default_ticket_type' => true,  # value to id integer
      'custom_dropdown' => false,
      'custom_text' => false,
      'default_text' => false,
      'default_subject' => false,
      'default_source' => true, # value to id integer
      'default_requester' => true, # value to id integer
      'custom_paragraph' => false,
      'default_urgency' => true, # value to id integer
      'default_impact' => true, # value to id integer
      'default_agent' => true, # value to id integer
      'default_department' => true, # value to id integer
      'default_status' => false, # Not applicable in CSAT
      'default_priority' => true, # value to id integer
      'default_group' => false,
      'default_assignee' => false, # Not applicable in CSAT
      'default_tags' => false, # Not applicable in CSAT
      'custom_lookup' => true, # { asset => id, value, asset_tag/email }
      'default_description' => false, # Not applicable in CSAT
      'default_category' => false,
      'custom_checkbox' => true,
      'custom_number' => false,
      'custom_multi_select_dropdown' => true, # id to value
      'custom_multi_lookup' => true, # { id, value }
      'custom_date' => false, # Not applicable in CSAT
      'custom_decimal' => false,
      'custom_content' => false, # Not applicable in CSAT
      'nested_field' => false,
      'nested_child' => false,
      'default_workspace' => true
    }

    # Below names in CSAT is either changed/missing from ticket fields and transform to different name in SurveyServ trigger
    S_DEFAULT_FIELDS = {
      'responder_id'           => { name: 'agent', type: 'default_requester' },
      'group_id'               => { name: 'group', type: 'default_group' },
      'resolution_notes_data'  => { name: 'resolution_notes_data', type: 'default_text' },
      'sub_category'           => { name: 'sub_category', type: 'default_category' },
      'department_id'          => { name: 'department', type: 'default_department' },
      'workspace_id'           => { name: 'workspace_id', type: 'default_workspace' }
    }
  end
end
