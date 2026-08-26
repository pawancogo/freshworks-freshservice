# frozen_string_literal: true

module InstanceManagement
  module Modules
    class RequestedForConditionsConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Config.where(account_id: Account.current.id, config_type: Config::TYPES[:requested_for])
      end

      def export(config)
        ConfigBlueprint.render_as_hash(config, view: :config_export)
      end

      def find_configs_by_api_names(api_names)
        scoper.select { |item| api_names.include?(item.api_name) }.index_by(&:api_name)
      end

      def import(config, api_name, export, import_options = {})
        config ||= scoper.new(api_name: api_name)
        export[:config] || return
        ::InstanceManagement::Utils.each_requested_for_condition(export[:config]) do |cond, mod, _klass|
          cond['value'], ok = ::InstanceManagement::Utils.test_resolve_static_field(cond['value'])
          unless ok
            o = mod.find_by(api_name: cond['value'])
            o && (cond['value'] = o.id.to_s)
          end
        end
        config.assign_attributes(export)
        config.save!
        import_result(:completed, config)
      end
    end
  end
end
