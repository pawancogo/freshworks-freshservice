# frozen_string_literal: true
module Workflow
  module Scheduled
    class ApplicationUserQueryBuilder < BaseQueryBuilder
      include Workflow::Scheduled::QueryBuilderHelperMethods

      def initialize(column_name)
        super(column_name)
      end

      def class_name
        Cmdb::ApplicationUser
      end

      QUERY_COLUMNS = {
        'user_name' => 'users.name',
        'user_email' => 'users.email',
        'user_department_id' => 'itil_department_users.department_id',
        'software_name' => 'application_id',
        'contract' => 'contract_id',
        'user_staleness_value' => 'staleness'
      }

      def obtain_db_column
        super
        return direct_column(key) if direct_column?(key)
        raise NoMethodError.new("The column #{key} is not a direct column in cmdb_application_users table") unless query_column?(key) # Raising exception to avoid the null condition name in the query.
        return QUERY_COLUMNS[key]
      end

      def query_column?(attr)
        QUERY_COLUMNS.key?(attr)
      end
    end
  end
end
