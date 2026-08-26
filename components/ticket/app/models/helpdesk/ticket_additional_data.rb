# frozen_string_literal: true
class Helpdesk::TicketAdditionalData < ApplicationRecord
  self.table_name = 'helpdesk_ticket_additional_data'
  self.primary_key = :id

  include UseIndex

  belongs_to_account
  delegate :update_es_index, to: :ticket, allow_nil: true
  belongs_to :ticket, class_name: 'Helpdesk::Ticket', foreign_key: 'ticket_id'

  Import::CustomField::GLOBAL_FIELD_COLUMNS[:custom_date].each do |date_field|
    define_method "#{date_field}=" do |value|
      workspace = account.workspaces_from_cache_by_display_ids.fetch(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      value = value.in_time_zone('UTC'.freeze).beginning_of_day.to_s if value.present? && workspace.present? && workspace.ticket_date_fields_column_to_config_from_cache[date_field]
      write_attribute(date_field.to_sym, value)
    end

    define_method "#{date_field}" do
      workspace = account.workspaces_from_cache_by_display_ids.fetch(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      value = read_attribute(date_field.to_sym)
      (value.present? && workspace.present? && workspace.ticket_date_fields_column_to_config_from_cache[date_field]) ? send(:read_attribute_before_type_cast, date_field).try(:to_date) : value
    end
  end
end
