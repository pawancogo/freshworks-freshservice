# frozen_string_literal: true
module Sandbox::TableInfo
  TABLE_ORDER = {
      "AccountAdditionalSettings" => nil,
      'Workspace' => nil,
      "Features::Feature" => nil,
      "PasswordPolicy" => nil,
      "Survey" => nil,
      "Role" => nil,
      "Config::Config" => nil,
      "ContactForm" => nil,
      "ContactField" => {
          "ContactFieldChoice" => "custom_field_choices"
      },
      "Cmdb::Location" => nil,
      "DayPassConfig" => nil,
      "ScoreboardLevel" => nil,
      'BusinessCalendar' => nil,
      'WorkSchedule' => nil,
      "User" => {
          "UserEmail" => "user_emails",
          "UserRole" => "user_roles",
          "ContactFieldData" => "flexifield",
          "Agent" => "agent"
      },
      'WorkspacePrivilege' => nil,
      "Group" => {
          "AgentGroup" => "agent_groups"
      },
      "Itil::RequesterGroup" => nil,
      "DepartmentForm" => nil,
      "Itil::Department" => {
          "Itil::DepartmentUser" => "department_users",
          "DepartmentFormFieldData" => "flexifield_0"
      },
      "ServiceForm" => nil,
      "Helpdesk::Tag" => nil,
      "FlexifieldDef" => nil,
      "Helpdesk::TicketField" => {
          "Helpdesk::NestedTicketField" => "nested_ticket_fields",
          "Helpdesk::TicketStatus" => "ticket_statuses",
          "Helpdesk::PicklistValue" => "level1_picklist_values",
          "FlexifieldDefEntry" => "flexifield_def_entry",
          "Helpdesk::Section" => "sections",
          "Helpdesk::SectionField" => "section_fields",
          "Helpdesk::SectionPicklistValueMapping" => "section_picklist_mappings",
          'Helpdesk::TicketFieldWsMapping' => 'workspace_field_mappings',
          "Helpdesk::FieldChoiceWsMapping" => 'field_choice_ws_mappings'
      },
      "Helpdesk::TicketSource" => nil,
      "Itil::CustomFormField" => {
          "Itil::NestedField" => "nested_fields",
          "Itil::Status" => "itil_statuses",
          "Itil::PicklistValue" => "picklist_values",
          'Itil::CustomFormFieldWsMapping' => 'workspace_field_mappings',
          'Itil::FieldChoiceWsMapping' => 'field_choice_ws_mappings'
      },
      'Itil::Credentials' => nil,
      "Itil::SharedPicklistValue"=>nil,
      "DocumentTemplate" => {
        'Itil::DocumentTemplateAttachment' => 'attachment'
      },
      "Catalog::Category"=>nil,
      'Catalog::Item' => {
        'Catalog::AdditionalItem' => 'item_mappings',
        'Itil::Attachment' => 'icon',
        'Catalog::GroupVisibility' => 'group_visibilities'
      },
      'Cmdb::CiType' => {
        'Cmdb::CiTypeField' => ['ci_type_fields', {
          'Cmdb::CiTypeFieldValues' => 'ci_type_field_values',
          'Cmdb::NestedField' => 'nested_fields',
          'Cmdb::PicklistValue' => 'picklist_values'
        }]
      },
      'Itil::Vendor' => nil,
      'Itil::Product' => {
        'Itil::ProductVendor' => 'product_vendors'
      },
      'Cmdb::Finance::Depreciation' => nil,
      'Cmdb::ConfigItem' => {
        'Cmdb::CiLevel_0Field' => 'cmdb_ci_level_0_field',
        'Cmdb::CiLevel_1Field' => 'cmdb_ci_level_1_field',
        'Cmdb::CiLevel_2Field' => 'cmdb_ci_level_2_field',
        'Cmdb::CiLevel_3Field' => 'cmdb_ci_level_3_field',
        'Cmdb::CiLevel_4Field' => 'cmdb_ci_level_4_field',
      },
      'Itil::BusinessObject' => nil,
      'Lego::LegoRecord' => nil,
      'BusinessCalendarPolicy' => nil,
      'Helpdesk::SlaPolicy' => {
          'Helpdesk::SlaDetail' => 'sla_details'
      },
      'Helpdesk::OlaPolicy' => {
          'Helpdesk::OlaDetail' => 'ola_details'
      },
      "StateMachine::StateFlow" => {
        "StateMachine::StateTransition" => "state_transitions"
      },
      'Itil::Domain' => nil,
      'Workflow::WfBase' => {
          'Workflow::WorkflowEvent' => 'events',
          'Workflow::WorkflowNode' => 'nodes'
      },
      'BusinessRule' => nil,
      'IntelligentAssignment::Policy' => nil
  }

  TABLE_DEPENDENCY = {
      'Workspace' => nil,
      'WorkspacePrivilege' => {
          "ScoreboardLevel" => "scoreboard_level_id"
      },
      "BusinessCalendar" => nil,
      'BusinessCalendarPolicy' => {
        'BusinessCalendar' => 'business_calendar_id'
      },
      "Role" => nil,
      "ScoreboardLevel" => nil,
      "Config::Config" => nil,
      "ContactForm" => nil,
      "ContactField" => nil,
      "ContactFieldChoice" => {
          "ContactField" => "contact_field_id"
      },
      "Cmdb::Location" => {
          "Cmdb::Location" => "ancestry"
      },
      "User" => {
          "Cmdb::Location" => "location_id"
      },
      "UserEmail" => {
          "User" => "user_id"
      },
      "UserRole" => {
          "User" => "user_id",
          "Role" => "role_id"
      },
      "ContactFieldData" => {
          "User" => "user_id"
      },
      "Agent" => {
          "User" => "user_id",
          "ScoreboardLevel" => "scoreboard_level_id"
      },
      "Group" => {
          "User" => "escalate_to", "BusinessCalendar" => "business_calendar_id"
      },
      "AgentGroup" => {
          "User" => "user_id", "Group" => "group_id"
      },
      "Itil::RequesterGroup" => nil,
      "DepartmentForm" => nil,
      "Itil::Department" => {
        "User" => "head_id"
      },
      "Itil::DepartmentUser" => {
          "Itil::Department" => "department_id",
          "User" => "user_id"
      },
      "DepartmentFormFieldData" => {
          "Itil::Department" => "department_id"
      },
      "ServiceForm" => nil,
      "Helpdesk::SlaPolicy" => nil,
      "Helpdesk::SlaDetail" => {
          "Helpdesk::SlaPolicy" => "sla_policy_id"
      },
      'Helpdesk::OlaPolicy' => nil,
      'Helpdesk::OlaDetail' => {
          'Helpdesk::OlaPolicy' => 'sla_policy_id'
      },
      "Helpdesk::Tag" => nil,
      "FlexifieldDefEntry" => nil,
      "Helpdesk::TicketField" => {
          "FlexifieldDefEntry" => "flexifield_def_entry_id"
      },
      "Helpdesk::NestedTicketField" => {
          "Helpdesk::TicketField" => "ticket_field_id",
          "FlexifieldDefEntry" => "flexifield_def_entry_id"
      },
      "Helpdesk::PicklistValue" => nil,
      "Helpdesk::Section" => {
          "Helpdesk::TicketField" => "field_id"
      },
      "Helpdesk::SectionField" => {
          "Helpdesk::TicketField" => "base_field_id",
          "Helpdesk::Section" => "section_id"
      },
      "Helpdesk::SectionPicklistValueMapping" => {
          "Helpdesk::Section" => "section_id",
          "Helpdesk::PicklistValue" => "picklist_id"
      },
      "Helpdesk::TicketStatus" => {
          "Helpdesk::TicketField" => "ticket_field_id"
      },
      "Helpdesk::TicketSource" => nil,
      'Helpdesk::TicketFieldWsMapping' => {
        'Helpdesk::TicketField' => "field_id",
      },
      'Helpdesk::FieldChoiceWsMapping' => {
        'Helpdesk::TicketField' => "field_id",
      },
      "Itil::CustomFormField" => nil,
      "Itil::NestedField" => {
          "Itil::CustomFormField" => "custom_form_field_id"
      },
      "Itil::PicklistValue" => nil,
      "Itil::SharedPicklistValue" => {
          "Itil::SharedPicklistValue" => "shareable_id"
      },
      "Itil::Status" => {
          "Itil::CustomFormField" => "custom_field_id"
      },
      'Itil::CustomFormFieldWsMapping' => {
        'Itil::CustomFormField' => "field_id"
      },
      'Itil::FieldChoiceWsMapping' => {
        'Itil::CustomFormField' => "field_id"
      },
      "Itil::Credentials" => nil,
      "Catalog::Category" => nil,
      "Catalog::Item" => {
        "Catalog::Category" => "category_id",
        "Cmdb::CiType" => "ci_type_id",
        "DocumentTemplate" => "template_id"
      },
      "Catalog::AdditionalItem" => {
        "Catalog::Item" => "additional_item_id"
      },
      "Catalog::ItemField" => {
        "Catalog::Item" => "item_id"
      },
      "Catalog::NestedField" => {
        "Catalog::ItemField" => "item_field_id"
      },
      "Catalog::ItemPicklistValue" => {
        "Catalog::ItemField" => "pickable_id",
        "Catalog::ItemPicklistValue" => "pickable_id"
      },
      "DocumentTemplate" => nil,
      'Itil::Attachment' => {
        'Catalog::Item' => 'attachable_id'
      },
      'Itil::DocumentTemplateAttachment' => {
        'DocumentTemplate' => 'attachable_id'
      },
      'Catalog::GroupVisibility' => {
        'Catalog::Item' => 'item_id',
        "Group" => "group_id",
        "Itil::RequesterGroup" => "group_id"
      },
      "StateMachine::StateFlow" => {
        "User" => "last_updated_user_id"
      },
      "StateMachine::StateTransition" => {
        "StateMachine::StateFlow" => "state_flow_id"
      },
      'Cmdb::CiType' => {
        'Cmdb::CiType' => 'parent_ci_type'
      },
      'Cmdb::CiTypeField' => {
        'Cmdb::CiType' => 'ci_type_id'
      },
      'Cmdb::CiTypeFieldValues' => {
        'Cmdb::CiTypeField' => 'ci_type_field_id'
      },
      'Cmdb::NestedField' => {
        'Cmdb::CiTypeField' => 'ci_type_field_id'
      },
      'Cmdb::PicklistValue' => {
        'Cmdb::CiTypeField' => 'pickable_id',
        'Cmdb::PicklistValue' => 'pickable_id'
      },
      'Itil::Vendor' => nil,
      'Itil::Product' => {
        'Cmdb::CiType' => 'ci_type_id'
      },
      'Itil::ProductVendor' => {
        'Itil::Product' => 'product_id',
        'Itil::Vendor' => 'vendor_id'
      },
      'Itil::Domain' => {
        'Itil::Department' => 'department_id'
      },
      'Cmdb::Finance::Depreciation' => nil,
      "Cmdb::ConfigItem" => {
        "Cmdb::Location" => "location_id",
        "Cmdb::CiType" => "ci_type_id",
        "Group" => "group_id",
        "User" => "user_id",
        "Itil::Department" => "department_id",
        "Cmdb::Finance::Depreciation" => "depreciation_id",
      },
      "Cmdb::CiLevel_0Field" => {
        "Cmdb::ConfigItem" => "config_item_id",
        'Itil::Product' => 'bigint_ci_01',
        'Itil::Vendor' => 'bigint_ci_02'
      },
      "Cmdb::CiLevel_1Field" => {
        "Cmdb::ConfigItem" => "config_item_id"
      },
      "Cmdb::CiLevel_2Field" => {
        "Cmdb::ConfigItem" => "config_item_id"
      },
      "Cmdb::CiLevel_3Field" => {
        "Cmdb::ConfigItem" => "config_item_id"
      },
      "Cmdb::CiLevel_4Field" => {
        "Cmdb::ConfigItem" => "config_item_id"
      },
      'Itil::BusinessObject' => nil,
      'Lego::LegoRecord' => nil,
      'Workflow::WfBase' => {
          'Workflow::WfBase' => 'parent_id'
      },
      'Workflow::WorkflowEvent' => {
          'Workflow::WfBase' => 'workflow_id'
      },
      'Workflow::WorkflowNode' => {
          'Workflow::WorkflowEvent' => 'wf_event_id'
      },
      'BusinessRule' => nil
  }

  CLONE_DEPENDENCY = {
      'Workspace' => nil,
      'WorkspacePrivilege' => {
          "ScoreboardLevel" => "scoreboard_level_id"
      },
      "Features::Feature" => nil,
      "PasswordPolicy" => nil,
      "AccountAdditionalSettings" => nil,
      "Config::Config" => nil,
      "DayPassConfig" => nil,
      "Survey" => nil,
      "BusinessCalendar" => nil,
      "BusinessCalendarPolicy" => {
        'BusinessCalendar' => 'business_calendar_id'
      },
      "WorkSchedule" => {
        "BusinessCalendar" => "business_calendar_id"
      },
      "Role" => nil,
      "ScoreboardLevel" => nil,
      "ContactForm" => nil,
      "ContactField" => {
          "ContactForm" => "contact_form_id"
      },
      "ContactFieldChoice" => {
          "ContactField" => "contact_field_id"
      },
      "Cmdb::Location" => {
          "Cmdb::Location" => "ancestry"
      },
      "User" => {
          "Cmdb::Location" => "location_id",
          "WorkSchedule" => "work_schedule_id"
      },
      "UserEmail" => {
          "User" => "user_id"
      },
      "UserRole" => {
          "User" => "user_id",
          "Role" => "role_id"
      },
      "ContactFieldData" => {
          "User" => "user_id"
      },
      "Agent" => {
          "User" => "user_id",
          "ScoreboardLevel" => "scoreboard_level_id"
      },
      "Group" => {
          "User" => "escalate_to",
          "BusinessCalendar" => "business_calendar_id"
      },
      "AgentGroup" => {
          "User" => "user_id",
          "Group" => "group_id"
      },
      "Itil::RequesterGroup" => nil,
      "DepartmentForm" => nil,
      "Itil::Department" => {
          "User" => "head_id"
      },
      "Itil::DepartmentUser" => {
          "Itil::Department" => "department_id",
          "User" => "user_id"
      },
      "DepartmentFormFieldData" => {
          "Itil::Department" => "department_id"
      },
      "ServiceForm" => nil,
      "Helpdesk::SlaPolicy" => nil,
      "Helpdesk::SlaDetail" => {
          "Helpdesk::SlaPolicy" => "sla_policy_id"
      },
      'Helpdesk::OlaPolicy' => nil,
      'Helpdesk::OlaDetail' => {
          'Helpdesk::OlaPolicy' => 'sla_policy_id'
      },
      "FlexifieldDef" => nil,
      "FlexifieldDefEntry" => {
          "FlexifieldDef" => "flexifield_def_id"
      },
      "Helpdesk::Tag" => nil,
      "Helpdesk::TicketField" => {
          "FlexifieldDefEntry" => "flexifield_def_entry_id"
      },
      "Helpdesk::NestedTicketField" => {
          "Helpdesk::TicketField" => "ticket_field_id",
          "FlexifieldDefEntry" => "flexifield_def_entry_id"
      },
      "Helpdesk::PicklistValue" => nil,
      "Helpdesk::Section" => {
          "Helpdesk::TicketField" => "field_id"
      },
      "Helpdesk::SectionField" => {
          "Helpdesk::TicketField" => "base_field_id",
          "Helpdesk::Section" => "section_id"
      },
      "Helpdesk::SectionPicklistValueMapping" => {
          "Helpdesk::Section" => "section_id",
          "Helpdesk::PicklistValue" => "picklist_id"
      },
      "Helpdesk::TicketStatus" => {
          "Helpdesk::TicketField" => "ticket_field_id"
      },
      "Helpdesk::TicketSource" => nil,
      'Helpdesk::TicketFieldWsMapping' => {
        'Helpdesk::TicketField' => "field_id",
      },
      'Helpdesk::FieldChoiceWsMapping' => {
        'Helpdesk::TicketField' => "field_id",
      },
      "Itil::CustomFormField" => nil,
      "Itil::NestedField" => {
          "Itil::CustomFormField" => "custom_form_field_id"
      },
      "Itil::PicklistValue" => nil,
      "Itil::SharedPicklistValue" => {
          "Itil::SharedPicklistValue" => "shareable_id"
      },
      "Itil::Status" => {
          "Itil::CustomFormField" => "custom_field_id"
      },
      'Itil::CustomFormFieldWsMapping' => {
        'Itil::CustomFormField' => "field_id"
      },
      'Itil::FieldChoiceWsMapping' => {
        'Itil::CustomFormField' => "field_id"
      },
      "Itil::Credentials" => nil,
      "Catalog::Category" => nil,
      "Catalog::Item" => {
          "Catalog::Category" => "category_id",
          "Cmdb::CiType" => "ci_type_id",
          "DocumentTemplate" => "template_id"
      },
      "Catalog::AdditionalItem" => {
        "Catalog::Item" => "additional_item_id"
      },
      "Catalog::ItemField" => {
          "Catalog::Item" => "item_id"
      },
      "Catalog::NestedField" => {
          "Catalog::ItemField" => "item_field_id"
      },
      "Catalog::ItemPicklistValue" => {
          "Catalog::ItemField" => "pickable_id",
          "Catalog::ItemPicklistValue" => "pickable_id"
      },
      "DocumentTemplate" => nil,
      'Itil::Attachment' => {
        'Catalog::Item' => 'attachable_id'
      },
      'Itil::DocumentTemplateAttachment' => {
        'DocumentTemplate' => 'attachable_id'
      },
      'Catalog::GroupVisibility' => {
        'Catalog::Item' => 'item_id',
        "Group" => "group_id",
        "Itil::RequesterGroup" => "group_id"
      },
      "StateMachine::StateFlow" => {
          "User" => "last_updated_user_id"
      },
      "StateMachine::StateTransition" => {
          "StateMachine::StateFlow" => "state_flow_id"
      },
      'Cmdb::CiType' => {
        'Cmdb::CiType' => 'parent_ci_type'
      },
      'Cmdb::CiTypeField' => {
        'Cmdb::CiType' => 'ci_type_id'
      },
      'Cmdb::CiTypeFieldValues' => {
        'Cmdb::CiTypeField' => 'ci_type_field_id'
      },
      'Cmdb::NestedField' => {
        'Cmdb::CiTypeField' => 'ci_type_field_id'
      },
      'Cmdb::PicklistValue' => {
        'Cmdb::CiTypeField' => 'pickable_id',
        'Cmdb::PicklistValue' => 'pickable_id'
      },
      'Itil::Vendor' => nil,
      'Itil::Product' => {
        'Cmdb::CiType' => 'ci_type_id'
      },
      'Itil::ProductVendor' => {
        'Itil::Product' => 'product_id',
        'Itil::Vendor' => 'vendor_id'
      },
      'Itil::Domain' => {
        'Itil::Department' => 'department_id'
      },
      'Itil::BusinessObject' => nil,
      'Lego::LegoRecord' => nil,
      "Workflow::WfBase" => {
          "Workflow::WfBase" => "parent_id"
      },
      "Workflow::WorkflowEvent" => {
          "Workflow::WfBase" => "workflow_id"
      },
      "Workflow::WorkflowNode" => {
          "Workflow::WorkflowEvent" => "wf_event_id"
      },
      'BusinessRule' => nil,
      'IntelligentAssignment::Policy' => nil
  }
end
