# frozen_string_literal: true

class Support::PortalMigrationV2Worker < BaseWorker
  sidekiq_options queue: :fs_bot

  def perform(args)
    log_existing_portal_customization
    Account.current.migrate_to_support_v2!
  end

  private

  def log_existing_portal_customization
    Rails.logger.info("Log existing Portal Customization for account_id: #{Account.current.id}")
    log_main_portal_template
    log_portal_pages
  end

  def log_main_portal_template
    [:preferences, :head, :header, :footer, :custom_css, :layout].each do |field|
      Rails.logger.info("#{field}:\n#{Account.current.main_portal_from_cache.template[field]}")
    end
  end

  def log_portal_pages
    Account.current.main_portal_from_cache.template.pages.each do |page|
      Rails.logger.info("Page type: #{Portal::Page::PAGE_TYPE_TOKEN_BY_KEY[:v1][page.page_type]}\nPage content:\n#{page.content}")
    end
  end
end
