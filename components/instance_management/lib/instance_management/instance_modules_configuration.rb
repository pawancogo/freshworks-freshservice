# frozen_string_literal: true
module InstanceManagement
  module InstanceModulesConfiguration
    class << self
      CONFIGURATION_METHODS = {
        global_configurations: :GLOBAL_CONFIGURATIONS,
        local_configurations: :LOCAL_CONFIGURATIONS,
        formserv_configurations: :FORMSERV_CONFIGURATIONS,
        only_referred_configurations: :ONLY_REFERRED_CONFIGURATIONS,
        global_module_order: :GLOBAL_MODULE_ORDER,
        local_module_order: :LOCAL_MODULE_ORDER,
        instance_configurations: :CONFIGURATIONS,
        instance_admin_home_order: :ADMIN_HOME_ORDER
      }.freeze

      CONFIGURATION_METHODS.each do |method_name, constant|
        define_method(method_name) do
          fetch_configuration(method_name, constant)
        end
      end

      private

      def fetch_configuration(method_name, _constant)
        Cache::Memcache::InstanceModulesConfiguration.send("#{method_name}_from_cache")
      end
    end
  end
end
