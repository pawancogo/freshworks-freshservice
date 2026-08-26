# frozen_string_literal: true
module Itil::AnalyticReports
  class ReportsTransferAndUserDeletion < BaseWorker
    include Itil::AnalyticReports::AuthHelper

    sidekiq_options queue: :analytic_reports, retry: 3, failures: :exhausted
    sidekiq_retries_exhausted do |msg, exception|
      sidekiq_retry_handler(msg, exception)
    end

    def perform(args)
      @from_user_hash = args[:from_user]
      @to_user = Account.current.technicians.visible.find_by(id: args[:to_user_id])
      Rails.logger.error "[FS-RT-FAILED] To user: #{args[:to_user_id]} of acc: #{Account.current.id} does not exist anymore" and return if @to_user.nil?
      Rails.logger.error "[FS-RT-FAILED] To user: #{@to_user.id} of acc: #{Account.current.id} does not have analytics privilege anymore" and return unless @to_user.privilege?(:view_itil_advanced_reports, nil, options: { check_for_any_workspace: true })
      transfer_ownership(args[:shareType], args[:includeTrash])
    end

    private

    def transfer_ownership(share_type, include_trash)
      begin
        resp = HTTParty.post(TRANSFER_OWNERSHIP_URL, {
          headers: build_request_headers,
          body: build_request_body(share_type, include_trash),
          timeout: 60
        })
        raise StandardError.new("Reports ownership transfer was not successful with #{resp.inspect}") unless resp.success?
        Rails.logger.info "[FV-RT-SUCCESS] Reports ownership has been successfully transferred from #{@from_user_hash['id']} to #{@to_user.id} for acc: [#{Account.current.id}]"
        SidekiqWorker.enqueue(Itil::AnalyticReports::UserDeletion, @from_user_hash)
      rescue => error
        Rails.logger.error "[FV-RT-FAILED] Report transfer failed from #{@from_user_hash['id']} to #{@to_user.id} for acc: [#{Account.current.id}] due to #{error.message} with #{error.backtrace.join("\n")}"
        raise error
      end
    end

    def build_request_headers
      {
        'Content-Type' => 'application/json',
        'auth' => analytics_auth_token,
        'appName' => WorkspaceStrategies::Helpers::Analytics.fetch('client_name')
      }
    end

    def build_request_body(share_type, include_trash)
      {
        tenantId: Account.current.id,
        fromUserId: @from_user_hash['id'],
        toUser: {
          parentUserId: @to_user.id,
          email: @to_user.email,
          firstName: @to_user.first_name,
          lastName: @to_user.last_name
        },
        shareType: share_type.presence || 'ALL',
        includeTrash: include_trash.nil? || include_trash
      }.to_json
    end

    def self.sidekiq_retry_handler(msg, exception)
      Rails.logger.tagged(msg['jid'], '[FV-RT-RETRIES-FAILED]') { Rails.logger.error "Retries exhausted for: #{exception.message} - #{msg.inspect}" }
      super
    end
  end
end
