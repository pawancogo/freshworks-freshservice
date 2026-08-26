# frozen_string_literal:true
module Itil::MultiSelectModelMethods
  def multi_dropdown_data
    value = read_attribute(:multi_dropdown_data)
    value.present? ? value : {}
  end
  # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
  def model_changes
    changes = self.changes[:multi_dropdown_data]
    return {} unless changes.present?
    old_changes = changes[0].present? ? changes[0] : {}
    old_changes = JSON.load(changes[0]) if old_changes.is_a?(String)
    new_changes = changes[1]
    new_changes = JSON.load(new_changes) if new_changes.is_a?(String)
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
    model_changes
  end
  # rubocop:enable Metrics/AbcSize, Metrics/MethodLength
end
