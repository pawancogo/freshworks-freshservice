# frozen_string_literal: true
module Itil
  module FormFields
    module DefaultFieldsConfig
      private

      def workspace_field
        {
          label: 'Workspace',
          name: 'workspace_id',
          type_key: :custom_dropdown,
          field_type: 'default_workspace',
          description: 'Default Workspace',
          api_name: 'workspace',
          default_field?: true
        }
      end

      def description_field
        {
          label: 'Description',
          name: 'description',
          type_key: :custom_paragraph,
          field_type: 'default_description',
          description: 'description',
          api_name: 'description',
          default_field?: true
        }
      end

      def subject_field
        {
          label: 'Subject',
          name: 'subject',
          type_key: :custom_text,
          field_type: 'default_subject',
          description: "Default Subject",
          api_name: 'subject',
          default_field?: true
        }
      end

      def requester_field
        {
          label: 'Requester',
          name: 'requester',
          type_key: :custom_dropdown,
          field_type: 'default_requester',
          description: 'Requester',
          api_name: 'requester',
          default_field?: true,
          choices: []
        }
      end

      def status_field
        {
          label: 'Status',
          name: 'status',
          type_key: :custom_dropdown,
          field_type: 'default_status',
          description: 'Default Status',
          api_name: 'status',
          default_field?: true
        }
      end

      def impact_field
        {
          label: 'Impact',
          name: 'impact',
          type_key: :custom_dropdown,
          field_type: 'default_impact',
          description: 'Default Impact',
          api_name: 'impact',
          default_field?: true
        }
      end

      def priority_field
        {
          label: 'Priority',
          name: 'priority',
          type_key: :custom_dropdown,
          field_type: 'default_priority',
          description: 'Default Priority',
          api_name: 'priority',
          default_field?: true
        }
      end

      def group_field
        {
          label: 'Group',
          name: 'group',
          type_key: :custom_dropdown,
          field_type: 'default_group',
          description: 'Group',
          api_name: 'group',
          default_field?: true,
          choices: []
        }
      end

      def agent_field
        {
          label: 'Assigned To',
          name: 'agent',
          type_key: :custom_dropdown,
          field_type: 'default_agent',
          description: 'Owner',
          api_name: 'assigned_to',
          default_field?: true,
          choices: []
        }
      end

      def department_field
        {
          label: 'Department',
          name: 'department',
          type_key: :custom_dropdown,
          field_type: 'default_department',
          description: 'department',
          api_name: 'department',
          default_field?: true,
          choices: []
        }
      end

      def category_field
        {
          label: 'Category',
          name: 'category',
          type_key: :custom_dropdown,
          field_type: 'default_category',
          description: 'Category',
          api_name: 'category',
          default_field?: true,
          choices: [],
          fields: [sub_category_field],
          dependent: true
        }
      end

      def sub_category_field
        {
          label: 'Sub-Category',
          name: 'sub_category',
          type_key: :custom_dropdown,
          description: 'Sub Category',
          api_name: 'category::sub-category',
          default_field?: true,
          choices: [],
          fields: [item_category_field],
          dependent: true
        }
      end

      def item_category_field
        {
          label: 'Item',
          name: 'item_category',
          type_key: :custom_dropdown,
          description: 'Item',
          default_field?: true,
          choices: [],
          api_name: 'category::item',
          dependent: true
        }
      end

      def planned_start_date_field
        {
          label: 'Planned Start Date',
          name: 'planned_start_date',
          type_key: :custom_date,
          field_type: 'default_planned_start_date',
          description: 'Planned Start Date',
          api_name: 'planned_start_date',
          default_field?: true
        }
      end

      def planned_end_date_field
        {
          label: 'Planned End Date',
          name: 'planned_end_date',
          type_key: :custom_date,
          field_type: 'default_planned_end_date',
          description: 'Planned End Date',
          api_name: 'planned_end_date',
          default_field?: true
        }
      end

      def planned_effort_field
        {
          label: 'Planned Effort',
          name: 'planned_effort',
          type_key: :custom_text,
          field_type: 'default_planned_effort',
          description: 'Planned Effort',
          api_name: 'planned_effort',
          default_field?: true
        }
      end
    end
  end
end
