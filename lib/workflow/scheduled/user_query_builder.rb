# frozen_string_literal: true
module Workflow
  module Scheduled
    class UserQueryBuilder < BaseQueryBuilder
      include Workflow::Scheduled::QueryBuilderHelperMethods

      def initialize(column_name)
        super(column_name)
      end

      def class_name
        User
      end

      def custom_field_class_name
        ContactFieldData
      end

      QUERY_COLUMNS = {
        'dept_ids' => 'itil_department_users.department_id',
        'wf_requester_groups' => 'itil_requester_group_mappings.group_id'
      }

      def obtain_db_column
        super
        return direct_column(key) if direct_column?(key)
        return QUERY_COLUMNS[key] if query_column?(key)
        return custom_field_column_name(key) if custom_field_column_name?(key)
      end

      def query_column?(attr)
        QUERY_COLUMNS.key?(attr)
      end

      def custom_field_column_name?(attr)
        Account.current.all_contact_fields.find_by(name: attr).present?
      end

      def custom_field_column_name(attr)
        "#{custom_field_class_name.table_name}.#{Account.current.all_contact_fields.find_by(name: attr).column_name}"
      end
    end
  end
end
