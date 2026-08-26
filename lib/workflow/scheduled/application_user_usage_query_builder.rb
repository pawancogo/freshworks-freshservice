# frozen_string_literal: true
module Workflow
  module Scheduled
    class ApplicationUserUsageQueryBuilder < Workflow::Scheduled::BaseQueryBuilder
      include Workflow::Scheduled::QueryBuilderHelperMethods

      def initialize(column_name)
        super(column_name)
      end

      def class_name
        Cmdb::ApplicationUserAdditionalData
      end

      def obtain_db_column
        super
        # currently we are supporting only usage columns
        return direct_column(get_usage_column(key))
      end

      def get_usage_column(key)
        column_name = key.split('_')[0..-2].join('_')
        app_id = key.split('_')[-1]
        app_obj = Cmdb::Application.find(app_id)
        Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMNS_BY_APP_NAME[app_obj.lookup_name][column_name]['column_name']
      end
    end
  end
end
