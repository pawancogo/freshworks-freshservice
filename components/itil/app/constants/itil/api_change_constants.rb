# frozen_string_literal: true
module Itil
  module ApiChangeConstants
    SIDE_LOADING_PRIVATE_API = %w(requester change_status agent department group multi_select_values change_window)
    SORTABLE_CUSTOM_FIELDS_TYPES = %i(custom_dropdown custom_checkbox custom_decimal custom_number custom_date nested_field nested_child custom_lookup)
    CHANGE_ASSOCIATION_FIELDS = {
      requester: [
        { name: 'requester_vip', field_type: 'default_requester_vip' },
        { name: 'requester_location_id', field_type: 'default_requester_location_id' },
        { name: 'requester_dept_ids', field_type: 'default_requester_department_ids' },
        { name: 'requester_requester_group_ids', field_type: 'default_requester_requester_group_ids' }
      ]
    }.deep_freeze
    CHANGE_ASSOCIATION_ASSETS_FIELDS = {
      associated_assets: [
        { name: 'associated_assets', field_type: 'default_associated_assets' },
        { name: 'associated_assets_types', field_type: 'default_associated_asset_types' },
        { name: 'associated_asset_managed_bys', field_type: 'default_associated_asset_managed_bys' },
        { name: 'associated_asset_managed_by_groups', field_type: 'default_associated_asset_managed_by_groups' }
      ],
      services: [
        { name: 'services', field_type: 'default_impacted_services' },
        { name: 'services_types', field_type: 'default_impacted_services_types' },
        { name: 'services_managed_bys', field_type: 'default_impacted_services_managed_bys' },
        { name: 'services_managed_by_groups', field_type: 'default_impacted_services_managed_by_groups' }
      ]
    }.deep_freeze

    CHANGE_ASSOCIATION_INVENTORY_AND_SERVICES_FIELDS = {
      associated_inventory: [
        { name: 'associated_itam_ci_managed_bys', field_type: 'default_associated_itam_ci_managed_bys' },
        { name: 'associated_itam_ci_managed_by_groups', field_type: 'default_associated_itam_ci_managed_by_groups' },
        { name: 'associated_itam_category', field_type: 'default_associated_itam_category'}
      ],
      impacted_itam_services: [
        { name: 'impacted_itam_services_managed_bys', field_type: 'default_impacted_itam_services_managed_bys' },
        { name: 'impacted_itam_services_managed_by_groups', field_type: 'default_impacted_itam_services_managed_by_groups' },
        { name: 'impacted_itam_business_services', field_type: 'default_impacted_itam_business_services'},
        { name: 'impacted_itam_business_services_types', field_type: 'default_impacted_itam_business_services_types'}
      ]
    }.deep_freeze

    def change_table_ui_columns
      @ember_change_ui_columns ||= [
        {name: :display_id, key: :display_id, label: 'Change ID', position: 1, selected: true, default: true, column: 'display_id', fixed: true, sideload: true, is_sortable: false},
        {name: :ticket_subject, key: :subject, label: 'Subject', position: 1, selected: true, default: true, column: 'ticket_subject', fixed: true, is_sortable: true, sort_key: :subject},
        {name: :requester, key: 'requester.name', label: 'Requester', position: 2, selected: true, default: true, column: 'requester_id', association: :requester, is_sortable: true, sort_key: :requester_name},
        {name: :status, key: :status_name, label:  'Status', position: 3, selected: true, default: true, column: 'status', association: :change_status, is_sortable: true, sort_key: :status},
        {name: :change_type, key: :change_type_name, label: 'Change Type', position: 4, selected: false, default: true, column: 'change_type', is_sortable: true, sort_key: :change_type_name},
        {name: :priority, key: :priority_name, label: 'Priority', position: 5, selected: true, default: true, column: 'priority', is_sortable: true, sort_key: :priority},
        {name: :assigned_to, key: 'agent.name', label: 'Assigned To', position: 6, selected: true, default: true, column: 'owner_id', association: [:agent, :group], is_sortable: false},
        {name: :department_name, key: 'department.name', label: 'Department', position: 7, selected: true, default: true, association: :department, join: 'itil_departments', column: 'itil_departments.name',
                              custom_label: 'change_fields.fields.department_msp', custom_label_feature: :msp_plugin, is_sortable: true, sort_key: :department_name},
        {name: :created_at_date, key: :created_at, label: 'Created Date', position: 8, selected: false, default: true, column: 'created_at', is_sortable: true, sort_key: :created_at},
        {name: :risk, key: :risk_name, label: 'Risk', position: 9, selected: false, default: true, column: 'risk', is_sortable: true, sort_key: :risk},
        {name: :impact, key: :impact_name, label: 'Impact', position: 10, selected: false, default: true, column: 'impact', is_sortable: true, sort_key: :impact},
        {name: :planned_start_date, key: :planned_start_date, label: 'Planned Start Date', selected: false, position: 11, column: 'planned_start_date', default: true, is_sortable: true, sort_key: :planned_start_date},
        {name: :planned_end_date, key: :planned_end_date, label: 'Planned End Date', selected: false, position: 12, column: 'planned_end_date', default: true, is_sortable: true, sort_key: :planned_end_date},
        {name: :status_approval, key: :approval_status_name, label: 'Approval Status', selected: false, position: 13, column: 'approval_status', default: true, is_sortable: true, sort_key: :approval_status_name}
      ]
    end
    module_function :change_table_ui_columns

    def workload_table_ui_columns
      @@ember_workload_table_ui_columns ||= [
        {name: :planned_effort, key: :planned_effort, label: 'Planned Effort', selected: false, position: 14, column: 'planned_effort', default: true, is_sortable: false}
      ]
    end
    module_function :workload_table_ui_columns

    def category_fields
      @@ember_category_fields ||= [
        {name: :category, key: :category, label: 'Category', position: 15, selected: false, column: 'category', default: true, is_sortable: true, sort_key: :category},
        {name: :sub_category, key: :sub_category, label: 'Sub-Category', position: 16, selected: false, column: 'sub_category', default: true, is_sortable: true, sort_key: :sub_category},
        {name: :item_category, key: :item_category, label: 'Item', position: 17, selected: false, column: 'item_category', default: true, is_sortable: true, sort_key: :item_category}
      ]
    end
    module_function :category_fields

    def workspace_table_ui_columns
      @@ember_workspace_table_ui_columns ||= [
        {name: :workspace, key: :workspace_id, label: 'Workspace', selected: false, position: 18, column: 'workspaces.name', default: true, is_sortable: true, sort_key: :workspace_name}
      ]
    end
    module_function :workspace_table_ui_columns

    def due_by_table_ui_columns
      @@ember_due_by_table_ui_columns ||= [
        {name: :due_date, key: :due_by, label: 'Due date', selected: false, position: 19, column: 'due_by', default: true, is_sortable: true, sort_key: :due_by}
      ]
    end
    module_function :due_by_table_ui_columns

    def change_filters_v2_columns
      @@ember_change_filters_v2_columns ||= [
        {name: :updated_at_date, key: :updated_at, label: 'Last Modified Date', selected: false, position: 14, column: 'updated_at', default: true, is_sortable: true, sort_key: :updated_at},
        {name: :maintenance_window, key: 'maintenance_window.name', label: 'Maintenance Window', selected: false, position: 15, column: 'change_window', association: [:change_window], default: true, is_sortable: true, sort_key: :change_window_name},
        {name: :requester_location, key: 'requester.location_name', label: 'Requester Location', selected: false, position: 16, column: 'requester_location', association: [:requester], default: true, is_sortable: true, sort_key: :requester_location_name},
        {name: :requester_vip, key: 'requester.vip_user', label: 'Requester VIP', selected: false, position: 17, column: 'requester_vip', association: [:requester], default: true, is_sortable: true, sort_key: :requester_vip}
      ]
    end
    module_function :change_filters_v2_columns

    def default_selected_columns
      @@default_selected_columns ||= {
        display_id: 'display_id',
        ticket_subject: 'subject',
        requester: 'requester_id',
        status: 'status',
        priority: 'priority',
        assigned_to: 'owner_id',
        department_name: 'itil_departments.name'
      }
    end
    module_function :default_selected_columns

    def default_column_names
      @@default_column_names ||= {
        display_id: 'display_id',
        ticket_subject: 'subject',
        requester: 'requester_id',
        status: 'status',
        change_type: 'change_type',
        priority: 'priority',
        assigned_to: 'owner_id',
        department_name: 'itil_departments.name',
        created_at_date: 'created_at',
        risk: 'risk',
        impact: 'impact',
        planned_start_date: 'planned_start_date',
        planned_end_date: 'planned_end_date',
        status_approval: 'approval_status',
        category: 'category',
        sub_category: 'sub_category',
        item_category: 'item_category',
        updated_at_date: 'updated_at',
        due_date: 'due_by',
        maintenance_window: 'maintenance_window',
        requester_location: 'requester_location',
        requester_vip: 'requester_vip'
      }
    end
    module_function :default_column_names
  end
end
