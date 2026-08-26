# frozen_string_literal: true

module StatusPage
  class ErmMigratorService < ::ApplicationService
    def initialize(payload:)
      @payload = payload
    end

    def call
      # Short circuit: if no status page config exists, consider migration successful
      return true unless status_page_account_config

      response = migrate
      parse_response(response)
    end

    private

    attr_reader :payload

    def migrate
      ProxyService.new(payload, erm_migrate_url, :PUT).perform
    end

    def erm_migrate_url
      Constants::ENDPOINTS[:erm_migrate] % { account_id: status_page_account_config[:account_id] }
    end

    def status_page_account_config
      StatusPage.account_config&.config
    end

    def parse_response(response)
      parsed = JSON.parse(response.body).deep_symbolize_keys
      parsed[:success] == true
    rescue JSON::ParserError, TypeError
      false
    end
  end
end
