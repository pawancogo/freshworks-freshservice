# frozen_string_literal: true
module Asset
  class ComponentValidation < ApiValidation
    attr_accessor :asset, :request_params, :component_type, :component_data, :component

    validates :component_type, required: true, data_type: { rules: String }, custom_inclusion: { in:  Cmdb::Component::COMP_LABEL_BY_ID.values }, if: -> { @action.eql?('create') }
    validates :component_data, required: true, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, custom_length: { maximum: 500, message: :array_too_long }
    validate :component_supported_ci_type?, if: -> { fetch_component_type.present? }
    validate :component_type_presence, if: -> { @action.eql?('create') }
    validate :component_type_fields, if: -> { fetch_component_type.present? }

    def initialize(request_params, asset, action, component)
      super(request_params, asset)
      @request_params = request_params
      @asset = asset
      @action = action
      @component = component
    end

    private

    def component_supported_ci_type?
      if !Cmdb::CiType.has_components?(asset.ci_type.ref_id)
        errors.add(:asset_type, :invalid_component_ci_type, ci_type_name: asset.ci_type_name, component_type_name: fetch_component_type)
      else
        errors.add(:invalid_component_type, :invalid_component_type, ci_type_name: asset.ci_type_name, component_type_name: fetch_component_type) if (Asset::ComponentConstants::COMP_TYPES_BY_REF_ID[fetch_component_type] & Cmdb::CiType.path_ref_ids(asset.ci_type.ref_id)).blank?
      end
    end

    def component_type_presence
      components_by_type = asset.cmdb_components.map { |comp| comp.component_type }.each_with_object([]) { |id, arr| arr << Cmdb::Component::COMP_LABEL_BY_ID[id] }
      return unless components_by_type.include?(fetch_component_type)
      errors.add(:component_type, :existing_component_type, component_type_name: fetch_component_type)
    end

    def component_type_fields
      request_params['component_data'].each do |hsh|
        check_missing_required_fields(hsh) unless RequestStore.read(:channel_api)
        hsh.each do |key, value|
          if Asset::ComponentConstants::COMP_FIELDS_BY_TYPE[fetch_component_type].include?(key.to_sym)
            errors.add(key, :missing_field, allowed_properties: Asset::ComponentConstants::COMP_FIELDS_BY_TYPE[fetch_component_type].to_sentence, component_type_name: fetch_component_type) if value.blank?
          else
            errors.add(key, :unknown_component_property, allowed_properties: Asset::ComponentConstants::COMP_FIELDS_BY_TYPE[fetch_component_type].to_sentence, component_type_name: fetch_component_type)
          end
        end
      end
    end

    def check_missing_required_fields(hsh)
      missing_fields = Asset::ComponentConstants::REQ_COMP_FIELDS_BY_TYPE[fetch_component_type] - hsh.symbolize_keys.keys
      missing_fields.each do |field|
        errors.add(field, :missing_field)
      end
    end

    def set_error_options(error_option_hash)
      (@error_options ||= {}).merge!(error_option_hash)
    end

    def fetch_component_type
      if @action.eql?('create') && Asset::ComponentConstants::COMP_LABEL_BY_ID.value?(request_params['component_type'])
        request_params['component_type']
      elsif @component
        Asset::ComponentConstants::COMP_LABEL_BY_ID[@component.component_type]
      end
    end
  end
end
