# frozen_string_literal: true

module InstanceManagement
  module Modules
    class AssetTypeFieldConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Account.current.ci_type_fields.includes([:ci_type, :nested_fields, picklist_values: [sub_picklist_values: :sub_picklist_values]]).order(ci_type_id: :asc, position: :asc)
      end

      def export(model)
        Asset::CiTypeFieldBlueprint.render_as_hash(model, view: :config_export)
      end

      def find_child_config_by_api_name(child_module_type, api_name, workspace)
        Cmdb::CiTypeFieldValues.find_by(account_id: Account.current.id, api_name: api_name)&.state_id
      end

      def import(field, api_name, model_hash, import_options = {})
        field ||= Account.current.ci_type_fields.find_or_initialize_by( api_name: api_name )
        is_default_field = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.key?(model_hash[:name])
        asset_type_field = is_default_field ? import_default_fields(field, model_hash) : import_custom_fields(field, model_hash, import_options)
        import_result(:completed, asset_type_field)
      end

      def sync_configuration_cache(entity_api_name, model_id, model)
        super
        sync_asset_states_in_cache(model) if model.is_default_asset_state?
      end

      private

      def sync_asset_states_in_cache(model)
        asset_states = model.ci_type_field_values.map { |asset_state| [:AssetStateConfiguration, asset_state.api_name, asset_state.state_id] }
        Workspace.current.bulk_cache_configurations(asset_states)
      end

      def import_default_fields(field, model_hash)
        model_hash[:ci_type_id] = model_hash.delete(:ci_type_api_name).to_i
        field.assign_attributes(model_hash.except!(:type, :choices, :levels, :ci_type_ancestors, :nested_choices_hash))
        field.save!
        field
      end

      def import_custom_fields(field, model_hash, import_options)
        ci_type = Account.current.ci_types.find(resolve(:AssetTypeConfiguration, model_hash.delete(:ci_type_api_name)))
        validate_ancestor(ci_type, model_hash.delete(:ci_type_ancestors))
        transform_nested_field(field, model_hash)
        transform_aws_region_field(field, model_hash) # TODO: cleanup with BOO's help
        ci_type_fields = Asset::CustomFields.new(Account.current, ci_type, action: 'edit')
        asset_states_hash = model_hash.delete(:choices) if model_hash[:field_type] == 'default_asset_state'
        model_hash.except!(:table_name, :column_name) unless import_options[:account_clone]
        asset_type_field =
          if field.new_record?
            validate_choices(model_hash.delete(:nested_choices_hash).deep_stringify_keys)
            ci_type_fields.create_field(model_hash)
          else
            create_field_choices(model_hash, field)
            ci_type_fields.edit_field model_hash.merge(id: field.id)
          end
        raise "Failed to import field due to #{ci_type_fields.invalid_fields.first.errors.messages}" if ci_type_fields.invalid_fields.present?
        import_asset_states(asset_type_field, asset_states_hash)
        asset_type_field
      end

      def create_field_choices(model_hash, field)
        return if model_hash[:nested_choices_hash].blank?

        trg_choice_hsh = field.nested_choices_hash.deep_stringify_keys
        src_choice_hsh = model_hash.delete(:nested_choices_hash).deep_stringify_keys

        merged_choice_hsh = merge_choices(src_choice_hsh, trg_choice_hsh)

        validate_choices(merged_choice_hsh)

        model_hash[:choices] = merged_choice_hsh.collect do |l1_k, l1_v|
          [
            l1_k,
            l1_k,
            l1_v.collect do |l2_k, l2_v|
              [
                l2_k,
                l2_k,
                l2_v.collect { |l3_v| [l3_v, l3_v] }
              ]
            end
          ]
        end
      end

      def merge_choices(src_choice_hsh, trg_choice_hsh)
        first_lvl_keys = src_choice_hsh.keys & trg_choice_hsh.keys

        first_lvl_keys.each do |level1_key|
          second_lvl_keys = src_choice_hsh[level1_key].keys & trg_choice_hsh[level1_key].keys

          second_lvl_keys.each do |level2_key|
            src_choice_hsh[level1_key][level2_key] = src_choice_hsh[level1_key][level2_key] | trg_choice_hsh[level1_key][level2_key]
          end
        end

        trg_choice_hsh.deep_merge!(src_choice_hsh)
      end

      def validate_choices(choices_hsh)
        return if choices_hsh.blank?

        l1_set = []
        duplicated_choice_values = []
        choices_hsh.each do |l1_k, l1_v|
          duplicated_choice_values << l1_k if l1_set.include?(l1_k.downcase)

          l1_set << l1_k.downcase
          l2_set = Set.new

          l1_v.each do |l2_k, l2_v|
            duplicated_choice_values << l2_k if l2_set.include?(l2_k.downcase)

            l2_set << l2_k.downcase
            l3_set = Set.new

            l2_v.each do |l3_v|
              duplicated_choice_values << l3_v if l3_set.include?(l3_v.downcase)
              l3_set << l3_v.downcase
            end
          end
        end

        raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('instance_management.config_validations.asset_type_field.choice_uniqness', choice_values: duplicated_choice_values.to_s)) if duplicated_choice_values.present?
      end

      def validate_ancestor(asset_type, source_ancestors)
        return if asset_type.ancestors.map(&:api_name) == source_ancestors
        raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('instance_management.config_validations.asset_type.ancestry_mismatch'))
      end

      def import_asset_states(field, asset_states_hash)
        return unless field.state_field?
        state_api_name_map = field.ci_type_field_values.index_by(&:api_name)
        asset_states_hash.map.with_index(1) do |state_array, position|
          api_name, name, is_default, deleted, state_id = state_array
          ci_type_field_value = state_api_name_map[api_name] || field.ci_type_field_values.new(api_name: api_name)
          ci_type_field_value.state_id ||= state_id
          ci_type_field_value.assign_attributes(name: name, is_default: is_default, deleted: deleted, position: position)
          ci_type_field_value.save!
        end
      end

      def transform_nested_field(field, model_hash)
        return unless model_hash[:field_type].eql?('nested_field')

        nested_field_map = field.nested_fields.map { |f| [f.api_name, f.id] }.to_h
        model_hash[:levels].each do |nested_field|
          nested_field[:id] = nested_field_map[nested_field.delete(:api_name)]
          nested_field[:type] = 'dropdown'
          nested_field[:action] = nested_field[:id].present? ? 'edit' : 'create'
        end
      end

      def transform_aws_region_field(field, model_hash)
        return unless model_hash[:field_type].eql?('default_aws_region') && model_hash[:field_options].blank?

        model_hash[:field_options] = { 'static_choices' => true }
      end

      def populate_all_configuration
        super
        scoper.find_each(batch_size: 300) do |record|
          record.class.safe_send(:bulk_populate_configuration, record.nested_fields)
          record.class.safe_send(:bulk_populate_configuration, record.ci_type_field_values)
          # handle_picklist_configuration(record.picklist_values, :populate_configuration)
        end
      end

      def verify_all_configurations
        scoper.find_each(batch_size: 300) do |record|
          validate_configuration(record)
          verify_in_batches(record.nested_fields)
          verify_in_batches(record.ci_type_field_values)
        end
        instance_config_ids_tracker
      end

      def handle_picklist_configuration(records, method_name)
        records.each do |record|
          record.safe_send(method_name)
          handle_picklist_configuration(record.sub_picklist_values, method_name)
        end
      end

      def construct_hyperlink(model)
        "/cmdb/ci_type_fields/#{model.ci_type_id}/edit"
      end

      def fallback_url(_workspace_id)
        '/cmdb/ci_types'
      end
    end
  end
end
