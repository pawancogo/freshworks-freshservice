# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Middleware::Sidekiq::Client::BelongsToAccount, type: :unit do
  before do
    @payload = {'args' => [{}] }
  end
  it 'sets partner migration if thread variables are set' do
    ::Current::PartnerMigration.enable_partner_migration!
    described_class.new.call(BaseWorker, @payload, 'dummy', nil) { true }
    expect(@payload['partner_migration']).to be true
  end

  it 'doesn not set partner migration if thread variables are missing' do
    described_class.new.call(BaseWorker, @payload, 'dummy', nil) { true }
    expect(@payload['partner_migration']).to be false
  end
end
