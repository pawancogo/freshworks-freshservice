# frozen_string_literal: true

module ChangeWorkflowUtilMethods
  CONVERTABLE_NOTE_TYPES = %W(private --).deep_freeze

  # Update note events w.r.to RFC
  def enrich_note_event(item, current_account)
    if current_account.portal_config?(:request_for_change)
      item.data[:events].each_with_index do |event, index|
        if event[:name] == 'note'
          item.data[:events][index][:name] = 'note_type'
          item.data[:events][index][:value] = 'private'
        end
      end
    else
      item.data[:events].each_with_index do |event, index|
        if event[:name] == 'note_type' && CONVERTABLE_NOTE_TYPES.include?(event[:value])
          item.data[:events][index][:name] = 'note'
          item.data[:events][index].delete(:value)
        end
      end
    end
    item
  end

  # Update note actions w.r.to RFC
  def enrich_note_action(item, current_account)
    unless current_account.portal_config?(:request_for_change)
      item.data[:actions].each_with_index do |action, index|
        item.data[:actions][index][:name] = 'public_add_note' if action[:name] == 'add_note' && action[:public_add_note] == 'true'
      end
    end
    item
  end
end
