module Itil::AnalyticReports
  class UserDeletion < BaseWorker

    include Itil::AnalyticReports::AuthHelper

    sidekiq_options queue: :analytic_reports,retry: 3,dead: true,failures: :exhausted

    def perform(args)
      @user = args
      delete_user
    end

    private

    def delete_user
      begin
        auth_token = get_user_deletion_token
        endpoint = USER_DELETION_URL 
         resp = HTTParty.post(endpoint, {
          headers: { 'Content-Type' => 'application/json',
                      'auth' => auth_token,
                      'appName' => WorkspaceStrategies::Helpers::Analytics.fetch('client_name')},
          timeout: 60,
        })
        if resp.success?
          Rails.logger.info "[FV-USER-DEL] User with id: #{@user[:id]} and account_id: #{Account.current&.id} deleted successfully"
        else
          Rails.logger.info "[FV-USER-DEL] User with id: #{@user[:id]} and account_id: #{Account.current&.id} deletion failed with response #{resp.inspect}"
        end
      rescue => error
        Rails.logger.info "[FV-USER-DEL] User Deletion for account_id: #{Account.current&.id} failed due to #{error.message} with #{error.backtrace}"
      end
    end

    def get_user_deletion_token
      JWT.encode({
                     tenantId: Account.current.id,
                     userId: @user[:id],
                     email: @user[:email],
                     action: 'DELETE'
                 }, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret'), 'HS256')
    end

  end
end