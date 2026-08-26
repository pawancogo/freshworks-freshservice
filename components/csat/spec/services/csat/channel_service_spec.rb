# frozen_string_literal: true

require 'rails_helper'

module Csat
  RSpec.describe ChannelService, type: :service do
    let(:survey_id) { '12345' }
    let(:workspace) { Workspace.primary_workspace }
    let(:channels) do
      [
        { 'id' => '67890', 'type' => 'email' },
        { 'id' => '54321', 'type' => 'slack' }
      ]
    end
    let(:params) do
      {
        'survey_id' => survey_id,
        'channels' => channels,
        'channel_params' => {
          'schedule_info' => {
            'survey_link_expiry_in_days' => 30,
            'remind_in' => [3, 5, 7]
          }
        },
        'workspace_id' => workspace.display_id
      }
    end

    let(:action) { 'update' }
    let(:service) { described_class.new(action: action, params: params) }

    let(:channel_hash) { [{ 'type' => 'PORTAL', 'portal_content' => Faker::Lorem.word, 'button_placeholder_content' => Faker::Lorem.word }] }
    let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, channels: channel_hash, account_id: account.id) }
    let(:survey_trigger_id) { survey_trigger.id }

    before(:each) { @agent.make_current }

    describe '#call' do
      subject { service.call }

      context 'when action is update' do
        it 'calls the process_channels method' do
          expect(service).to receive(:process_channels)
          subject
        end
      end

      context 'when action is not update' do
        let(:action) { 'delete' }
        it 'calls the process_channels method' do
          expect(service).to receive(:process_channels)
          subject
        end
      end
    end

    describe '#process_channels' do
      subject { service.send(:process_channels) }

      context 'when survey_id is blank' do
        let(:params) { { 'survey_id' => '', 'channels' => channels, 'workspace_id' => workspace.display_id } }

        it 'returns failure response' do
          expect(subject).to eq({ success: false })
        end
      end

      context 'when channels are empty' do
        let(:params) { { 'survey_id' => survey_id, 'channels' => [], 'workspace_id' => workspace.display_id } }

        it 'returns failure response' do
          expect(subject).to eq({ success: false })
        end
      end

      context 'when valid survey_id and channels are provided' do
        before do
          allow(service).to receive(:process_channel)
        end

        context 'update action' do
          it 'calls process_channel for each channel during update if survey trigger is active' do
            service.request_params['survey_trigger_id'] = survey_trigger_id
            channels.each do |channel|
              # pause & active should be called after update.
              expect(service).to receive(:process_channel).with(channel)
              expect(service).to receive(:process_channel).with(channel, Constants::PAUSE)
              expect(service).to receive(:process_channel).with(channel, Constants::ACTIVATE)
            end
            subject
          end

          it 'calls process_channel for each channel during update if survey trigger is not active' do
            survey_trigger.active = false
            survey_trigger.save(validate: false)
            service.request_params['survey_trigger_id'] = survey_trigger_id
            channels.each do |channel|
              expect(service).to receive(:process_channel).with(channel)
            end
            subject
          ensure
            survey_trigger.active = true
            survey_trigger.save(validate: false)
          end
        end

        context 'when action is ACTIVATE' do
          let(:action) { Constants::ACTIVATE }

          it 'calls process_channel with ACTIVATE' do
            service.request_params['survey_trigger_id'] = survey_trigger_id
            expect(service).to receive(:process_channel).with(anything, Constants::ACTIVATE)
            service.call
          end
        end

        context 'when action is PAUSE' do
          let(:action) { Constants::PAUSE }

          it 'calls process_channel with PAUSE' do
            service.request_params['survey_trigger_id'] = survey_trigger_id
            expect(service).to receive(:process_channel).with(anything, Constants::PAUSE)
            service.call
          end
        end

        context 'transaction_create action' do
          let(:action) { Constants::TRANSACTION_CREATE }
          it 'calls process_custom_channel and process_channel for each channel during transaction create' do
            service.request_params['survey_trigger_id'] = survey_trigger_id
            channels.each do |channel|
              expect(service).to receive(:process_custom_channel).with(channel, service.request_params['channel_params'])
              expect(service).to receive(:process_channel).with(channel, Constants::ACTIVATE)
            end
            subject
          end
        end

        context 'scheduled_create action' do
          let(:action) { Constants::SCHEDULED_CREATE }
          it 'calls process_custom_channel and process_channel for each channel during SCHEDULED trigger create' do
            service.request_params['survey_trigger_id'] = survey_trigger_id
            channels.each do |channel|
              expect(service).to receive(:process_custom_channel).with(channel, service.request_params['channel_params'].merge(service.send(:scheduled_email_default_content)))
              expect(service).to receive(:process_channel).with(channel, Constants::PAUSE)
            end
            subject
          end
        end

        context 'delete action' do
          let(:action) { 'delete' }

          it 'calls process_channel for each channel during delete' do
            channels.each do |channel|
              expect(service).to receive(:process_channel).with(channel, action)
            end
            subject
          end

          it 'should not call process_channel for each channel during delete - when channel id is not present' do
            deleted_channels = [
              { 'id' => 123, 'type' => 'email' },
              { 'type' => 'slack' }
            ]
            service.request_params['channels'] = deleted_channels
            deleted_channels.each do |channel|
              if channel['id'].present?
                expect(service).to receive(:process_channel).with(channel, action)
              else
                expect(service).not_to receive(:process_channel).with(channel, action)
              end
            end
            subject
          end
        end
      end

      context 'when activate_channel param is true' do
        it 'should call activate_channel method' do
          service.request_params['survey_trigger_id'] = survey_trigger_id
          channels.each do |channel|
            expect(service).to receive(:process_channel).with(channel)
            expect(service).to receive(:process_channel).with(channel, 'pause')
            expect(service).to receive(:process_channel).with(channel, 'activate')
          end
          subject
        end
      end
    end

    describe '#process_custom_channel' do

      before(:each) { allow_any_instance_of(ChannelService).to receive(:survey_serv_claims).and_return({}) }

      context 'when method is post' do
        let(:response) { double('Response', status: 200, body: { success: true, id: '1234' }.to_json) }
        subject { service.send(:process_custom_channel, channel_hash[0]) }

        it 'make a client request with correct parameters to create collector for v2_portal' do
          allow_any_instance_of(ChannelService).to receive(:current_account).and_return(account)
          allow_any_instance_of(ChannelService).to receive(:process_channel).and_return(true)
          allow_any_instance_of(ChannelService).to receive(:payload_with_user_privileges).and_return({})
          service.request_params['survey_trigger_id'] = survey_trigger_id
          expect(service).to receive(:make_client_request).with(
            body: { 'surveyId': survey_id, 'channel': 'WEB_APP' },
            config_endpoint_key: :survey_collectors,
            placeholder_url_params: { surveyId: survey_id },
            payload: {},
            method: 'post'
          ).and_return(response)
          subject
          survey_trigger = @account.survey_triggers.find_by(id: survey_trigger_id)
          expect(survey_trigger.channels[0]['id']).to be_present
        end

        it 'make a client request with correct parameters to create collector for email channel' do
          allow_any_instance_of(ChannelService).to receive(:current_account).and_return(account)
          allow_any_instance_of(ChannelService).to receive(:process_channel).and_return(true)
          allow_any_instance_of(ChannelService).to receive(:payload_with_user_privileges).and_return({})
          service.request_params['survey_trigger_id'] = survey_trigger_id
          expect(service).to receive(:make_client_request).with(
            body: { 'surveyId': survey_id, 'channel': 'WEB_APP' }.merge(params['channel_params'].merge(service.send(:scheduled_email_default_content))),
            config_endpoint_key: :survey_collectors,
            placeholder_url_params: { surveyId: survey_id },
            payload: {},
            method: 'post'
          ).and_return(response)
          service.send(:process_custom_channel, channel_hash[0], params['channel_params'].merge(service.send(:scheduled_email_default_content)))
          survey_trigger = @account.survey_triggers.find_by(id: survey_trigger_id)
          expect(survey_trigger.channels[0]['id']).to be_present
        end
      end

      context 'when method is post - response is 400' do
        let(:response) { double('Response', status: 400, body: { success: false }.to_json) }
        subject { service.send(:process_custom_channel, channel_hash[0]) }

        it 'make a client request with correct parameters to create collector for v2_portal' do
          allow_any_instance_of(ChannelService).to receive(:current_account).and_return(account)
          allow_any_instance_of(ChannelService).to receive(:process_channel).and_return(true)
          allow_any_instance_of(ChannelService).to receive(:payload_with_user_privileges).and_return({})
          service.request_params['survey_trigger_id'] = survey_trigger_id
          expect(service).to receive(:make_client_request).with(
            body: { 'surveyId': survey_id, 'channel': 'WEB_APP' },
            config_endpoint_key: :survey_collectors,
            placeholder_url_params: { surveyId: survey_id },
            payload: {},
            method: 'post'
          ).and_return(response)
          subject
        end
      end
    end

    describe '#process_channel for different methods' do
      let(:channel) { channels.first }
      let(:method) { 'put' }
      let(:response) { double('Response', status: 200, body: { success: true }.to_json) }

      before(:each) { allow_any_instance_of(ChannelService).to receive(:survey_serv_claims).and_return({}) }

      subject { service.send(:process_channel, channel, method) }

      context 'when method is put' do
        it 'makes a client request with correct parameters' do
          allow_any_instance_of(ChannelService).to receive(:payload_with_user_privileges).and_return({})
          expect(service).to receive(:make_client_request_worker).with(
            body: { 'channel' => 'email' }.merge(params['channel_params']),
            config_endpoint_key: :survey_collector,
            placeholder_url_params: { surveyId: survey_id, surveyCollectorId: channel['id'] },
            payload: {},
            method: method
          ).and_return(response)
          subject
        end
      end

      context 'when method is post and id is missing in channel_hash' do
        let(:method) { 'post' }
        let(:channel_hash) { [{ 'type' => 'PORTAL', 'portal_content' => Faker::Lorem.word, 'button_placeholder_content' => Faker::Lorem.word }] }
        subject { service.send(:process_channel, channel_hash[0], method) }

        it 'makes a client request with correct parameters - support_portal_channel' do
          allow_any_instance_of(ChannelService).to receive(:current_account).and_return(account)
          allow(service).to receive(:make_client_request).and_return(response)
          expect(service).to receive(:process_custom_channel).with(channel_hash[0])
          subject
        end
      end

      context 'when method is delete' do
        let(:method) { 'delete' }

        it 'makes a client request without channel_params' do
          allow_any_instance_of(ChannelService).to receive(:payload_with_user_privileges).and_return({})
          expect(service).to receive(:make_client_request_worker).with(
            body: { 'channel' => 'email' },
            config_endpoint_key: :survey_collector,
            placeholder_url_params: { surveyId: survey_id, surveyCollectorId: channel['id'] },
            payload: {},
            method: method
          ).and_return(response)
          subject
        end

        it 'makes a client request when current user is not set' do
          mock_response = Faraday::Response.new(status: 200, body: {})
          allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
          expect(subject).not_to be_nil
        end
      end

      context 'when method is activate' do
        let(:method) { 'activate' }

        it 'makes a client request without channel_params to activate' do
          allow_any_instance_of(ChannelService).to receive(:payload_with_user_privileges).and_return({})
          expect(service).to receive(:make_client_request_worker).with(
            body: anything,
            config_endpoint_key: :activate_survey_collector,
            placeholder_url_params: { surveyId: survey_id, surveyCollectorId: channel['id'] },
            payload: {},
            method: 'put'
          ).and_return(response)
          subject
        end
      end

      context 'when method is pause' do
        let(:method) { 'pause' }

        it 'makes a client request to pause collectors' do
          allow_any_instance_of(ChannelService).to receive(:payload_with_user_privileges).and_return({})
          expect(service).to receive(:make_client_request_worker).with(
            body: anything,
            config_endpoint_key: :pause_survey_collector,
            placeholder_url_params: { surveyId: survey_id, surveyCollectorId: channel['id'] },
            payload: {},
            method: 'put'
          ).and_return(response)
          subject
        end
      end

      context 'when the response is successful' do
        before do
          allow(service).to receive(:make_client_request).and_return(response)
        end

        it 'returns the response body' do
          expect(subject).to eq(response.body)
        end
      end

      context 'when the response fails' do
        let(:response) { double('Response', status: 500, body: { error: 'Something went wrong' }.to_json) }

        before do
          allow(service).to receive(:make_client_request).and_return(response)
          allow(service).to receive(:render_failure_response).and_return({ success: false })
        end

        it 'calls render_failure_response' do
          expect(service).to receive(:render_failure_response).with(response)
          subject
        end

        it 'returns failure response' do
          expect(subject).to eq({ success: false })
        end
      end
    end

    describe '# channel_params' do
      it 'should verify data with existing channel info' do
        from_name = Time.now.to_i.to_s
        params['channel_params'] = { 'email_channel_info' => { 'from_name' => from_name } }
        service = described_class.new(action: Constants::UPDATE, params: params)
        allow_any_instance_of(ChannelService).to receive(:process_channel).and_return({ 'channel' => Constants::EMAIL_CHANNEL, 'channel_info' => { 'email_channel_info' => { 'from_name' => Time.now.to_i.to_s, 'from_email' => Time.now.to_i.to_s } }})
        result = service.send(:channel_params, channel_hash, Constants::UPDATE)
        expect(result['channel_info']['email_channel_info']['from_name']).to eq(from_name)
      end

      it 'should verify data with existing channel info is not present' do
        from_name = Time.now.to_i.to_s
        service = described_class.new(action: Constants::UPDATE, params: params)
        allow_any_instance_of(ChannelService).to receive(:process_channel).and_return({ 'channel' => Constants::EMAIL_CHANNEL, 'channel_info' => { 'email_channel_info' => { 'from_name' => from_name, 'from_email' => Time.now.to_i.to_s } }})
        result = service.send(:channel_params, channel_hash, Constants::UPDATE)
        expect(result['channel_info']['email_channel_info']['from_name']).to eq(from_name)
      end
    end

    describe '# update channels' do
      it 'should verify survey trigger disabled when schedule create during signup' do
        service.request_params['survey_trigger_id'] = survey_trigger_id
        channel_hash = survey_trigger.channels
        channel_hash[0]['action'] = Constants::SCHEDULED_CREATE
        survey_trigger.save(validate: false)
        service.send(:update_channel_id, Time.now.to_i, channel_hash[0])
        expect(survey_trigger.reload.active).to be_falsey
      end
    end
  end
end
