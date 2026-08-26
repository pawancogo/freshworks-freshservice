# frozen_string_literal: true

module Dynamic
  module Csat
    class Survey
      include ::InstanceManagement::ConfigurationConcern

      attr_reader :id, :config

      def initialize(id:, config:)
        @id = id
        @config = config
      end

      def api_name
        config['api_name']
      end

      def configuration_label
        config['name']
      end

      def workspace_id
        config['workspace_id'].to_i
      end

      def config_module_type
        :SurveyConfiguration
      end

      def created_by
        config['created_by']
      end

      def updated_by
        config['updated_by']
      end
    end
  end
end
