# frozen_string_literal: true
account = Account.current

def self.secrets
  Cmdb::Discovery::Constants::DISCOVERY_TOOLS.each_with_object([]) do |tool, arr|
    arr.push({ service_type: tool, secret: SecureRandom.uuid })
  end
end

begin
  ServiceAuthentication.seed_many(
    :account_id,
    :service_type,
    secrets.map do |s| {
        account_id: account.id,
        secret: s[:secret],
        service_type: s[:service_type]
    }
    end
  )
rescue => e
  Rails.logger.error("Error occurred while populating secrets for discovery tools for the account #{account.id}, error_message: #{e.message}")
  NewRelic::Agent.notice_error(e, { account_id: account.id, message: "Error occurred while populating secrets for discovery tools, error_message: #{e.message}"})
end
