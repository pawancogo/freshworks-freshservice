# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ServiceRequestBusinessRuleConfiguration < InstanceManagement::Core::Configuration
      attr_accessor :item
      include InstanceManagement::Modules::Concerns::BusinessRuleImportConcern

      def scoper
        Workspace.current.ws_business_rules.by_module(:service_request).order(position: :asc)
      end

      def export(model)
        BusinessRuleBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(business_rule, api_name, model_hash, import_options = {})
        business_rule ||= scoper.new(api_name: api_name)
        model_hash[:item_id] = resolve(:CatalogItemConfiguration, model_hash[:item_id])

        model_hash.delete(:position) if selective_sync?
        self.item = Workspace.current.catalog_items.find_by(id: model_hash[:item_id])
        resolve_rule_data(model_hash)
        business_rule.assign_attributes(model_hash)
        business_rule.save!
        import_result(:completed, business_rule)
      end

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/service_request_business_rules/#{model.id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/business_rules"
      end

      def resolve_action_names(action_data)
        values = action_data[:name]
        bundle_items, fields = values.partition { |str| str.start_with?('bundleitem_') }
        bundle_items = bundle_item_ids(bundle_items)
        fields.map! { |val| fetch_field_name(val, field_type)}
        action_data[:name] = bundle_items + fields
        action_data
      end

      def bundle_item_ids(bundle_items)
        return [] if bundle_items.blank?
        item_api_names = bundle_items.map { |str| str.split('bundleitem_').last }.reject(&:nil?)
        api_names = Account.current.catalog_items.where(api_name: item_api_names).collect(&:id)
        api_names.map! { |val| "bundleitem_#{val}" || val }
      end

      def resolve_nested_action_values(action_data)
        field_name = action_data[:name][0]
        field = fields_list.detect { |field| field.name.eql?(field_name) }
        return action_data if field.blank?
        choices = field.nested_field_choices([:id, :value, :api_name])
        action_data[:values] = resolve_nested_options(action_data[:values], choices)
        action_data
      end

      def resolve_nested_options(nested_choices, picklists, level = 1)
        return nested_choices if level > 3
        nested_choices.each do |nested_choice|
          picklist = picklists.detect { |choice| choice[:api_name].eql?(nested_choice[:display_id]) }
          next if picklist.blank?
          nested_choice[:display_id] = picklist[:id]
          nested_choice[:nested_options] = resolve_nested_options(nested_choice[:nested_options], picklist[:nested_choices], level + 1) if nested_choice[:nested_options].present?
        end
        nested_choices
      end

      def field_type
        :service_request
      end
      alias :module_name :field_type

      def fields_list
        item&.flat_fields || []
      end

      def fields_based_on_type(field_type = :service_request)
        if [:current_user, :requester, :requested_for].include?(field_type.to_sym)
          Account.current.contact_form.contact_fields_from_cache
        else
          fields_list
        end
      end

      def field_module_type(field_type = :service_request)
        if [:current_user, :requester, :requested_for].include?(field_type.to_sym)
          :UserFieldConfiguration
        else
          :CatalogItemFormFieldConfiguration
        end
      end

      def choice_column(field, type)
        if field.multi_select_field?
          :id
        elsif field.dropdown?
          (type == :condition) ? :value : :id
        else
          :value
        end
      end

      def resolve_field_name(field_name, evaluate_on)
        if evaluate_on == 'requester' && field_name == :group_ids
          "#{evaluate_on}_#{field_name}".to_sym
        else
          field_name
        end
      end

      def field_column_name(field)
        field.column_name
      end
    end
  end
end
