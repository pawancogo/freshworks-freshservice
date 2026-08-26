# frozen_string_literal: true

module InstanceManagement
  module Modules
    class BusinessCalendarConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::BaseConditionConfigurationConcern

      def scoper
        Workspace.current.ws_business_calendars.order(position: :asc)
      end

      def export(model)
        BusinessCalendarBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(business_hour, api_name, model_hash, import_options = {})
        business_hour ||= scoper.new(api_name: api_name)
        resolve_business_hours(model_hash)
        business_hour.assign_attributes(model_hash)
        business_hour.save!
        import_result(:completed, business_hour)
      end

      private

      def resolve_business_hours(model_hash)
        resolve_conditions(model_hash)
        transform_business_time_data(model_hash)
      end

      def transform_business_time_data(model_hash)
        working_hours = model_hash.dig(:business_time_data, :working_hours)
        model_hash[:business_time_data][:working_hours] = working_hours.stringify_keys.transform_keys(&:to_i) if working_hours.present?
        model_hash
      end

      def resolve_conditions(model_hash)
        condition_data = model_hash[:condition_data]
        return nil if condition_data.blank?
        condition_data.each do |_key, conditions|
          conditions.each do |condition|
            resolve_custom_field_name(condition)
            resolve_custom_field_value(condition)
          end
        end
        model_hash[:condition_data] = condition_data.to_json
        model_hash
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/business_calendars/#{model.id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/business_calendars"
      end
    end
  end
end
