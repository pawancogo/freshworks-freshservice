# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Agents::EmailDomainUpdateService, type: :service do
  include RolesHelper

  describe '#call' do
    let(:agent_emails) { Array.new(3) { "#{Faker::Internet.username}@#{Faker::Internet.domain_name}" } }
    let(:role) { create_role({privilege_list: [:admin_tasks]}) }
    let(:ws_info) do [
      { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
    ]
    end
    let(:agents) do
      agent_emails.map do |email|
        add_test_agent(@account, { test_email: email, workspace_info: ws_info })
      end
    end
    let(:user) { agents.first }
    let(:email_domain) { user.email_domain }

    context 'when no other admins have the same email domain' do
      it 'removes the email domain from the redis' do
        expect(BaseRedis).to receive(:srem).with(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), email_domain)
        described_class.call(email_domain: email_domain, user_id: user.id)
      end
    end

    context 'when other admins have the same email domain' do
      before do
        add_test_agent(@account, { test_email: "#{Faker::Internet.username}@#{email_domain}", workspace_info: ws_info })
      end

      it 'does not remove the email domain from the redis' do
        expect(BaseRedis).not_to receive(:srem)
        described_class.call(email_domain: email_domain, user_id: user.id)
      end
    end

    context 'when there are agents with the same email domain' do
      before do
        add_test_agent(@account, { test_email: "#{Faker::Internet.username}@#{email_domain}" })
      end

      it 'removes the email domain from the redis' do
        expect(BaseRedis).to receive(:srem).with(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), email_domain)
        described_class.call(email_domain: email_domain, user_id: user.id)
      end
    end

    context 'when there are no other admins' do
      let(:agent_emails) { Array.new(1) { "#{Faker::Internet.username}@#{Faker::Internet.domain_name}" } }

      it 'removes the email domain from the redis' do
        expect(BaseRedis).to receive(:srem).with(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), email_domain)
        described_class.call(email_domain: email_domain, user_id: user.id)
      end
    end
  end
end
