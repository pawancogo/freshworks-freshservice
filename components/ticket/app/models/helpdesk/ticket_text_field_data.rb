# frozen_string_literal: true
class Helpdesk::TicketTextFieldData < ApplicationRecord
  self.table_name = 'helpdesk_ticket_text_field_data'
  self.primary_key = :id

  belongs_to_account
  delegate :update_es_index, to: :ticket, allow_nil: true
  belongs_to :ticket, class_name: 'Helpdesk::Ticket', inverse_of: :non_filterable_data
  TEXT_BLOB = 'text_blob'
  PARAGRAPH_BLOB = 'paragraph_blob'
  JSON_COLUMNS = [TEXT_BLOB, PARAGRAPH_BLOB].freeze

  def model_changes
    model_changes_columns = Import::CustomField::NON_SERIALIZED_PARAGRAPH_FIELDS | JSON_COLUMNS
    changes.slice(*model_changes_columns).each_with_object({}) do |(field_type, field_changes), all_model_changes|
      next if field_changes.blank?
      if JSON_COLUMNS.include?(field_type)
        json_col_changes(field_changes, all_model_changes, field_type)
      else
        all_model_changes[field_type] = [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]
      end
    end
  end

  private

  def json_col_changes(field_changes, all_model_changes, field_type)
    old_blob_changes = field_changes[0].presence || {}
    new_blob_changes = field_changes[1]
    if new_blob_changes.blank?
      blob_nullification_changes(all_model_changes, field_type, old_blob_changes)
    else
      blob_changes(all_model_changes, field_type, old_blob_changes, new_blob_changes)
    end
  end

  def blob_nullification_changes(all_model_changes, field_type, old_blob_changes)
    changes_arr = [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]
    old_blob_changes.each do |field_name, old_value|
      all_model_changes[field_name] = if field_type.eql?(TEXT_BLOB) && Account.current.ticket_activity_reporting?
        [old_value, nil]
      else
        changes_arr
      end
    end
  end

  def blob_changes(all_model_changes, field_type, old_blob_changes, new_blob_changes)
    changes_arr = [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]
    new_blob_changes.each do |field_name, new_value|
      old_value = old_blob_changes[field_name]
      if !old_value.eql?(new_value)
        all_model_changes[field_name] = if field_type.eql?(TEXT_BLOB) && Account.current.ticket_activity_reporting?
          [old_value, new_value]
        else
          changes_arr
        end
      end
    end
  end
end
