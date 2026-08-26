# frozen_string_literal: true
module InstanceManagement
  module InstanceServiceApiConcern
    extend ActiveSupport::Concern

    def initiate_module_onboarding(onboarding_params)
      make_api_request(onboarding_params, :module_onboarding)
    end

    def export(export_params)
      make_api_request(export_params, :export)
    end

    def import(import_params)
      make_api_request(import_params, :import)
    end

    def resolve_api_names(resolve_api_params)
      make_api_request(resolve_api_params, :fetch_entity)
    end

    # resolve_field_to_value fires api to fetch the records from a service and it takes the first record.
    def resolve_field_to_value(namespace, field_args)
      response = resolve_api_names(build_resolve_params(namespace, field_args[:source_by], field_args[:source_value]))
      response[:code].eql?(200) ? response.dig(:body, 0, field_args[:field_name].to_s) : nil
    end

    def fetch_instance_config_data(entity_params)
      make_api_request(entity_params, :instance_config)
    end

    def init_clone_configuration_meta(clone_params)
      make_api_request(clone_params, :init_clone_configuration_meta)
    end

    def init_clone_configuration_data(clone_params)
      make_api_request(clone_params, :init_clone_configuration_data)
    end

    private

    def build_resolve_params(namespace, source_by, source_value)
      {
        records: [
          {
            model_namespace: namespace,
            find_by: source_by,
            values: [source_value]
          }
        ]
      }
    end
  end
end
