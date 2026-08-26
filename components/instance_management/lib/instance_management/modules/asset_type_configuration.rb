# frozen_string_literal: true

module InstanceManagement
  module Modules
    class AssetTypeConfiguration < InstanceManagement::Core::Configuration
      DEPRECATED_REF_IDS = [110005000000000, 110005005000000, 110005010000000, 110005015000000].freeze

      def scoper
        Cmdb::CiType.sort_by_ancestry(Account.current.ci_types.arrange(order: :ref_id))
      end

      def find_configs_by_api_names(api_names)
        Account.current.ci_types.where(api_name: api_names).index_by(&:api_name)
      end

      def export(model)
        Asset::CiTypeBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(asset_type, api_name, model_hash, import_options = {})
        asset_type ||= Account.current.ci_types.new( api_name: api_name )
        model_hash[:name] = model_hash[:name].split('_')[0..-2].append(Account.current.id).join('_')
        model_hash.delete(:ref_id) unless model_hash[:is_default] || DEPRECATED_REF_IDS.include?(model_hash[:ref_id])
        parent_asset_type_id = resolve(:AssetTypeConfiguration, model_hash.delete(:parent_ci_type_api_name))
        asset_type.parent_ci_type = parent_asset_type_id
        asset_type.parent_id = parent_asset_type_id # one is used for ancestry and other is used for ref_id generation
        validate_ancestor(asset_type, model_hash.delete(:ancestors))
        asset_type.assign_attributes(model_hash)
        asset_type.skip_parent_visibility = true
        asset_type.save!
        import_result(:completed, asset_type)
      end

      private

      def validate_ancestor(asset_type, source_ancestors)
        return if asset_type.ancestors.map(&:api_name) == source_ancestors
        raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('instance_management.config_validations.asset_type.ancestry_mismatch')) 
      end

      def populate_all_configuration
        scoper.each_slice(BATCH_SIZE) do |batch_records|
          first_record = batch_records.first
          next unless first_record.class.respond_to?(:bulk_populate_configuration, true)
          first_record.class.safe_send(:bulk_populate_configuration, batch_records, nil)
        end
      end

      private

      def construct_hyperlink(model)
        model.disabled ? '/cmdb/ci_types' : "/cmdb/ci_type_fields/#{model.id}/edit"
      end

      def fallback_url(_workspace_id)
        '/cmdb/ci_types'
      end
    end
  end
end
