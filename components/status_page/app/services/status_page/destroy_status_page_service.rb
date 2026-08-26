# frozen_string_literal: true

module StatusPage
  class DestroyStatusPageService < ApplicationService
    def initialize(config:, status_page:)
      @config = config
      @status_page = status_page
    end

    def call
      return unless config && status_page
      # We can have multiple status page within a workspace, hence deleting only the entry of associated status page
      # Ideally we should be destroying the config object here. Since this wouldn't delete the account in status page side,
      # we require the config mapping to map the newly created status page to the correct account.
      # This can be fixed when we remove sending status page account id in the create status page API
      config.config[:status_pages].delete(status_page)
      config.save!
      ::StatusPage::Ticket::CleanupWorker.enqueue(status_page_id: status_page[:id])
      ::StatusPage::Maintenance::CleanupWorker.enqueue(status_page_id: status_page[:id])
    end

    private

    attr_reader :config, :status_page
  end
end
