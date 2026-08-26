# frozen_string_literal: true
module Sandbox::ReverseSync::Constants
  TABLE_ASSOCIATIONS = {
    'Helpdesk::TicketField' => {
      preloader: [
        :nested_ticket_fields,
        :ticket_statuses,
        {
          picklist_values: [
            {
              picklist_values: [:picklist_values]
            }
          ]
        },
        :workspace_field_mappings,
        :field_choice_ws_mappings
      ]
    },
    'Itil::CustomFormField' => {
      preloader: [
        :nested_fields,
        :itil_statuses,
        {
          picklist_values: [
            {
              picklist_values: [:picklist_values]
            }
          ]
        },
        :workspace_field_mappings,
        :field_choice_ws_mappings
      ]
    },
    'Cmdb::CiTypeField' => {
      preloader: [
        :ci_type_field_values,
        :nested_fields,
        {
          picklist_values: [
            {
              sub_picklist_values: [:sub_picklist_values]
            }
          ]
        }
      ]
    },
    'ContactField' => {
      preloader: [:custom_field_choices]
    },
    'Workflow::WfBase' => {
      preloader: [
        {
          events: [:nodes]
        }
      ]
    },
    'Helpdesk::SlaPolicy' => {
      preloader: [:sla_details]
    },
    'Helpdesk::OlaPolicy' => {
      preloader: [:ola_details]
    },
    'User' => {
      preloader: [
        :user_emails,
        :user_roles,
        :flexifield,
        :agent,
        :workspace_privileges,
        :department_users
      ]
    },
    'Agent' => {
      preloader: [
        :workspace_privileges,
        :department_users,
        {
          user: [
            :user_roles,
            :agent
          ]
        }
      ]
    },
    'Itil::Department' => {
      preloader: [
        :department_users,
        :flexifield_0,
        :department_domains
      ]
    },
    'Itil::Cab' => {
      preloader: [:agent_groups]
    },
    'Itil::SharedPicklistValue' => {
      preloader: [
        {
          sub_picklist_values: [:sub_picklist_values]
        }
      ]
    }
  }

  MODULE_ASSOCIATORS = {
    'Helpdesk::TicketField'     => 'ticket_fields',
    'Itil::ProblemField'        => 'problem_fields',
    'Itil::ChangeField'         => 'change_fields',
    'Itil::ReleaseField'        => 'release_fields',
    'Cmdb::CiTypeField'         => 'ci_type_fields',
    'Workflow::WfBase'          => 'workflows',
    'Helpdesk::SlaPolicy'       => 'sla_policies',
    'Helpdesk::OlaPolicy'       => 'ola_policies',
    'Role'                      => 'roles',
    'User'                      => 'users',
    'Agent'                     => 'agents',
    'BusinessCalendar'          => 'all_business_calendars',
    'BusinessCalendarPolicy'    => 'business_calendar_policies',
    'Itil::Credentials'         => 'itil_credentials',
    'BusinessRule'              => 'business_rules',
    'Cmdb::Location'            => 'cmdb_locations',
    'Itil::Vendor'              => 'itil_vendors',
    'Itil::Product'             => 'itil_products',
    'ContactField'              => 'contact_fields',
    'Cmdb::CiType'              => 'ci_types',
    'Cmdb::Finance::Depreciation' => 'cmdb_depreciations',
    'Itil::ProductVendor'       => 'itil_product_vendors',
    'Itil::ChangeAnalysisField' => 'change_planning_fields',
    'Itil::RequesterGroup'      => 'requester_groups',
    'Itil::Cab'                 => 'cabs',
    'Itil::Department'          => 'departments',
    'WorkspacePrivilege'        => 'workspace_privileges',
    'Itil::Domain'              => 'all_domains',
    'Itil::SharedPicklistValue' => 'category_picklist_values',
    'Helpdesk::TicketSource'    => 'ticket_sources'
  }

  RS_MODEL_CONFIG = {
    'Helpdesk::TicketField' => {
      uniq_attributes: [:prefered_ff_col],
      transformer: 'FieldTransformer',
      position_config: {
        association: :workspace_field_mappings,
        mapper_name: 'Helpdesk::TicketFieldWsMapping'
      },
      transformable_attributes: [:prefered_ff_col],
      default_workspace: true,
      clear_cache_version: 'Helpdesk::TicketField',
      clear_cache: [:ticket_fields_from_cache],
      column_property_mapper: {
        prefered_ff_col: {
          mapper_class: 'ticket',
          mapper_key: 'field_ff_transform_mapper'
        }
      }
    },
    'Helpdesk::TicketFieldWsMapping' => {
      parent_object: :ticket_field,
      position_config: {
        read_attribute: {
          record_id: :field_id,
          record_pos: :position
        },
        avoid_prepare_data: true,
        reorder_scope: [:workspace_id]
      },
      transformable_attributes: [:field_id],
      column_property_mapper: {
        field_id: {
          mapper_class: 'Helpdesk::TicketField',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Helpdesk::NestedTicketField' => {
      transformer: 'FieldTransformer',
      uniq_attributes: [:prefered_ff_col],
      transformable_attributes: [
        :prefered_ff_col,
        :ticket_field_id
      ],
      column_property_mapper: {
        ticket_field_id: {
          mapper_class: 'Helpdesk::TicketField',
          mapper_key: 'import_mapper_info'
        },
        prefered_ff_col: {
          mapper_class: 'ticket_nested_field',
          mapper_key: 'field_ff_transform_mapper'
        }
      }
    },
    'Helpdesk::PicklistValue' => {
      uniq_attributes: [:display_id],
      choice_filter_attr: :pickable_id,
      parent_object: :pickable,
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:pickable_id, :pickable_type]
      },
      transformable_attributes: [
        :pickable_id,
        :display_id
      ],
      column_property_mapper: {
        pickable_id: {
          mapper_key: 'import_mapper_info',
          mapper_class: { method: :pickable_type },
          mapper_class_getter_type: :method
        },
        display_id: {
          mapper_key: 'pl_display_id_mapper',
          mapper_class: 'Helpdesk::PicklistValue'
        }
      }
    },
    'Helpdesk::TicketStatus' => {
      uniq_attributes: [:status_id],
      choice_filter_attr: :ticket_field_id,
      parent_object: :ticket_field,
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:ticket_field_id]
      },
      transformable_attributes: [:ticket_field_id],
      column_property_mapper: {
        ticket_field_id: {
          mapper_class: 'Helpdesk::TicketField',
          mapper_key: 'import_mapper_info'
        },
        status_id: {
          mapper_class: 'Helpdesk::TicketStatus',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Helpdesk::FieldChoiceWsMapping' => {
      transformable_attributes: [:field_id],
      column_property_mapper: {
        field_id: {
          mapper_class: 'Helpdesk::TicketField',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Helpdesk::TicketSource' => {
      uniq_attributes: [:choice_id],
      choice_filter_attr: :account_id,
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        }
      },
      source_field: true,
      transformable_attributes: [:choice_id],
      column_property_mapper: {
        choice_id: {
          mapper_class: 'Helpdesk::TicketSource',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Itil::ProblemField' => {
      uniq_attributes: [:column_name],
      transformer: 'FieldTransformer',
      position_config: {
        association: :workspace_field_mappings,
        mapper_name: 'Itil::CustomFormFieldWsMapping'
      },
      transformable_attributes: [:column_name],
      column_property_mapper: {
        column_name: {
          mapper_class: 'problem',
          mapper_key: 'field_ff_transform_mapper'
        }
      },
      default_workspace: true,
      clear_cache_version: 'Itil::ProblemField',
      clear_cache: [:problem_fields_from_cache]
    },
    'Itil::ChangeField' => {
      uniq_attributes: [:column_name],
      transformer: 'FieldTransformer',
      position_config: {
        association: :workspace_field_mappings,
        mapper_name: 'Itil::CustomFormFieldWsMapping'
      },
      transformable_attributes: [:column_name],
      column_property_mapper: {
        column_name: {
          mapper_class: 'change',
          mapper_key: 'field_ff_transform_mapper'
        }
      },
      default_workspace: true,
      clear_cache_version: 'Itil::ChangeField',
      clear_cache: [:change_fields_from_cache]
    },
    'Itil::ChangeAnalysisField' => {
      uniq_attributes: [:column_name],
      transformable_attributes: [:column_name],
      column_property_mapper: {
        column_name: {
          mapper_class: 'Itil::ChangeAnalysisField',
          mapper_key: 'field_ff_transform_mapper'
        }
      },
      clear_cache_version: 'Itil::ChangeAnalysisField'
    },
    'Itil::ReleaseField' => {
      uniq_attributes: [:column_name],
      transformer: 'FieldTransformer',
      position_config: {
        association: :workspace_field_mappings,
        mapper_name: 'Itil::CustomFormFieldWsMapping'
      },
      transformable_attributes: [:column_name],
      column_property_mapper: {
        column_name: {
          mapper_class: 'release',
          mapper_key: 'field_ff_transform_mapper'
        }
      },
      default_workspace: true,
      clear_cache_version: 'Itil::ReleaseField',
      clear_cache: [:release_fields_from_cache]
    },
    'Itil::CustomFormFieldWsMapping' => {
      parent_object: :itil_field,
      position_config: {
        read_attribute: {
          record_id: :field_id,
          record_pos: :position
        },
        avoid_prepare_data: true,
        reorder_scope: [:workspace_id]
      },
      transformable_attributes: [:field_id],
      column_property_mapper: {
        field_id: {
          mapper_key: 'import_mapper_info',
          mapper_class: { parent_object: :itil_field },
          mapper_class_getter_type: :parent_object
        }
      }
    },
    'Itil::NestedField' => {
      transformer: 'FieldTransformer',
      uniq_attributes: [:column_name],
      transformable_attributes: [
        :column_name,
        :custom_form_field_id
      ],
      column_property_mapper: {
        custom_form_field_id: {
          mapper_key: 'import_mapper_info',
          mapper_class: { parent_object: :custom_form_field },
          mapper_class_getter_type: :parent_object
        },
        column_name: {
          mapper_class: { parent_object: :custom_form_field },
          mapper_key: 'field_ff_transform_mapper',
          mapper_class_getter_type: :parent_mapper_class,
          mapper_class_suffix: '_nested_field'
        }
      }
    },
    'Itil::Status' => {
      uniq_attributes: [:status_id],
      choice_filter_attr: :custom_field_id,
      parent_object: :itil_custom_field,
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:custom_field_id]
      },
      transformable_attributes: [:custom_field_id],
      column_property_mapper: {
        status_id: {
          mapper_key: 'import_mapper_info',
          mapper_class: 'Itil::Status'
        },
        custom_field_id: {
          mapper_class: { parent_object: :itil_custom_field },
          mapper_key: 'import_mapper_info',
          mapper_class_getter_type: :parent_object
        }
      }
    },
    'Itil::PicklistValue' => {
      uniq_attributes: [:display_id],
      choice_filter_attr: :pickable_id,
      parent_object: :pickable,
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:pickable_id, :pickable_type]
      },
      transformable_attributes: [:pickable_id, :display_id],
      column_property_mapper: {
        pickable_id: {
          mapper_key: 'import_mapper_info',
          mapper_class: { method: :pickable_type },
          mapper_class_getter_type: :method
        },
        display_id: {
          mapper_key: 'pl_display_id_mapper',
          mapper_class: 'Itil::PicklistValue'
        }
      }
    },
    'Itil::FieldChoiceWsMapping' => {
      transformable_attributes: [:field_id],
      column_property_mapper: {
        field_id: {
          mapper_class: { parent_object: :itil_custom_field },
          mapper_key: 'import_mapper_info',
          mapper_class_getter_type: :parent_object
        }
      }
    },
    'Itil::SharedPicklistValue' => {
      uniq_attributes: [:display_id],
      choice_filter_attr: :shareable_id,
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:shareable_id, :shareable_type]
      },
      category_field: true,
      transformable_attributes: [:shareable_id],
      column_property_mapper: {
        shareable_id: {
          mapper_class: { method: :shareable_type },
          mapper_key: 'import_mapper_info',
          mapper_class_getter_type: :method
        },
        display_id: {
          mapper_key: 'pl_display_id_mapper',
          mapper_class: 'Itil::SharedPicklistValue'
        }
      }
    },
    'Cmdb::CiType' => {
      transformer: 'CiTypeTransformer',
      transformable_attributes: [:parent_ci_type],
      column_property_mapper: {
        parent_ci_type: {
          mapper_class: 'Cmdb::CiType',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Cmdb::CiTypeField' => {
      skippable_columns: [:table_name, :column_name],
      set_attribute_value: {
        table_name: nil,
        column_name: nil
      },
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        }
      },
      transformer: 'CiTypeFieldTransformer',
      reorder_scope: [:ci_type_id],
      transformable_attributes: [:ci_type_id],
      column_property_mapper: {
        ci_type_id: {
          mapper_class: 'Cmdb::CiType',
          mapper_key: 'import_mapper_info'
        },
        column_name: {
          mapper_class: { method: :table_name},
          mapper_key: 'field_ff_transform_mapper',
          mapper_class_getter_type: :method
        }
      }
    },
    'Cmdb::CiTypeFieldValues' => {
      transformable_attributes: [:ci_type_field_id],
      column_property_mapper: {
        ci_type_field_id: {
          mapper_key: 'import_mapper_info',
          mapper_class: 'Cmdb::CiTypeField'
        }
      }
    },
    'Cmdb::NestedField' => {
      skippable_columns: [:table_name, :column_name],
      set_attribute_value: {
        table_name: nil,
        column_name: nil
      },
      transformable_attributes: [
        :ci_type_field_id,
        :table_name,
        :column_name
      ],
      column_property_mapper: {
        ci_type_field_id: {
          mapper_key: 'import_mapper_info',
          mapper_class: 'Cmdb::CiTypeField'
        },
        column_name: {
          mapper_class: { method: :table_name},
          mapper_key: 'field_ff_transform_mapper',
          mapper_class_getter_type: :method
        }
      }
    },
    'Cmdb::PicklistValue' => {
      choice_filter_attr: :pickable_id,
      parent_object: :pickable,
      sneaky_save: true,
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:pickable_id, :pickable_type]
      },
      transformable_attributes: [:pickable_id],
      column_property_mapper: {
        pickable_id: {
          mapper_key: 'import_mapper_info',
          mapper_class: { method: :pickable_type },
          mapper_class_getter_type: :method
        } 
      }
    },
    'ContactField' => {
      uniq_attributes: [:column_name],
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        }
      },
      clear_cache: [:contact_fields_cache, :contact_choices_from_cache],
      column_property_mapper: {
        column_name: {
          mapper_class: 'ContactField',
          mapper_key: 'import_column_mapper'
        }
      }
    },
    'ContactFieldChoice' => {
      uniq_attributes: [:display_id],
      choice_filter_attr: :contact_field_id,
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:contact_field_id],
      },
      transformable_attributes: [:contact_field_id],
      column_property_mapper: {
        contact_field_id: {
          mapper_class: 'ContactField',
          mapper_key: 'import_mapper_info'
        },
        display_id: {
          mapper_class: 'ContactFieldChoice',
          mapper_key: 'pl_display_id_mapper'
        }
      }
    },
    'Workflow::WfBase' => {
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:workspace_id, :module_id, :workflow_type]
      },
      transformer: 'ReverseSync::WorkflowTransformer',
      transformable_attributes: [:parent_id],
      column_property_mapper: {
        parent_id: {
          mapper_class: 'Workflow::WfBase',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Workflow::WorkflowEvent' => {
      transformer: 'ReverseSync::WorkflowEventTransformer',
      transformable_attributes: [:workflow_id],
      column_property_mapper: {
        workflow_id: {
          mapper_class: 'Workflow::WfBase',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Workflow::WorkflowNode' => {
      transformer: 'ReverseSync::WorkflowNodeTransformer',
      transformable_attributes: [:wf_event_id],
      column_property_mapper: {
        wf_event_id: {
          mapper_class: 'Workflow::WorkflowEvent',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Helpdesk::SlaPolicy' => {
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:workspace_id, :policy_type]
      },
      sneaky_save: true,
      transformer: 'SlaPolicyTransformer'
    },
    'Helpdesk::SlaDetail' => {
      sneaky_save: true,
      transformable_attributes: [:sla_policy_id],
      column_property_mapper: {
        sla_policy_id: {
          mapper_class: 'Helpdesk::SlaPolicy',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Helpdesk::OlaPolicy' => {
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:workspace_id, :policy_type]
      },
      sneaky_save: true,
      transformer: 'OlaPolicyTransformer'
    },
    'Helpdesk::OlaDetail' => {
      sneaky_save: true,
      transformable_attributes: [:sla_policy_id],
      column_property_mapper: {
        sla_policy_id: {
          mapper_class: 'Helpdesk::OlaPolicy',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'BusinessCalendar' => {
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:workspace_id]
      },
      transformer: 'BusinessCalendarTransformer'
    },
    'User' => {
      perform_validation: false,
      before_save_methods: [:reset_persistence_token],
      delete_associated_object: [:flexifield],
      transformable_attributes: [:location_id],
      column_property_mapper: {
        location_id: {
          mapper_class: 'Cmdb::Location',
          mapper_key: 'import_mapper_info',
          updatable: true
        }
      }
    },
    'UserRole' => {
      transformable_attributes: [:user_id, :role_id],
      column_property_mapper: {
        user_id: {
          mapper_class: 'User',
          mapper_key: 'import_mapper_info',
          updatable: true
        },
        role_id: {
          mapper_class: 'Role',
          mapper_key: 'import_mapper_info',
          updatable: true
        }
      }
    },
    'UserEmail' => {
      find_by_params: [:email],
      transformable_attributes: [:user_id],
      column_property_mapper: {
        user_id: {
          mapper_class: 'User',
          mapper_key: 'import_mapper_info',
          updatable: true
        }
      }
    },
    'ContactFieldData' => {
      transformer: 'ContactFieldDataTransformer',
      transformable_attributes: [:user_id],
      column_property_mapper: {
        user_id: {
          mapper_class: 'User',
          mapper_key: 'import_mapper_info',
          updatable: true
        }
      }
    },
    'Agent' => {
      transformable_attributes: [:user_id],
      validate_sync_without_parent: {
        parent_class: 'User',
        parent_key: :user_id
      },
      column_property_mapper: {
        user_id: {
          mapper_class: 'User',
          mapper_key: 'import_mapper_info',
          updatable: true
        }
      }
    },
    'BusinessRule' => {
      position_config: {
        read_attribute: {
          record_id: :id,
          record_pos: :position
        },
        reorder_scope: [:workspace_id, :module_type]
      },
      transformer: 'BusinessRuleTransformer'
    },
    'Itil::Department' => {
      transformable_attributes: [:head_id],
      column_property_mapper: {
        head_id: {
          mapper_class: 'User',
          mapper_key: 'import_mapper_info',
          updatable: true
        }
      }
    },
    'Itil::RequesterGroup' => {
      transformer: 'RequesterGroupTransformer'
    },
    'Cmdb:Location' => {
      transformable_attributes: [:ancestry],
      column_property_mapper: {
        ancestry: {
          mapper_class: 'Cmdb:Location',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Itil::Vendor' => {
      transformable_attributes: [:user_id],
      column_property_mapper: {
        user_id: {
          mapper_class: 'User',
          mapper_key: 'import_mapper_info',
          updatable: true
        }
      }
    },
    'Itil::Product' => {
      transformable_attributes: [:ci_type_id, :category_id],
      column_property_mapper: {
        ci_type_id: {
          mapper_class: 'Cmdb::CiType',
          mapper_key: 'import_mapper_info',
          updatable: true
        },
        category_id: {
          mapper_class: 'Cmdb::CiType',
          mapper_key: 'import_mapper_info',
          updatable: true
        }
      }
    },
    'Itil::ProductVendor' => {
      transformable_attributes: [
        :product_id,
        :vendor_id
      ],
      column_property_mapper: {
        product_id: {
          mapper_class: 'Itil::Product',
          mapper_key: 'import_mapper_info'
        },
        vendor_id: {
          mapper_class: 'Itil::Vendor',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'WorkspacePrivilege' => {
      transformable_attributes: [:user_id],
      skippable_columns: [:scoreboard_level_id],
      find_by_params: [:workspace_id, :user_id],
      validate_sync_without_parent: {
        parent_class: 'User',
        parent_key: :user_id
      },
      column_property_mapper: {
        user_id: {
          mapper_class: 'User',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'Itil::DepartmentUser' => {
      choice_filter_attr: :user_id,
      transformable_attributes: [:department_id, :user_id],
      sneaky_save: true,
      column_property_mapper: {
        department_id: {
          mapper_class: 'Itil::Department',
          mapper_key: 'import_mapper_info'
        },
        user_id: {
          mapper_class: 'User',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'DepartmentFormFieldData' => {
      transformer: 'DepartmentFormFieldDataTransformer'
    },
    'DepartmentForm' => {
      column_property_mapper: {
        column_name: {
          mapper_key: 'import_column_mapper',
          mapper_class: 'DepartmentForm'
        },
        name: {
          mapper_key: 'service_catalog_field_name_mapper'
        }
      }
    },
    'AgentGroup' => {
      choice_filter_attr: :group_id,
      transformable_attributes: [:user_id, :group_id],
      column_property_mapper: {
        user_id: {
          mapper_class: 'User',
          mapper_key: 'import_mapper_info'
        },
        group_id: {
          mapper_class: 'Group',
          mapper_key: 'import_mapper_info'
        }
      }
    },
    'ServiceForm' => {
      column_property_mapper: {
        column_name: {
          mapper_key: 'import_column_mapper',
          mapper_class: 'ServiceForm'
        },
        name: {
          mapper_key: 'service_catalog_field_name_mapper'
        }
      }
    }
  }

  FORMSERV_MODULES_SYNCHRONIZERS = %w(DepartmentFormSynchronizer TaskFieldsSynchronizer)

  TASK_FORM_MAP = {
    ticket_task_field:  'ticket_task_form',
    change_task_field:  'change_task_form',
    problem_task_field: 'problem_task_form',
    release_task_field: 'release_task_form'
  }

  REVERSE_SYNCABLE_MODULES = [
    'WorkspacePrivilege',
    'Role',
    'User',
    'Agent',
    'Group',
    'Itil::RequesterGroup',
    'BusinessCalendar',
    'BusinessCalendarPolicy',
    'Itil::Credentials',
    'Workflow::WfBase',
    'BusinessRule',
    'Helpdesk::SlaPolicy',
    'Helpdesk::OlaPolicy',
    'Cmdb::Location',
    'Itil::Vendor',
    'Itil::ProductVendor',
    'Itil::Product',
    'Cmdb::CiType',
    'Itil::Cab',
    'Itil::Department',
    'Cmdb::Finance::Depreciation'
  ]

  GLOBAL_ONLY_MODULES = [
    'Role',
    'User',
    'Agent',
    'Itil::RequesterGroup',
    'Cmdb::Location',
    'Itil::Vendor',
    'Itil::Product',
    'Itil::ProductVendor',
    'Cmdb::CiType',
    'Itil::Cab',
    'Itil::Department',
    'Cmdb::CiType',
    'Cmdb::CiTypeField',
    'ContactField',
    'Itil::SharedPicklistValue',
    'Helpdesk::TicketSource',
    'Cmdb::Finance::Depreciation'
  ]

  LINEAR_CHOICE_MODELS = %w(Itil::Status Helpdesk::TicketStatus ContactFieldChoice Helpdesk::TicketSource Itil::DepartmentUser)
end
