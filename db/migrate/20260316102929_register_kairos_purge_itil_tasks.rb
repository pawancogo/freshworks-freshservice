# frozen_string_literal: true

# Auto-generated migration to register Kairos purge job for itil_tasks
# This migration runs once during deployment to register the scheduled job
class RegisterKairosPurgeItilTasks < ActiveRecord::Migration[6.1]
  shard :none

  def up
    Rails.logger.info "Registering Kairos purge job for itil_tasks..."
    Rake::Task['kairos_schedules:register_purge_itil_tasks'].invoke
    Rails.logger.info "Successfully registered Kairos purge job for itil_tasks"
  rescue StandardError => e
    Rails.logger.warn "Failed to register Kairos job for itil_tasks: #{e.message}"
    # Don't fail the migration - the job can be registered manually if needed
    # raise e
  end

  def down
    Rails.logger.info "Note: Kairos job for itil_tasks must be deleted manually if needed"
  end
end
