# frozen_string_literal: true

module StatusPage
  class DeleteAccountService < ::ApplicationService
    def initialize(status_page_account_id:)
      @status_page_account_id = status_page_account_id
    end

    def call
      return unless status_page_account_id

      delete_account
    end

    private

    attr_reader :status_page_account_id

    def delete_account
      @response = ProxyService.new({}, delete_url(status_page_account_id), :DELETE).perform
    end

    def delete_url(status_page_account_id)
      "#{StatusPage::Constants::ENDPOINTS[:account]}/#{status_page_account_id}"
    end
  end
end
