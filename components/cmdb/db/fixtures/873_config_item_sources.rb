# frozen_string_literal: true
account = Account.current

def self.sources
  src_list = []
  Cmdb::CmdbHelper::AUTHORS_LABEL.values.each_with_index do |author, index|
    src_list.push({ value: author, default: 1, position: index + 1, visible: 1 })
  end
  src_list
end

begin
  Cmdb::ConfigItemSource.seed_many(
    :account_id,
    :value,
    sources.map do |src| {
      account_id: account.id,
      value: src[:value],
      default: src[:default],
      position: src[:position],
      visible: src[:visible]
    }
    end
  )
rescue => e
  Rails.logger.error("Error occurred while populating sources for the account #{account.id}, error_message: #{e.message}")
  NewRelic::Agent.notice_error(e, { account_id: account.id, message: "Error occurred while populating sources, error_message: #{e.message}"})
end
