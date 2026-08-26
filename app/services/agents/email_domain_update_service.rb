# frozen_string_literal: true

# This service is used to update the redis set of admin email domains
# It iterates over all the agents in the account and removes the email domain from the redis set if no other play god admin has that email domain
module Agents
  class EmailDomainUpdateService < ApplicationService
    def initialize(email_domain:, user_id:)
      @email_domain = email_domain
      @user_id = user_id
    end

    def call
      BaseRedis.srem(Redis::RedisKeys.key(:admin_email_domains, current_account.id), email_domain) unless other_play_god_admin_email_domains.include?(email_domain)
    end

    private

    attr_reader :email_domain, :user_id

    def other_play_god_admin_email_domains
      email_domains = Set.new
      current_account.technicians.includes(:workspace_privileges).where.not(id: user_id).find_each(batch_size: ApiConstants::MAX_BULK_ITEMS) do |user|
        next unless user.play_god_admin?

        email_domains << user.email_domain
      end
      email_domains
    end
  end
end
