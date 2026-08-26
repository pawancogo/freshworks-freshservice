# frozen_string_literal: true

module Sandbox::Helper::UnresolvedConflict
  include Sandbox::Helper::ConflictUtil

  def update_diff_conflict_v2(branch_diff, conflict_mapper)
    branch_keys = branch_diff.keys
    branch_keys.each do |mod_name|
      mod_hash = branch_diff[mod_name]
      source_mapper = conflict_mapper[mod_name.to_sym] || {}
      mod_name = mod_name.to_s
      next if mod_hash.blank? || mod_hash.dig(:conflict).blank?
      conflict_hash = mod_hash.dig(:conflict)
      move_conflict_to_modified(mod_hash, conflict_hash, source_mapper)
      remove_conflict(mod_hash)
      cleanup_mod_hash(mod_hash)
      branch_diff.delete(mod_name) if branch_diff[mod_name].blank?
    end
    branch_diff
  end

  def move_conflict_to_modified(mod_hash, conflict_hash, source_mapper)
    conflict_hash.each do |id, id_data|
      id_data.each do |column_name, _column_value|
        next if source_mapper.dig(id.to_sym, column_name) == 'production'
        pk_id = File.basename(id.to_s).gsub(".txt", '')
        handle_sandbox_source(mod_hash, pk_id, column_name)
      end
    end
  end

  def ui_conflict_mapper(pd_acc_id, sb_acc_id, workspace_display_id)
    ui_diff_data = ui_diff(pd_acc_id, sb_acc_id, workspace_display_id)
    ui_diff_data[:mapper_data][:conflict_mapper]
  end

  def remove_conflict(mod_hash = {})
    mod_hash.delete(:conflict)
  end

  def cleanup_mod_hash(mod_hash = {})
    return if mod_hash[:modified].present?
    mod_hash.delete(:modified)
  end
end
