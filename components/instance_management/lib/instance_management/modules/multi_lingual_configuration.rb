# frozen_string_literal: true

module InstanceManagement
  module Modules
    class MultiLingualConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Workspace.current.language_mappings.where(module_type: module_type).includes(:translations)
      end

      def export(model)
        MultiLingual::LanguageMappingBlueprint.render_as_hash(model, view: :config_export)
      end

      def find_configs_by_api_names(api_names)
        scoper.select { |item| api_names.include?(item.api_name) }.index_by(&:api_name)
      end

      def import(language_mapping, api_name, model_hash, import_options = {})
        # define in respective modules.
      end
    end
  end
end
