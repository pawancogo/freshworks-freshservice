# frozen_string_literal: true

# Auto-generated migration to register Kairos purge job for solution_folders
# This migration runs once during deployment to register the scheduled job
class RegisterKairosPurgeSolutionFolders < ActiveRecord::Migration[6.1]
  shard :none

  def up
    Rails.logger.info "Registering Kairos purge job for solution_folders..."
    Rake::Task['kairos_schedules:register_purge_solution_folders'].invoke
    Rails.logger.info "Successfully registered Kairos purge job for solution_folders"
  rescue StandardError => e
    Rails.logger.warn "Failed to register Kairos job for solution_folders: #{e.message}"
    # Don't fail the migration - the job can be registered manually if needed
    # raise e
  end

  def down
    Rails.logger.info "Note: Kairos job for solution_folders must be deleted manually if needed"
  end
end
