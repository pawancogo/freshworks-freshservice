# frozen_string_literal: true

module InstanceManagement
  module Exceptions
    class MissingDependencyException < StandardError
      attr_accessor :workspace_api_name, :module_type, :api_name

      def initialize(message = 'Missing Dependency Configuration!', workspace_api_name = nil, module_type = nil, api_name = nil)
        self.workspace_api_name = workspace_api_name
        self.module_type = module_type
        self.api_name = api_name
        super("#{message} - workspace_api_name: #{workspace_api_name} module_type: #{module_type} api_name: #{api_name}")
      end
    end
  end
end
