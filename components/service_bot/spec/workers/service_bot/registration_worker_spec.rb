# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::RegistrationWorker do
  let(:worker) { described_class.new }
  let(:expected_channel_headers) { {authorization: FRESHCHANNEL_CONFIG[:basic_token], ACCOUNT_ID: @account.id.to_s, 'Content-Type': 'application/json'}.with_indifferent_access }
  let(:expected_freddy_headers) { {authorization: 'Bearer 123-abc-456', 'Content-Type': 'application/json'}.with_indifferent_access }

  before_all do
    @ms_config = {inputs: {app_name: 'msteams', tenant_id: '5e181863-d93b-4ae0-b388-ef6a1fef658b', channel_id: 1094}}
    @installed_application = FactoryBot.build(:installed_application, application_id: 1, account_id: @account.id, configs: {inputs: {}})
    FRESHCHANNEL_CONFIG[:pod] = 'TEST_POD'
  end

  describe '#perform' do

    context 'uninstall action' do
      describe '#deregister_channels' do
        let(:expected_url) { FRESHCHANNEL_CONFIG[:base_url] + FRESHCHANNEL_CONFIG[:register_path] + "/#{@ms_config.dig(:inputs, :channel_id)}" }

        before(:each) do
          expect(worker).to receive(:deregister_freddy).once
        end

        context 'when without any exceptions' do
          it 'calls channel deregister service' do
            expect(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:new).once
            worker.perform({action: 'uninstall', configs: @ms_config})
          end
        end

        context 'when exception raised' do
          it 'should handle properly' do
            allow_any_instance_of(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:call).and_raise('channel deregistration failed')
            expect(NewRelic::Agent).to receive(:notice_error).once
            worker.perform({action: 'uninstall', configs: @ms_config})
          end
        end
      end

      describe '#deregister_freddy' do
        before(:each) do
          expect(worker).to receive(:deregister_channels).once
        end

        context 'when without any exceptions' do
          it 'calls freddy updater service with uninstall params' do
            expect(IntegrationServices::Services::Freddy::Updater).to receive(:new).with(action: :uninstall, application_name: 'msteams').once
            worker.perform({action: 'uninstall', configs: @ms_config})
          end
        end

        context 'when exception raised' do
          it 'should handle properly' do
            allow_any_instance_of(IntegrationServices::Services::Freddy::Updater).to receive(:call).and_raise('freddy deregistration failed')
            expect(NewRelic::Agent).to receive(:notice_error).once
            worker.perform({action: 'uninstall', configs: @ms_config})
          end
        end
      end
    end

    context 'clear_user action' do
      let(:expected_url) { "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:delete_user_path] % {channel_id: @ms_config.dig(:inputs, :channel_id)}}" }
      let(:expected_headers) { expected_channel_headers.merge({profileUniqueId: 'test@freshservice.com', channelType: 'MS_TEAMS'}) }

      context 'when without any exceptions' do
        it 'should clear user details' do
          expect(worker).to receive(:http_request).with(
              expected_headers, expected_url, {}, :delete, :channels
          ).once
          worker.perform({action: 'clear_user', configs: @ms_config, email_id: 'test@freshservice.com'})
        end
      end

      context 'when exception raised' do
        it 'should handle properly' do
          expect(worker).to receive(:http_request).with(expected_headers, expected_url, {}, :delete, :channels).and_yield('clear user from channel failed')
          expect(NewRelic::Agent).to receive(:notice_error).with('clear user from channel failed')
          worker.perform({action: 'clear_user', configs: @ms_config, email_id: 'test@freshservice.com'})
        end
      end
    end
  end

  describe '#deregister_channels' do
    before do
      allow(worker).to receive(:log_channel_id)
      allow(worker).to receive(:channel_id).and_return(1094) # Ensure channel_id is set
    end

    context 'when RestClient::Exception is raised' do
      it 'logs the error and notifies NewRelic' do
        exception = RestClient::Exception.new
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:call).and_raise(exception)
        expect(Rails.logger).to receive(:info).with(/err: #{exception}, err_response:/)
        expect(NewRelic::Agent).to receive(:notice_error).with(exception)
        worker.send(:deregister_channels)
      end
    end

    context 'when StandardError is raised' do
      it 'logs the error and notifies NewRelic' do
        exception = StandardError.new('Some error')
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:call).and_raise(exception)
        expect(Rails.logger).to receive(:info).with(/Error while de registering with channels #{exception}/)
        expect(NewRelic::Agent).to receive(:notice_error).with(exception)
        worker.send(:deregister_channels)
      end
    end
  end

  describe '#http_request' do
    let(:headers) { { 'Content-Type' => 'application/json' } }
    let(:url) { 'http://example.com' }
    let(:body) { { key: 'value' }.to_json }
    let(:http_method) { :post }
    let(:handler) { :some_handler }
    let(:response) { double('response') }

    before do
      allow(VirtualAgent::FreshchannelProxy).to receive(:new).and_return(double(call: response))
    end

    it 'returns a response when successful' do
      result = worker.send(:http_request, headers, url, body, http_method, handler) { |e| raise e }
      expect(result).to eq(response)
    end

    it 'yields an exception when an error occurs' do
      allow(VirtualAgent::FreshchannelProxy).to receive(:new).and_raise(StandardError.new('error'))
      expect { |b| worker.send(:http_request, headers, url, body, http_method, handler, &b) }.to yield_with_args(StandardError)
    end
  end
end
