# frozen_string_literal: true
require_relative './../application_controller'

module StatusPage
  module Accounts
    class ApplicationController < StatusPage::ApplicationController
      skip_before_action :check_status_page_config
      before_action :validate_status_page_account

      around_replica_for(actions: %i[index])

      private

      def make_proxy_call(method, params, endpoint)
        ProxyService.new(
          params,
          endpoint,
          method,
          { sp_account_id: status_page_account_id, run_as_user: current_user.id }
        ).perform
      end

      def validate_status_page_account
        log_and_render_404 unless status_page_account_id
      end

      def status_page_account_id
        @status_page_account_id ||= StatusPage.account_config&.config&.dig(:account_id)
      end
    end
  end
end
