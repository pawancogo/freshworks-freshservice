# frozen_string_literal: true
module InstanceManagement
  module Modules
    class ServiceCatalogSharedFieldConfiguration < ServiceFormFieldConfiguration
      include InstanceManagement::Modules::Helpers::CatalogItemFieldHelper

      def scoper
        service_form.flat_fields.select { |f| f.deleted == false }
      end

      def export(model)
        Catalog::ItemFormFieldBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(item, api_name, model_hash, import_options = {})
        model_hash[:name] = transform_name(model_hash[:name])
        build_nested_fields(model_hash[:fields])
        resolve_field_options(model_hash)
        field = find_config_by_api_name(api_name)
        api_name_mapper = (field.present? && model_hash[:choices].present?) ? field.choices.index_by(&:internal_name) : {}
        is_nested_field = model_hash[:fields].present?
        build_choices(model_hash, api_name_mapper, is_nested_field) if model_hash[:choices].present?
        resolve_choice_dependent_ids(model_hash)
        if field.present?
          validate_update_field(field, model_hash)
          field = service_form.update_field(field.id, model_hash, true)
        else
          validate_field_limit
          field = service_form.create_field(model_hash, true)
        end
        validate_and_raise_if_error(field)
        import_result(:completed, field)
      end

      def service_form
        Workspace.current.service_catalog_reference_form
      end

      private

      def construct_hyperlink(model)
        "/b/ws/#{model.workspace_id}/admin/service-catalog/shared-fields"
      end

      def fallback_url(workspace_id)
        "/b/ws/#{workspace_id}/admin/service-catalog/shared-fields"
      end

      def resolve_field_options(field_attributes, item = nil)
        super
        field_attributes[:field_options] = resolve_co_lookup(field_attributes[:field_options]) if field_attributes[:field_options][:bo_id].present?
      end

      def resolve_co_lookup(field_options)
        field_options[:bo_id] = resolve(:'BusinessObjectConfiguration', field_options[:bo_api_name])
        data_source = field_options[:data_source].split('_')
        data_source[-1] = field_options[:bo_id]
        field_options[:data_source] = data_source.join('_')
        conditions = JSON.parse(field_options[:conditions])
        conditions.each do |_category, rules|
          resolve_co_filter(rules)
        end
        field_options[:conditions] = conditions.to_json
        field_options
      end

      def resolve_co_filter(rules)
        rules.each do |cond|
          if cond['parent_value'].eql?('current_user')
            resolved_id = resolve(:UserFieldConfiguration, cond['value'])
            cond['value'] = Account.current.all_contact_fields.find_by(id: resolved_id)&.name
          else
            Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(cond, self)
            cond.delete('resolver_meta')
            cond.delete('name_module_type')
            cond.delete('name_api_name')
          end
        end
      end

      def validate_update_field(field, model_hash)
        raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('instance_management.config_validations.service_catalog_shared_field.field_type_differ')) if field.type != model_hash[:type]
        return unless label_changing?(field, model_hash) && label_conflicts_in_target?(model_hash)
        raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('instance_management.config_validations.service_catalog_shared_field.label_not_unique'))
      end

      def label_changing?(field, model_hash)
        hash_label_value = fetch_label_value(model_hash)
        hash_label_value != field.label_value
      end

      def label_conflicts_in_target?(model_hash)
        !ReferenceForm::ServiceObjects::ValidateField.label_uniqueness?(service_form, fetch_label_value(model_hash))
      end

      def fetch_label_value(model_hash)
        (model_hash[:type] == ServiceCatalog::ReferenceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]) ? model_hash.dig(:field_options, :content_name) : model_hash[:label]
      end

      def validate_field_limit
        raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('instance_management.config_validations.service_catalog_shared_field.field_limit_reached')) if ReferenceForm::ServiceObjects::ValidateField.field_limit_reached?(service_form)
      end
    end
  end
end
