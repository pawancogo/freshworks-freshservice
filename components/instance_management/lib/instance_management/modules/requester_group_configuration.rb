# frozen_string_literal: true

module InstanceManagement
  module Modules
    class RequesterGroupConfiguration < InstanceManagement::Core::Configuration
      include Itil::RouteHelper

      def scoper
        Account.current.requester_groups
      end

      def export(model)
        Itil::RequesterGroupBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(requester_group, api_name, model_hash, import_options = {})
        requester_group ||= scoper.new(api_name: api_name)
        transform_filter(model_hash)
        requester_group.assign_attributes(model_hash)
        requester_group.save!
        import_result(:completed, requester_group)
      end

      private

      def construct_hyperlink(model)
        url_generator("/admin/requester_groups/#{model.id}/edit", workspace_id: model.workspace_id)
      end

      def fallback_url(workspace_id)
        url_generator("/admin/requester_groups", workspace_id: workspace_id)
      end

      def transform_filter(model_hash)
        return unless model_hash[:filter_data] && model_hash[:filter_data][:filters].present?
        filter_data = model_hash[:filter_data][:filters]
        filter_data.each do |filter|
          resolve_custom_field(filter) if filter_field?(filter[:name])
          next unless %w[reporting_manager_id departments location].include?(filter[:name])
          filter[:value] = case filter[:name]
          when 'reporting_manager_id'
            user_ids = (filter[:value] || []).map { |api_name| resolve(:UserConfiguration, api_name) }
            user_ids.compact.map(&:to_s)
          when 'location'
            resolve(:LocationConfiguration, filter[:value])&.to_s
          when 'departments'
            resolve_departments(filter[:value])
          end
          filter.stringify_keys!
        end

        filter_data.each(&:stringify_keys!)
        model_hash[:filter_data][:filters] = filter_data
      end

      def resolve_departments(value)
        if value.is_a?(Array)
          department_ids = (value || []).map { |api_name| resolve(:DepartmentConfiguration, api_name) }
          return department_ids.compact.map(&:to_s)
        end

        resolve(:DepartmentConfiguration, value).to_s
      end

      def filter_field?(api_name)
        field_list.collect(&:api_name).include?(api_name)
      end

      def field_list
        Account.current.contact_form.all_custom_filter_fields
      end

      def resolve_custom_field(filter)
        field_id = resolve(field_list.first.safe_send(:configuration_name), filter[:name])
        field = field_list.detect { |f| f.id.eql?(field_id) }
        filter[:name] = field.name
        filter[:value] = resolve_choice(field, filter[:value]) if field.field_type == :custom_dropdown
        filter
      end

      def resolve_choice(field, value)
        choice_id = resolve(:ContactFieldChoiceConfiguration, value)
        field.custom_field_choices.detect { |choice| choice.id == choice_id }.value
      end
    end
  end
end
