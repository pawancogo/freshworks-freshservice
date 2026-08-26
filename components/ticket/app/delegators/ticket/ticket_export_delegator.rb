# frozen_string_literal: true
class Ticket::TicketExportDelegator < BaseDelegator
  include ExportCsvUtil
  include Ticket::QueryHashValidationHelper

  validate :validate_export_state, :validate_export_format, :validate_export_fields
  validate :validate_data_hash, if: -> { @data_hash }
  validate :validate_advanced_data_hash, if: -> { @advanced_data_hash }
  validate :workspace_presence, if: -> { @workspace_id }

  def initialize(params, cname)
    @export_fields = params[cname][:export_fields]
    @ticket_state_filter = params[cname][:ticket_state_filter]
    @format = params[cname][:format]
    @data_hash = params[cname][:data_hash] if params[cname][:data_hash].present?
    @advanced_data_hash = params[cname][:advanced_data_hash] if params[cname][:advanced_data_hash].present?
    @workspace_id  = params[cname][:workspace_id]
  end

  private

  def nested_fields_values(key)
    key[:levels].collect { |lvl| lvl[:name] }
  end

  def validate_export_fields
    allowed_fields = export_fields.each_with_object([]) do |hash, allowed_fields|
      allowed_fields.concat( nested_fields_values(hash) ) if hash[:type] == 'nested_field'
      allowed_fields.push( hash[:value] )
    end
    fields = @export_fields.keys - allowed_fields
    errors.add(:invalid_field, :invalid_field) if fields.present?
  end

  def validate_export_state
    return if TicketConstants::STATES_HASH.include?(@ticket_state_filter.to_sym)
    errors.add(:invalid_filter, :invalid_filter)
  end

  def validate_export_format
    return if %w(csv xlsx).include?(@format)
    errors.add(:invalid_format, :invalid_format, accepted: 'csv, xlsx')
  end

  def validate_data_hash
    validate_ticket_query_hash(@data_hash, 'data_hash')
  end

  def validate_advanced_data_hash
    validate_adv_ticket_query_hash(@advanced_data_hash, 'advanced_data_hash')
  end

  def workspace_presence
    errors.add(:workspace_id, I18n.t('js_translations.workspace.validation.invalid_workspace_id')) unless Account.current.workspaces_from_cache_by_display_ids.key?(@workspace_id.to_i)
  end
end
