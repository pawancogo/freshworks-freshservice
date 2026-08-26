# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Account::AppcuesUserDeleteWorker < BaseWorker
  sidekiq_options queue: :appcues, retry: 3

  def perform(args)
    @args = args.deep_symbolize_keys!
    user_ids = Array(@args[:user_ids] || @args[:user_id]) # Handle both single and bulk deletion
    make_gdpr_deletion_request(user_ids)
  end

  def make_gdpr_deletion_request(user_ids)
    begin
      auth = Base64.strict_encode64("#{APPCUES_TOKENS['api_key']}:") # legacy key with no password

      headers = { 'Authorization' => "Basic #{auth}", 'Content-Type' => 'application/json' }

      ServiceHelpers::ServiceClient.new(headers, { users: user_ids }.to_json, :post, APPCUES_TOKENS['api_url'] , :appcues).make_request
    rescue => e
      # Ignore 404 errors as the user may not exist in Appcues anymore
      # Log and report any other unexpected errors for monitoring and retry if needed
      unless e.is_a?(RestClient::NotFound)
        Rails.logger.info("Error in AppcuesUserDeleteWorker:: While making GDPR deletion request: #{e.message}")
        NewRelic::Agent.notice_error(e)
        raise e
      end
    end
  end
end
