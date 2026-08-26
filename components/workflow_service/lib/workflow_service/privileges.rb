# frozen_string_literal: true

module WorkflowService
  module Privileges
    extend self, Channel::Privileges

    # @overridden
    # This method is used to define the privileges for workflow service.
    def privileges
      @privileges ||= YAML.load_file(Engine.root.join('config', 'privileges.yml'))
    end
  end
end
