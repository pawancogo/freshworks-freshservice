# frozen_string_literal: true

module InstanceManagement
  module Core
    class ModuleFactory
      def self.get_handler(module_type)
        if InstanceManagement::InstanceModulesConfiguration.instance_configurations.dig(module_type, :remote)
          module_class = InstanceManagement::Modules::RemoteModuleConfiguration
          module_class.new(module_type)
        else
          module_class = InstanceManagement::Modules.const_get(module_type)
          module_class.new
        end
      end
    end
  end
end
