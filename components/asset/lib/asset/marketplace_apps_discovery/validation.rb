# frozen_string_literal: true
module Asset
  module MarketplaceAppsDiscovery
    class Validation
      class Payload < ApiValidation
        def initialize(params)
          super(params, nil, true)
          set_custom_field_types_validations
        end

        attr_reader :payload_type, :computer_fields
        attr_accessor :name, :asset_tag, :impact, :usage_type, :user_id, :department_id, :location_id, :group_id
        attr_accessor :depreciation_id, :agent_id, :assigned_on, :description, :end_of_life

        validates :name, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
        validates :asset_tag, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
        validates :impact, custom_inclusion: { in: [1, 2, 3] }
        validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }
        validates :end_of_life, date_time: { allow_nil: true, only_date: true, message: :invalid_date_format}
        validates :usage_type, custom_inclusion: { in: Asset::AssetConstants::USAGE_TYPE_OPTIONS }
        validates :location_id, :department_id, :agent_id, :user_id, :group_id, custom_numericality: { only_integer: true, ignore_string: :allow_string_param, greater_than: Cmdb::CmdbConstants::MIN_BIGINT_VAL, less_than: Cmdb::CmdbConstants::MAX_BIGINT_VAL, custom_message: :min_max_exceeded, message_options: { min_value: Cmdb::CmdbConstants::MIN_BIGINT_VAL + 1, max_value: Cmdb::CmdbConstants::MAX_BIGINT_VAL - 1 }}
        validates :assigned_on, date_time: { allow_nil: true }

        private

        def set_custom_field_types_validations
          computer_fields.each do |field|
            singleton_class.send(:attr_accessor, field.name)
            col_type = Asset::AssetConstants::EXCLUDED_FIELD_TYPES_FOR_VALIDATIONS.include?(field.field_type) ? :text : field.col_type.to_sym
            validation_hash = Marshal.load(Marshal.dump(Asset::AssetConstants::COLTYPE_VS_DATATYPE[col_type]))
            validation_hash[:required] = field.required
            singleton_class.public_send(:validates, field.name.to_sym, validation_hash)
            validation_for_nested_field(field, validation_hash[:required]) if field.nested_field?
          end
        end

        def validation_for_nested_field(field, required = false)
          # base cond to check if type_fields are present in payload
          return unless @level_field_attributes
          field_value = @level_field_attributes[field.name.to_sym]
          # field.nested_choices_hash - {"category": { "subcategory 1" => ["item 1", "item 2"] } }
          choices = (field_value.present? && field.nested_choices_hash.key?(field_value)) ? field.nested_choices_hash[field_value] : :not_found
          field.nested_fields.each do |sub_field|
            singleton_class.send(:attr_accessor, sub_field.name)
            validation_hash = Marshal.load(Marshal.dump(Asset::AssetConstants::COLTYPE_VS_DATATYPE[:dropdown]))
            sub_field_value = @level_field_attributes[sub_field.name.to_sym]
            # If the choices are :not_found then we are updaing the required value
            validation_hash[:required] = (choices == :not_found) ? required : (required && !choices.empty?)
            singleton_class.public_send(:validates, sub_field.name.to_sym, validation_hash)
            required = false if !validation_hash[:required]
            choices = get_subfield_choices(sub_field_value, choices)
          end
        end

        def get_subfield_choices(field_value, choices)
          return choices[field_value] if field_value.present? && choices != :not_found && !choices.is_a?(Array) && choices.key?(field_value)
          :not_found
        end
      end
    end
  end
end
