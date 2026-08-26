# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Billing::FreshPipeSubscriptionCreate do
  # setup :activate_authlogic
  let!(:params) { {"skip_payload_building":true} }
  let(:worker) { described_class.new }
  let(:freshpipe_services) { FreshpipeServices::PushToCentral.new(nil) }
  it { is_expected.to be_retryable 3 }
  before(:each) do
    @account.make_current
  end

  describe '#perform' do

    it 'should send message to central freshpipe' do
      params[:account_id] = @account.id
      allow(UbxCentralBlueprint).to receive(:organisation_id).and_return(Faker::Number.number(digits: 8))
      allow(UbxCentralBlueprint).to receive(:token).and_return('XXXXXX')
      allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 8))
      result = described_class.new.perform(params)
      expect(result).to eq(true)
    end

    it 'should send message to central' do
      params[:account_id] = @account.id
      allow(UbxCentralBlueprint).to receive(:organisation_id).and_return(Faker::Number.number(digits: 8))
      allow(UbxCentralBlueprint).to receive(:token).and_return('XXXXXX')
      allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 8))
      expect(Rails.logger).to receive(:tagged).with("CENTRAL-UBX-DATA-#{@account.id}")
      result = described_class.new.perform(params)
      expect(result).to eq(true)
    end

    context 'should push payload to queue' do
      it 'should push payload to queue' do
        allow(UbxCentralBlueprint).to receive(:organisation_id).and_return(Faker::Number.number(digits: 8))
        allow(UbxCentralBlueprint).to receive(:token).and_return('XXXXXX')
        Sidekiq::Worker.clear_all
        payload = { params: { is_helpful: false, event_source: 'ms_teams', trace_id: '1234'} }
        job_count = Sidekiq::Queues.jobs_by_queue['realtime_high'].count
        Subscription.new(account_id: @account.id).send(:push_to_ubx)
        worker.perform(payload)
        expect(Sidekiq::Queues.jobs_by_queue['realtime_high'].count).to be_eql(job_count + 1)
      end
    end

    context 'should push payload to central' do
      it 'should push payload to central' do
        Sidekiq::Worker.clear_all
        allow(UbxCentralBlueprint).to receive(:organisation_id).and_return(Faker::Number.number(digits: 8))
        payload = { account_id: @account.id }
        job_count = Sidekiq::Queues.jobs_by_queue['realtime_high'].count
        Subscription.new(account: @account).send(:push_to_ubx)
        result = worker.perform(payload)
        expect(Sidekiq::Queues.jobs_by_queue['realtime_high'].count).to be_eql(job_count + 1)
        expect(result).to eq(true)
      end
    end
  end
end
