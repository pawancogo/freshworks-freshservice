# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ChangeBusinessRuleConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::BusinessRuleImportConcern

      def field_type(type = :change)
        if type.to_s == 'Itil::ChangeAnalysisField'
          :change_analysis
        else
          :change
        end
      end
      alias :module_name :field_type

      def fields_list
        Workspace.current.change_fields_with_planning
      end

      def field_column_name(field)
        field.column_name
      end

      def fields_based_on_type(field_type = :change)
        field_type.eql?(:current_user) ? Account.current.contact_form.contact_fields_from_cache : Workspace.current.change_fields_with_planning
      end

      def field_module_type(field_type = :change)
        if [:current_user, :requester, :requested_for].include?(field_type.to_sym)
          :UserFieldConfiguration
        elsif field_type.to_sym == :change_analysis
          :ChangeAnalysisFieldConfiguration
        else
          :ChangeFieldConfiguration
        end
      end

      def field_choice_module_type
        :ChangePicklistConfiguration
      end

      # Future hook to support source
      def resolve_source_value(field_value)
      end

      def resolve_status_value(field_value)
        Account.current.change_statuses.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
      end

      def nested_choice_module_type
        (nested_choice_type.present? && nested_choice_type.eql?('category')) ? 'ItilSharedPicklistConfiguration' : 'ChangePicklistConfiguration'
      end

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/change_business_rules/#{model.id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/business_rules?module=change"
      end
    end
  end
end
