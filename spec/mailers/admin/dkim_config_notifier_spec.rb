# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Admin::DkimConfigNotifier, type: :mailer do
  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  it 'should send dkim notification' do
    dkim_config = FactoryBot.build(:dkim_config, email_domain: "#{Faker::Internet.domain_word}.com", account_id: @account.id)
    dkim_config.save
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:send_notification_to_admins, dkim_config, @agent)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql(@account.admin_task_agents.map(&:email))
    expect(delivered_mail.from).to eql([Helpdesk::EMAIL[:from]])
    expect(delivered_mail.subject).to eq "SPF and DKIM authentication successful for #{dkim_config.email_domain}"
  end
end
