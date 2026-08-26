# frozen_string_literal: true
module InstanceManagement
  module CommonHelperMethods
    def internal_url
      handler.internal_url(self)
    end

    def configuration_label
      handler.configuration_label(self)
    end

    private

    def handler
      InstanceManagement::Core::ModuleFactory.get_handler(module_type)
    end
  end
end
