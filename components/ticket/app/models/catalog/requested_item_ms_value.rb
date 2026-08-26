# frozen_string_literal: true
class Catalog::RequestedItemMsValue < ApplicationRecord
  self.table_name = 'catalog_requested_item_ms_values'
  self.primary_key = :id

  belongs_to_account

  def multi_dropdown_data
    value = read_attribute(:multi_dropdown_data)
    value.present? ? value : {}
  end

  def multi_dropdown_data=(val)
    begin
      write_attribute(:multi_dropdown_data, val) unless val.nil?
    rescue => err
      NewRelic::Agent.notice_error(err, description: 'Error while saving multi_dropdown_data for requested item')
    end
  end

  def model_changes
    @multi_select_field_changes || {}
  end

  def set_model_changes
    changes = self.changes[:multi_dropdown_data]
    return {} unless changes.present?
    old_changes = changes[0].present? ? changes[0] : {}
    old_changes = JSON.parse(old_changes) if old_changes.is_a?(String)
    new_changes = changes[1].present? ? changes[1] : {}
    new_changes = JSON.parse(new_changes) if new_changes.is_a?(String)
    model_changes = {}
    old_changes.each do |field_name, old_options|
      if !new_changes || !new_changes&.key?(field_name)
        model_changes[field_name] = [old_options, []]
      end
    end
    
    new_changes.each do |field_name, new_options|
      if !old_changes || !old_changes.key?(field_name)
        model_changes[field_name] = [[], new_options]
        next
      end
      old_options = old_changes[field_name]
      if old_options != new_options
        model_changes[field_name] = [old_options, new_options]
      end
    end
    deleted_choices = model_changes.map { |_, options| options[0] - options[1] }.flatten
    model_changes[:deleted_choices] = deleted_choices if deleted_choices.present?
    @multi_select_field_changes = { model_changes: model_changes }
    @multi_select_field_changes
  end
end
