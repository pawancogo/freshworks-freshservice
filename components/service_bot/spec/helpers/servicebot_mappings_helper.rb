# frozen_string_literal: true
module ServicebotMappingsHelper
  include GroupHelper

  def create_servicebot_mapping(account, options = {})
    group_channel = FactoryBot.build(:servicebot_mappings)
    group_channel.account_id = account.id
    group_channel.mappable_id = options[:group_id] || create_group(account, name: options[:group_name]).id
    group_channel.external_group_id = options[:external_group_id] || Faker::Number.number(digits: 4).to_i
    group_channel.channel = options[:channel] || 1
    group_channel.additional_settings = options[:additional_settings] || {}
    group_channel.save(validate: false)
    group_channel
  end
end
