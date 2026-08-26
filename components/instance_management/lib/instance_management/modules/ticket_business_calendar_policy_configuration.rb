# frozen_string_literal: true

module InstanceManagement
  module Modules
    class TicketBusinessCalendarPolicyConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::BaseConditionConfigurationConcern

      def scoper
        Workspace.current.ws_business_calendar_policies.where(module_type: BusinessCalendarPolicy::MODULE_TYPES[module_name]).order(position: :asc)
      end

      def export(model)
        BusinessCalendarPolicyBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(business_hour_policy, api_name, model_hash, import_options = {})
        business_hour_policy ||= scoper.new(api_name: api_name)
        resolve_conditions(model_hash)
        model_hash[:business_calendar_id] = resolve(:BusinessCalendarConfiguration , model_hash.delete(:business_calendar_api_name))
        business_hour_policy.assign_attributes(model_hash)
        validate_business_hour_policy(business_hour_policy)
        business_hour_policy.save!
        import_result(:completed, business_hour_policy)
      end

      def find_model_instance(model_class, config, workspace_id)
        Account.current.business_calendar_policies.find_by(workspace_id: workspace_id, api_name: config.entity_api_name, module_type: BusinessCalendarPolicy::MODULE_TYPES[module_name])
      end

      private

      def validate_business_hour_policy(business_hour_policy)
        action_type = business_hour_policy.id.present? ? :update : :create
        if Workspace.current.global_workspace?
          ws_max_count = Account.current.business_calendar_policies.by_module_type(module_name).where.not(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).group(:workspace_id).count.values.max.to_i
          bhp_max_count = Workspace.current.ws_business_calendar_policies.by_module_type(module_name).size + ws_max_count
        else
          bhp_max_count = Workspace.current.business_calendar_policies.by_module_type(module_name).size
        end
        items = Workspace.bound_identifier.business_calendar_policies.by_module_type(module_name)
        delegator = BusinessCalendarPolicyDelegator.new(business_hour_policy, { scoper: items, bhp_max_count: bhp_max_count })
        raise InstanceManagement::Exceptions::ImportValidationException.new(delegator.errors.messages.to_s) unless delegator.valid?(action_type)
      end

      def resolve_conditions(model_hash)
        model_hash[:data].deep_symbolize_keys!
        condition_data = model_hash[:data].dig(:conditions)
        condition_data.each do |_key, conditions|
          conditions.each do |condition|
            self.evaluate_on = module_name
            resolve_custom_field_name(condition)
            resolve_custom_field_value(condition)
            resolve_custom_object_data_source(condition, resolve_options: {save_partially_completed: true})
          end
        end
        model_hash[:data]['conditions'] = condition_data
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/business_calendars?edit_policy=#{model.id}"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/business_calendars"
      end

      def field_module_type
        :TicketFieldConfiguration
      end

      def field_choice_module_type
        :TicketPicklistConfiguration
      end

      def module_name
        :ticket
      end
    end
  end
end
