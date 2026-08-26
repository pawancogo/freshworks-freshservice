# frozen_string_literal: true
module Itil
  class ItilExportDelegator < BaseDelegator
    include Itil::QueryHashValidationHelper
    include Itil::Export::ExportHelper

    validate :validate_export_format
    validate :validate_data_hash, if: -> { @data_hash }
    validate :validate_advanced_data_hash, if: -> { @advanced_data_hash }
    validate :workspace_presence, if: -> { @workspace_id }
    validate :validate_export_fields
    validate :validate_export_state

    def initialize(params, cname)
      @export_fields = params[cname][:export_fields]
      @state_filter = params[cname][:state_filter]
      @format = params[cname][:format]
      @data_hash = params[cname][:data_hash] if params[cname][:data_hash].present?
      @advanced_data_hash = params[cname][:advanced_data_hash]
      @workspace_id = params[cname][:workspace_id]
      @module_type = cname
    end

    private

    def validate_export_format
      return if %w(csv xlsx).include?(@format)
      errors.add(:invalid_format, :invalid_format, accepted: 'csv, xlsx')
    end

    def validate_export_fields
      allowed_fields = export_fields.each_with_object([]) do |hash, allowed_fields|
        allowed_fields.concat(nested_fields_values(hash)) if ['nested_field', 'nested_field heading'].include?(hash[:type])
        allowed_fields.push( hash[:value] )
      end
      fields = @export_fields.keys - allowed_fields
      errors.add(:invalid_field, :invalid_field) if fields.present?
    end

    def validate_export_state
      return if ::CommonConstants::EXPORT_FILTER_STATES[@module_type.to_sym].key?(@state_filter.to_sym)
      errors.add(:invalid_filter, :invalid_filter)
    end

    def workspace_presence
      errors.add(:workspace_id, message: I18n.t('js_translations.workspace.validation.invalid_workspace_id')) unless Account.current.workspaces_from_cache_by_display_ids.key?(@workspace_id.to_i)
    end

    def validate_data_hash
      validate_itil_filter_query_hash(@data_hash, 'data_hash', @module_type.capitalize)
    end

    def validate_advanced_data_hash
      validate_adv_itil_query_hash(@advanced_data_hash, 'advanced_data_hash', @module_type.capitalize)
    end

    def nested_fields_values(key)
      key[:levels].collect { |lvl| lvl[:name] }
    end

    def export_fields
      get_export_fields(Account.current, @module_type)
    end
  end
end
