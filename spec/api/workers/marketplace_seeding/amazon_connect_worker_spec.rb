# frozen_string_literal: true

require 'spec_helper'

describe MarketplaceAppSeeding::AmazonConnectWorker, :sidekiq_testing_inline do
  before do
    @account.make_current
  end

  it 'should seed Amazon Connect as custom source' do
    Sidekiq::Testing.inline! { MarketplaceAppSeeding::AmazonConnectWorker.perform_async({app_name: 'amazon_connect'}) }
  end

  it 'should not seed Amazon Connect as custom source if it is already available' do
    amazon_connect_source = @account.ticket_sources.new({ is_default: false, value: 'Amazon Connect' })
    amazon_connect_source.save(validate: false)
    Sidekiq::Testing.inline! { MarketplaceAppSeeding::AmazonConnectWorker.perform_async({app_name: 'amazon_connect'}) }
  end

  it 'should throw exception when the source seeding fails' do
    allow_any_instance_of(Marketplace::TicketSourceSeed).to receive(:seed_ticket_source).and_raise(StandardError, 'Test exception')
    Sidekiq::Testing.inline! { MarketplaceAppSeeding::AmazonConnectWorker.perform_async({app_name: 'amazon_connect'}) }
  end
end
