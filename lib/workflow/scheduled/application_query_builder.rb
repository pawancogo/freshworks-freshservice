# frozen_string_literal: true
module Workflow
  module Scheduled
    class ApplicationQueryBuilder < BaseQueryBuilder
      include Workflow::Scheduled::QueryBuilderHelperMethods

      def initialize(column_name)
        super(column_name)
      end

      def class_name
        Cmdb::Application
      end

      QUERY_COLUMNS = {
        'status' => 'status_id',
        'type' => 'application_type',
        'software_name' => 'id'
      }

      def obtain_db_column
        super
        if QUERY_COLUMNS.key?(key)
          column_name = QUERY_COLUMNS[key]
        else
          column_name = key
        end
        return direct_column(column_name) if direct_column?(column_name)
      end
    end
  end
end
