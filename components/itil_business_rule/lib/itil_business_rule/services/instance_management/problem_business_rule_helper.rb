# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module ProblemBusinessRuleHelper
        def module_name(_type = nil)
          :problem
        end

        def field_configuration_type(field_type = :problem)
          if [:current_user, :requester, :requested_for].include?(field_type.to_sym)
            :UserFieldConfiguration
          else
            :ProblemFieldConfiguration
          end
        end

        def picklists_configuration_type(nested_choice_type)
          nested_choice_type.eql?(:category) ? :ItilSharedPicklistConfiguration : :ProblemPicklistConfiguration
        end

        def fields_based_on_type(field_type = :problem)
          if field_type.eql?(:current_user)
            user_interface.contact_fields_from_cache
          else
            workspace = Workspace.current || business_rule.workspace
            problem_interface.all_problem_fields_from_cache(workspace: workspace)
          end
        end

        def field_picklists(field)
          field.picklist_values
        end

        def should_transform_field?(field)
          %w[custom_multi_select_dropdown custom_dropdown].include?(field.field_type.to_s)
        end

        def field_api_name(field_name, field_type = :ticket)
          fields = fields_based_on_type(field_type)
          field = fields.detect { |field| field.name.eql?(field_name) }
          return field_name if field.blank? || field.try(:default_field?)

          add_sandbox_marker(field, field_configuration_type(field_type))
        end

        def resolve_picklist_value_by_id(picklists, field_value)
          picklists.find_by(id: field_value)&.display_id || field_value
        end

        def transform_field_name?(field_name)
          field_name.is_a?(Integer)
        end

        private

        def user_interface
          @user_interface ||= Users::Services::PublicInterface.new
        end

        def problem_interface
          @problem_interface ||= Problem::Services::PublicInterface.new
        end
      end
    end
  end
end
