# frozen_string_literal: true
require_relative '../../../lib/time_off/services/time_off_availability_update_service.rb'

RSpec.describe TimeOff::Services::TimeOffAvailabilityUpdateService, type: :unit do
  let(:type) { 'start' }
  let(:params) do
    {
      account_id: 1,
      id: 123,
      version: 1640995200
    }
  end

  subject(:service) { described_class.new(type: type, params: params) }

  before do
    stub_const('ApplicationService', Class.new)
    stub_const('Account', Class.new)
    stub_const('Sharding', Class.new)
    stub_const('TimeOff::Public::UpdateAvailability', Class.new)
    stub_const('AgentAvailability::Logger', Class.new)

    allow(Account).to receive(:fetch_by_id).and_return(account)
    allow(account).to receive(:make_current)
    allow(Sharding).to receive(:admin_select_shard_of).and_yield
    allow(TimeOff::Public::UpdateAvailability).to receive(:call)
    allow(AgentAvailability::Logger).to receive(:error)
  end

  let(:account) { double('Account') }

  describe '#initialize' do
    it 'sets type and params' do
      expect(service.type).to eq(type)
      expect(service.params).to eq(params)
    end
  end

  describe '#call' do
    context 'when all required params are present' do
      it 'selects the correct shard' do
        expect(Sharding).to receive(:admin_select_shard_of).with(params[:account_id])
        service.call
      end

      it 'fetches and makes the account current' do
        expect(Account).to receive(:fetch_by_id).with(params[:account_id])
        expect(account).to receive(:make_current)
        service.call
      end

      it 'calls TimeOff::Public::UpdateAvailability with correct parameters' do
        expect(TimeOff::Public::UpdateAvailability).to receive(:call).with(
          time_off_id: params[:id].to_i,
          type: type,
          version: params[:version].to_i,
          account_id: params[:account_id]
        )
        service.call
      end

      it 'returns ok status' do
        expect(service.call).to eq({ status: :ok })
      end
    end

    context 'when account is not found' do
      before do
        allow(Account).to receive(:fetch_by_id).and_return(nil)
      end

      it 'still calls TimeOff::Public::UpdateAvailability' do
        expect(TimeOff::Public::UpdateAvailability).to receive(:call)
        service.call
      end
    end

    context 'when an error occurs' do
      let(:error) { StandardError.new('Test error') }

      before do
        allow(TimeOff::Public::UpdateAvailability).to receive(:call).and_raise(error)
      end

      it 'logs the error with correct details' do
        expect(AgentAvailability::Logger).to receive(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error while updating time off availability for account: #{params[:account_id]}, time_off_id: #{params[:id]}, type: #{type}",
          exception: error
        )
        service.call
      end

      it 'returns internal_server_error status' do
        expect(service.call).to eq({ status: :internal_server_error })
      end
    end
  end

end
