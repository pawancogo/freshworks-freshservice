# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Helpers
      module CatalogItemFieldHelper
        LOOKUP_CONFIG_HASH = { department_id: :DepartmentConfiguration, location_id: :LocationConfiguration, requester_group_id: :RequesterGroupConfiguration, agent_group_id: :AgentGroupConfiguration, ci_type_id: :AssetTypeConfiguration }

        private

        def fetch_field_api_names(fields)
          api_names = []

          return api_names if fields.blank?

          api_names = fields.map { |field| field[:field_options][:im_api_name] }
          fields.each do |field|
            api_names.concat(fetch_field_api_names(field[:fields]))
          end

          api_names
        end

        def transform_name(field_name)
          field_name = field_name.sub(/_[^_]+\z/, '') if field_name.ends_with?("_#{source_account_id}")
          "#{field_name}_#{Account.current.id}"
        end

        def build_nested_fields(field_attr, item = nil, shared_fields = nil)
          field_attr.each { |field| build_nested_fields(field, item, shared_fields) } if field_attr.is_a?(Array)
          return if field_attr.is_a?(Array)
          field_attr[:name] = transform_name(field_attr[:name])
          resolve_derived_field(field_attr, shared_fields) if field_attr[:derived] && shared_fields.present?
          field = item.present? ? item.find_field_by(:im_api_name,  field_attr[:field_options][:im_api_name]) : find_config_by_api_name(field_attr[:field_options][:im_api_name])
          field_attr = handle_column_name(field, field_attr) if item.present?
          field_attr[:id] = fetch_field_id(field, field_attr)
          api_name_mapper = fetch_api_name_mapper(field, field_attr)
          item_field_name_cache[field_attr[:name]] = field_attr[:id]
          build_choices(field_attr, api_name_mapper, true)
          nested_field = field_attr[:fields]
          build_nested_fields(nested_field, item, shared_fields) if nested_field.present?
        end

        def handle_column_name(field, field_attr)
          if field.present?
            field_attr[:column_name] = field.column_name
          else
            field_attr.delete(:column_name)
          end
          field_attr
        end

        def fetch_field_id(field, field_attributes)
          return field.id if field.present?
          return field_attributes.dig(:reference, :field_id) if field_attributes[:derived] && field_attributes.dig(:reference, :field_id).present?
          SecureRandom.uuid
        end

        def fetch_api_name_mapper(field, field_attributes)
          return {} if field_attributes[:choices].blank?
          return field.choices.index_by(&:internal_name) if field.present?
          return fetch_shared_field_api_name_mapper(field_attributes.dig(:reference, :field_id)) if field_attributes[:derived] && field_attributes.dig(:reference, :field_id).present?
          {}
        end

        def fetch_shared_field_api_name_mapper(shared_field_id)
          shared_field = reference_form.find_field_by(:id, shared_field_id)
          shared_field.choices.index_by(&:internal_name)
        end

        def build_choices(model_hash, api_name_mapper, nested_field = false)
          choice_hash = model_hash.delete(:choices) || {}
          new_api_names = choice_hash.map { |c| c[:internal_name] }.to_set
          choice_hash = set_choice_hash_id_position(choice_hash, api_name_mapper)
          api_name_mapper.each do |api_name, choice|
            if !new_api_names.include?(api_name) && nested_field
              choice_hash << { id: choice.id, internal_name: api_name, _destroy: true }
            elsif !new_api_names.include?(api_name)
              choice_hash << { id: choice.id, internal_name: api_name, value: choice.value, position: choice.position }
            end
          end
          model_hash[:choices] = choice_hash
        end

        def set_choice_hash_id_position(choice_hash, api_name_mapper)
          position = 1
          choice_hash.each do |choice|
            choice_api_name = choice[:internal_name]
            choice[:id] = api_name_mapper[choice_api_name]&.id || SecureRandom.uuid
            item_field_choice_cache[choice_api_name] = choice[:id]
            choice[:position] = position
            position += 1
          end
          choice_hash.uniq { |choice| choice[:id] }
        end

        def resolve_choice_dependent_ids(model_hash)
          model_hash[:choices].each do |choice|
            next if choice[:dependent_ids].blank?
            (choice[:dependent_ids][:choice] || []).map! do |api_name|
              item_field_choice_cache[api_name] || api_name
            end
            (choice[:dependent_ids][:field] || []).map! do |api_name|
              item_field_name_cache[transform_name(api_name)] || api_name
            end
          end
          model_hash[:fields].each { |field_hash| resolve_choice_dependent_ids(field_hash) }
        end

        def resolve_field_options(field_attributes, item = nil)
          field_attributes[:fields].each { |field| resolve_field_options(field, item) }
          lookup_fields = field_attributes[:field_options][:conditions].each do |_category, conditions|
            conditions.each do |cond|
              klass_name = LOOKUP_CONFIG_HASH[cond[:name].to_sym]
              next if klass_name.nil?
              cond[:value] = resolve(klass_name, cond[:value]).to_s
            end
          end
          field_attributes[:field_options][:conditions] = lookup_fields.to_json unless lookup_fields.nil?
          resolve_pre_population(field_attributes) if field_attributes[:field_options][:prepopulation_value].present?
        end

        def resolve_pre_population(field_attributes)
          service = UserFields::Service.new(current_user: nil)
          api_name = service.extract_requester_field_identifier(field_attributes.dig(:field_options, :prepopulation_value))
          return if api_name.blank?

          # Virtual fields like location_name and department don't exist in UserFieldConfiguration
          # They're resolved from UserBlueprint, so we keep the placeholder as-is
          if UserFields::Service::VIRTUAL_PREPOPULATION_FIELDS.include?(api_name)
            # Keep the prepopulation_value unchanged - it's already in the correct format
            return
          end

          resolved_id = resolve(:UserFieldConfiguration, api_name)
          return if resolved_id.blank?

          field_attributes[:field_options][:prepopulation_value] = service.build_requester_placeholder(resolved_id)
        end

        def item_field_choice_cache
          @item_field_choice_cache ||= {}
        end

        def item_field_name_cache
          @item_field_name_cache ||= {}
        end
      end
    end
  end
end
