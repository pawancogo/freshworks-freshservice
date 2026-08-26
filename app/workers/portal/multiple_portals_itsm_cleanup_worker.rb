# frozen_string_literal: true

# rubocop:disable Cop/CopDisableFinder, Style/ClassAndModuleChildren
class Portal::MultiplePortalsItsmCleanupWorker < BaseWorker
  sidekiq_options queue: :portals_cleanup, retry: 3, backtrace: 10

  def perform(args)
    account = Account.current
    set_current_user args
    main_portal = account.main_portal_from_cache
    return unless main_portal

    delete_secondary_portals(account)
  rescue => e
    log_error(account, 'Cleanup worker failed', e)
    raise
  ensure
    User.reset_current_user
  end

  private

  def delete_secondary_portals(account)
    errors = []
    account.portals.exclude_main_portal.each do |portal|
      portal.destroy
    rescue => e
      log_error(account, "error destroying portal #{portal.id}", e)
      errors << e
    end
    raise errors.first if errors.any?
  end

  def log_error(account, context, exception)
    Rails.logger.error("Portal::MultiplePortalsItsmCleanupWorker #{context} for account #{account.id}: #{exception.message}\n#{exception.backtrace.join("\n")}")
  end
end
