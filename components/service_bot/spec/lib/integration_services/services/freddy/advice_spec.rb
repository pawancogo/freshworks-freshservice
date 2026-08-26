# frozen_string_literal: true

require 'spec_helper'
require_relative './../../../service_bot/experience_handler/slack/ask_advice_helper.rb'

RSpec.describe IntegrationServices::Services::Freddy::Advice do
  include AskAdviceHelper
  context 'when request is initiated from teams' do
    context 'when query_text is present' do
      it 'calls freddy' do
        @agent.make_current
        # stub
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
        expect(IntegrationServices::Services::Freddy::Advice.new(freddy_payload(query_text: 'printer issues').with_indifferent_access).call).to be_truthy
      end
    end

    context 'when query_text is blank' do
      it 'return immediately' do
        @agent.make_current
        expect(IntegrationServices::Services::Freddy::Advice.new(freddy_payload(query_text: '').with_indifferent_access).call).to be_nil
      end
    end
  end

  context 'when request is initiated from slack' do
    context 'when query_text is present' do
      it 'calls freddy' do
        @agent.make_current
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
        expect(IntegrationServices::Services::Freddy::Advice.new(params: payload(action_id: 'FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_DM', value: value, query_text: 'adobe')).call).to be_truthy
      end
    end


    context 'when testing mode is enabled' do
      let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }
      let(:advice) { IntegrationServices::Services::Freddy::Advice.new(freddy_payload(query_text:'test').with_indifferent_access) }

      before do
        allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
        @agent.make_current
      end

      context 'when user is in testing mode' do
        it 'returns testing mode as true' do
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(true)
          expect(advice.send(:testing_mode)).to be true
        end
      end

      context 'when user is not in testing mode' do
        it 'returns testing mode as false' do
          allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
          expect(advice.send(:testing_mode)).to be false
        end
      end
    end

    context 'when query_text is blank' do
      it 'return immediately if there are no attachments' do
        @agent.make_current
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
        expect(IntegrationServices::Services::Freddy::Advice.new(freddy_payload(query_text: '', contains_attachment: false).with_indifferent_access).call).to be_nil
      end

      it 'calls Freddy if there are attachments' do
        @agent.make_current
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
        expect(IntegrationServices::Services::Freddy::Advice.new(freddy_payload(query_text: '', contains_attachment: true).with_indifferent_access).call).to be_truthy
      end
    end

    context 'when query_text contains at_mentions' do
      it 'clears the at_mentions from query text' do
        @agent.make_current
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
        advise = IntegrationServices::Services::Freddy::Advice.new(params: payload(action_id: 'FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_DM', value: value, query_text: '<@U293847> VPN issues'))
        payload = advise.send(:payload)
        expect(JSON.parse(payload)['query_text']).to eq('VPN issues')
      end
    end

    context 'when current user is present' do
      it 'sets current user locale in the payload' do
        add_new_user(@account, {language: 'fr'}).make_current
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
        advise = IntegrationServices::Services::Freddy::Advice.new(params: payload(action_id: 'FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_DM', value: value, query_text: '<@U293847> VPN issues'))
        payload = advise.send(:payload)
        expect(JSON.parse(payload)['user_locale']).to eq('fr')
      end
    end

    context 'when virtual_agent_v3 flag is enabled' do
      context 'when va_summarize_enabled flag is enabled and account is not in MSP mode' do
        it 'calls freddy with v2_advice_path' do
          allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
          allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          @agent.make_current
          stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:v2_advice_path]}").to_return(body: {}.to_json, status: 200)
          expect(IntegrationServices::Services::Freddy::Advice.new(freddy_payload(query_text: 'printer issues').with_indifferent_access).call).to be_truthy
        end
      end

      context 'when va_summarize_enabled flag is enabled and account is in MSP mode' do
        it 'calls freddy with advice_path' do
          allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
          allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          @agent.make_current
          stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
          expect(IntegrationServices::Services::Freddy::Advice.new(freddy_payload(query_text: 'printer issues').with_indifferent_access).call).to be_truthy
        end
      end

      context 'when va_summarize_enabled flag is not enabled' do
        it 'calls freddy with advice_path' do
          allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
          @agent.make_current
          stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
          expect(IntegrationServices::Services::Freddy::Advice.new(freddy_payload(query_text: 'printer issues').with_indifferent_access).call).to be_truthy
        end
      end
    end

    context 'when va_citations_for_article_summary flag is not enabled' do
      it 'calls freddy with advice_path' do
        allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(false)
        @agent.make_current
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:advice_path]}").to_return(body: {}.to_json, status: 200)
        expect(IntegrationServices::Services::Freddy::Advice.new(freddy_payload(query_text: 'printer issues').with_indifferent_access).call).to be_truthy
      end
    end

    context 'when scope is present in input_payload' do
      it 'returns the correct scope value' do
        @agent.make_current
        payload = freddy_payload(query_text: 'printer issues').with_indifferent_access
        payload[:payload] ||= {}
        payload[:payload][:channel_context] = { scope: 'GROUP' }

        advice_instance = IntegrationServices::Services::Freddy::Advice.new(payload)
        expect(advice_instance.send(:scope)).to eq('GROUP')
      end
    end
  end

  def value
    "{\"group_id\":12,\"parent_thread_id\":\"111231\",\"trace_id\":\"214fa05d\",\"query_text\":\"adobe indesign\",\"is_helpful\":false,\"excluded_ids\":[1,2,3,4,7,6,8],\"account_id\":\"2\",\"conversation_id\":\"0c48141d\"}"
  end
end
