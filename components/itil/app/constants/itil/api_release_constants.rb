# frozen_string_literal: true
module Itil
  module ApiReleaseConstants
    SIDE_LOADING_PRIVATE_API = %w(requester release_status agent department group)
    SORTABLE_CUSTOM_FIELDS_TYPES = %i(custom_dropdown custom_checkbox custom_decimal custom_number custom_date nested_field nested_child)

    def release_table_ui_columns
      @ember_release_ui_columns ||= [
        { name: :requester, key: 'requester.name', label: 'Requester', position: 1, selected: true, default: true, column: 'requester_id', association: :requester,
          custom_label: 'release_fields.fields.requester_msp', custom_label_feature: :msp_plugin, is_sortable: true, sort_key: :requester_name },
        { name: :ticket_subject, key: :subject, label: 'Subject', position: 2, selected: true, default: true, column: 'ticket_subject', fixed: true, is_sortable: true, sort_key: :subject },
        { name: :display_id, key: :display_id, label: 'Release ID', position: 2, selected: true, default: true, column: 'display_id', fixed: true, sideload: true, is_sortable: false },
        { name: :status, key: :status_name, label: 'Status', position: 3, selected: true, default: true, column: 'status', association: :release_status, is_sortable: true, sort_key: :status },
        { name: :release_type, key: :release_type_name, label: 'Release type', position: 4, selected: false, default: true, column: 'release_type', is_sortable: true, sort_key: :release_type_name },
        { name: :priority, key: :priority_name, label: 'Priority', position: 5, selected: true, default: true, column: 'priority', is_sortable: true, sort_key: :priority },
        { name: :assigned_to, key: 'agent.name', label: 'Assigned to', position: 6, selected: true, default: true, column: 'owner_id', association: [:agent, :group], is_sortable: false },
        { name: :department_name, key: 'department.name', label: 'Department', position: 7, selected: true, default: true, association: :department, join: 'itil_departments', column: 'itil_departments.name',
          custom_label: 'release_fields.fields.department_msp', custom_label_feature: :msp_plugin, is_sortable: true, sort_key: :department_name },
        { name: :created_at_date, key: :created_at, label: 'Created Date', selected: false, default: true, position: 8, column: 'created_at', is_sortable: true, sort_key: :created_at },
        { name: :planned_start_date, key: :planned_start_date, label: 'Planned Start Date', selected: false, position: 9, column: 'planned_start_date', default: true, is_sortable: true, sort_key: :planned_start_date },
        { name: :planned_end_date, key: :planned_end_date, label: 'Planned End Date', selected: false, position: 10, column: 'planned_end_date', default: true, is_sortable: true, sort_key: :planned_end_date },
      ]
    end
    module_function :release_table_ui_columns

    def workload_table_ui_columns
      @@ember_workload_table_ui_columns ||= [
        { name: :planned_effort, key: :planned_effort, label: 'Planned Effort', selected: false, position: 11, column: 'planned_effort', default: true, is_sortable: false }
      ]
    end
    module_function :workload_table_ui_columns

    def workspace_table_ui_columns
      @@ember_workspace_table_ui_columns ||= [
        { name: :workspace, key: :workspace_id, label: 'Workspace', selected: false, position: 12, column: 'workspaces.name', default: true, is_sortable: true, sort_key: :workspace_name }
      ]
    end
    module_function :workspace_table_ui_columns

    def category_fields
      @@ember_category_fields ||= [
        { name: :category, key: :category, label: 'Category', position: 13, selected: false, column: 'category', default: true, is_sortable: true, sort_key: :category },
        { name: :sub_category, key: :sub_category, label: 'Sub-Category', position: 14, selected: false, column: 'sub_category', default: true, is_sortable: true, sort_key: :sub_category },
        { name: :item_category, key: :item_category, label: 'Item', position: 15, selected: false, column: 'item_category', default: true, is_sortable: true, sort_key: :item_category }
      ]
    end
    module_function :category_fields

    def release_filters_v2_columns
      @@ember_release_filters_v2_columns ||= [
        { name: :updated_at_date, key: :updated_at, label: 'Last Modified Date', selected: false, position: 16, column: 'updated_at', default: true, is_sortable: true, sort_key: :updated_at }
      ]
    end
    module_function :release_filters_v2_columns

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
        release_type: 'release_type',
        priority: 'priority',
        assigned_to: 'owner_id',
        department_name: 'itil_departments.name',
        created_at_date: 'created_at',
        planned_start_date: 'planned_start_date',
        planned_end_date: 'planned_end_date',
        category: 'category',
        sub_category: 'sub_category',
        item_category: 'item_category',
        updated_at_date: 'updated_at'
      }
    end
    module_function :default_column_names
  end
end
