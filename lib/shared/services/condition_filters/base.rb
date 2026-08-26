# frozen_string_literal: true
module Shared
  module Services
    module ConditionFilters
      class Base
        def initialize(fields_data_service: Shared::Services::ConditionFilters::FieldsDataService, fields_presenter_service: Shared::Services::ConditionFilters::FieldsPresenterService, workspace_interface: Workspace::Services::PublicInterface)
          @module_data = {}
          @fields_data_service = fields_data_service
          @fields_presenter_service = fields_presenter_service
          @workspace_interface = workspace_interface.new
        end

        def conditions_data
          raise NoMethodError
        end

        private

        def load_conditions
          basic_data
          fields = fields_in_module
          fields_detailed_info(fields)
          meta_fields_detailed_info if meta_fields_present?
          @module_data
        end

        def basic_data
          @module_data[:name] = module_name
          @module_data[:label] = module_label
          @module_data[:multilevel] = true
          @module_data[:choices] = []
        end

        def fields_detailed_info(fields)
          fields.each do |field|
            field_service = @fields_data_service.new(field: field_presenter(field), module_name: current_module)
            field_info = field_service.field_info
            next if field_info.blank?
            post_process_field_info(field_info)
          end
        end

        def post_process_field_info(field_info)
          push_field_info_to_choices(field_info)
        end

        def push_field_info_to_choices(field_info)
          @module_data[:choices].push(field_info)
        end

        def module_name
          raise NoMethodError
        end

        def current_module
          module_name
        end

        def module_label
          I18n.t("js_translations.business_rules.filter_component.#{module_name}")
        end

        def fields_in_module
          []
        end

        def meta_fields_present?
          false
        end

        def meta_fields_detailed_info
          raise NoMethodError
        end

        def workspace_meta_info
          return unless Workspace.current.global_workspace?

          workspace_cond_name = (module_name.to_sym == :current_user) ? 'workspace_ids' : 'workspace_id'
          workspace_info = { name: workspace_cond_name, label: CustomTranslate.by_strategy('problem_fields.fields.workspace'), field_type: 'ws_operator_list', dom_type: 'dropdown_blank', choices: filtered_workspace_choices }
          push_field_info_to_choices(workspace_info)
        end

        # For Problem/Change module, this needs to be overridden
        def filtered_workspace_choices
          @workspace_interface.workspace_choices_for_business_rules
        end

        def field_presenter(field)
          @fields_presenter_service.build(field: field, module_name: current_module)
        end
      end
    end
  end
end
