# frozen_string_literal: true

require 'spec_helper'

describe MarketplaceAppSeeding::ZoomPhoneWorker, :sidekiq_testing_inline do
  before do
    @account.make_current
  end

  it 'should seed Zoom Phone as custom source' do
    Sidekiq::Testing.inline! { MarketplaceAppSeeding::ZoomPhoneWorker.perform_async({app_name: 'zoom_phone'}) }
  end

  it 'should not seed Zoom Phone as custom source if it is already available' do
    zoom_phone_source = @account.ticket_sources.new({ is_default: false, value: 'Zoom Phone' })
    zoom_phone_source.save(validate: false)
    Sidekiq::Testing.inline! { MarketplaceAppSeeding::ZoomPhoneWorker.perform_async({app_name: 'zoom_phone'}) }
  end

  it 'should throw exception when the source seeding fails' do
    allow_any_instance_of(Marketplace::TicketSourceSeed).to receive(:seed_ticket_source).and_raise(StandardError, 'Test exception')
    Sidekiq::Testing.inline! { MarketplaceAppSeeding::ZoomPhoneWorker.perform_async({app_name: 'zoom_phone'}) }
  end
end
