# frozen_string_literal: true
class WorkspaceStrategy < ApplicationRecord
  self.table_name = 'workspace_strategies'
  self.primary_key = :id

  enum strategy_type: Workspace::WORKSPACE_STRATEGY_TYPES

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id

  handle_record_not_unique({ index: 'index_workspace_strategies_on_acc_id_ws_id', message: { strategy: :already_present } })

  # Sets the meta data for the workspace strategy.
  # This method merges the updated data with the existing meta data and marks the meta data as changed if any updates were made.
  #
  # @param updated_data [Hash] the new meta data to be merged with the existing meta data
  def meta_data=(updated_data)
    existing_data = meta_data || {}
    changed = deep_merge_metadata(existing_data, updated_data)
    meta_data_will_change! if changed
    super(existing_data)
  end

  def primary_contact_name
    first_name = meta_data['primary_contact']['first_name'].to_s.strip
    last_name = meta_data['primary_contact']['last_name'].to_s.strip
    [first_name, last_name].reject(&:empty?).join(' ')
  end

  def location_id
    meta_data['location_id']
  end

  # Association to fetch the location
  def primary_location
    Cmdb::Location.find_by(id: location_id) if location_id.present?
  end

  private

  # Recursively merges nested hashes and tracks if any changes were made.
  # This method updates the existing hash with values from the updates hash.
  #
  # @param existing [Hash] the original hash to be updated
  # @param updates [Hash] the new values to merge into the existing hash
  # @return [Boolean] true if any changes were made to the existing hash, false otherwise
  def deep_merge_metadata(existing, updates)
    changed = false
    updates.each do |key, new_val|
      old_val = existing[key]
      if old_val.is_a?(Hash) && new_val.is_a?(Hash)
        changed = deep_merge_metadata(old_val, new_val) || changed
      elsif new_val != old_val && !new_val.nil?
        existing[key] = new_val
        changed = true
      end
    end
    changed
  end
end
