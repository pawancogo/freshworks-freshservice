# frozen_string_literal: true

module InstanceManagement
  module Modules
    class AssetConfiguration < InstanceManagement::Core::Configuration
      EAGER_LOAD_ASSET_ASSOCIATIONS = [:location, :department, :user, :group, :agent, :depreciation, :cmdb_ci_level_0_field, :cmdb_ci_level_1_field, :cmdb_ci_level_2_field, :cmdb_ci_level_3_field, :cmdb_ci_level_4_field, ci_type: [ci_type_fields: [:nested_fields]]].freeze

      def scoper # Conditional copy of referred assets
        Account.current.copyable_im_asset_list.where(deleted: 0).includes(EAGER_LOAD_ASSET_ASSOCIATIONS)
      end

      def find_configs_by_api_names(api_names)
        assets = Workspace.current.config_items.where(api_name: api_names)
        Cmdb::ConfigItem.preload_lookup_fields(assets).index_by(&:api_name)
      end

      def find_config_by_api_name(api_name, workspace = Workspace.current)
        Workspace.current.config_items.find_by(api_name: api_name) || Account.current.config_items.find_by(api_name: api_name)
      end

      def export(model)
        Asset::ConfigItemBlueprint.render_as_hash(model, view: :config_export)
      end
  
      def import(asset, api_name, model_hash, import_options = {})
        asset ||= Workspace.current.config_items.new( api_name: api_name )
        ci_type_id = resolve(:AssetTypeConfiguration, model_hash.delete(:ci_type_api_name))
        asset.ci_type_id = ci_type_id
        validate_ancestor(asset.ci_type, model_hash.delete(:ci_type_ancestors))
        model_hash[:ci_type_id] = ci_type_id
        model_hash[:depreciation_id] = resolve(:AssetDepreciationConfiguration, model_hash.delete(:depreciation_api_name))
        model_hash[:location_id] = resolve(:LocationConfiguration, model_hash.delete(:location_api_name))
        model_hash[:group_id] = resolve(:AgentGroupConfiguration, model_hash.delete(:group_api_name))
        model_hash[:department_id] = resolve(:DepartmentConfiguration, model_hash.delete(:department_api_name))
        model_hash[:agent_id] = resolve(:UserConfiguration, model_hash.delete(:agent_api_name))
        model_hash[:user_id] = resolve(:UserConfiguration, model_hash.delete(:user_api_name))
        resolve_custom_field_values(model_hash)
        asset.assign_attributes(model_hash.merge(skip_mandatory_check: true, skip_default_unique_check: true))
        asset.save!
        import_result(:completed, asset)
      end

      private

      def validate_ancestor(asset_type, source_ancestors)
        return if asset_type&.ancestors.blank? || asset_type&.ancestors.map(&:api_name) == source_ancestors
        raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('instance_management.config_validations.asset_type.ancestry_mismatch'))
      end

      def resolve_custom_field_values(model_hash)
        custom_fields_hash = model_hash.delete(:custom_fields)
        return if custom_fields_hash.blank?

        model_hash[:level_field_attributes] = {}
        custom_field_hash = Account.current.ci_type_fields.reset.index_by { |f| f.api_name.to_sym }
        nested_field_hash = Account.current.nested_fields.reset.index_by { |f| f.api_name.to_sym }
        custom_fields_hash.each do |field_api_name, value|
          if nested_field_hash.key?(field_api_name)
            field = nested_field_hash[field_api_name]
          elsif custom_field_hash.key?(field_api_name)
            field = custom_field_hash[field_api_name]
            value = resolve_custom_field_value_reference(field, value) if Asset::Filters::Constants::REFERENCED_LEVEL_FIELDS.include?(field.field_type)
          else
            Rails.logger.info "Missing custom field with api_name #{field_api_name}" and next
          end
          model_hash[:level_field_attributes][field.name] = value
        end
      end

      def resolve_custom_field_value_reference(field, field_value_api_name)
        case field.field_type
        when 'default_vendor'
          resolve(:VendorConfiguration, field_value_api_name)
        when 'default_product'
          resolve(:ProductConfiguration, field_value_api_name)
        when 'default_asset_state'
          resolve(:AssetStateConfiguration, field_value_api_name)
        when 'default_domain'
          Account.current.domains.find_or_create_by(name: field_value_api_name).id
        when 'default_installed_machine' # self reference
          resolve(:AssetConfiguration, field_value_api_name, save_partially_completed: true)
        else
          raise StandardError, "Unable to resolve value for #{field.field_type}"
          nil
        end
      end

      def construct_hyperlink(model)
        "/cmdb/items/#{model.display_id}"
      end

      def fallback_url(_workspace_id)
        '/cmdb/items'
      end
    end
  end
end
