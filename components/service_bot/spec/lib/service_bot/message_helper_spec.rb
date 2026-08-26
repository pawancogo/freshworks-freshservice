# frozen_string_literal: true

require 'spec_helper'

class MessageHelperHarness
  include ServiceBot::MessageHelper

  attr_accessor :params

  def initialize(raw_params)
    @params = raw_params.with_indifferent_access
  end

  def process_req
    process_request(@params)
  end
end

RSpec.describe ServiceBot::MessageHelper, type: :helper do
  include ServiceBot::MessageHelper

  describe '#process_request' do
    let(:account) { Account.current }
    let(:user) { @agent }

    let(:base_channel_params) do
      {
        'event' => 'MESSAGE_RECEIVED',
        'channelType' => 'MS_TEAMS',
        'client' => { 'channelId' => 'ch-1', 'channel_unique_id' => 'tenant-ws' },
        'appUser' => { 'profile' => { 'profileUniqueId' => user.email } },
        'message' => { 'content' => { 'type' => 'TEXT', 'text' => 'hello bot' } }
      }
    end

    before do
      account.make_current
      user.make_current
    end

    context 'when message is INTERACTIVE and not a Freddy UI action (lines 11–12)' do
      let(:interactive_params) do
        base_channel_params.deep_merge(
          'message' => {
            'content' => {
              'type' => ServiceBot::Constants::INTERACTIVE_CONTENT_TYPE,
              'payLoad' => { 'action' => 'some_action' }
            }
          }
        )
      end

      it 'enqueues InlineResponder (process_interactive_message)' do
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::InlineResponder, kind_of(Hash))
        MessageHelperHarness.new(interactive_params).process_req
      end
    end

    context 'when AI agent is deployed at account level and message is plain TEXT (lines 14–15, 33–44)' do
      before do
        builder = instance_double(IntegrationServices::Services::A3::AdvicePayloadBuilder, build: '{}')
        allow(IntegrationServices::Services::A3::AdvicePayloadBuilder).to receive(:new).and_return(builder)
      end

      it 'delegates to A3 Advice with payload from AdvicePayloadBuilder' do
        harness = MessageHelperHarness.new(base_channel_params)
        allow(harness).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
        advice = instance_double(IntegrationServices::Services::A3::Advice, call: nil)
        expect(IntegrationServices::Services::A3::Advice).to receive(:new).with(payload: '{}').and_return(advice)
        harness.process_req
      end

      it 'builds A3 payload via AdvicePayloadBuilder including product_ticket_id (lines 33-37, 47)' do
        harness = MessageHelperHarness.new(base_channel_params)
        allow(harness).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
        built_json = '{"built":true}'
        builder = instance_double(IntegrationServices::Services::A3::AdvicePayloadBuilder, build: built_json)
        expect(IntegrationServices::Services::A3::AdvicePayloadBuilder).to receive(:new).with(
          hash_including(
            params: kind_of(Hash),
            channel_context: hash_including(
              event_type: :message_received,
              scope: 'DM',
              channel_type: 'MS_TEAMS',
              channel_id: 'ch-1',
              user_email: user.email
            ),
            is_parent_message: false,
            query_text: 'hello bot',
            product_ticket_id: "#{account.id}_#{user.id}"
          )
        ).and_return(builder)
        advice = instance_double(IntegrationServices::Services::A3::Advice, call: nil)
        allow(IntegrationServices::Services::A3::Advice).to receive(:new).with(payload: built_json).and_return(advice)
        harness.process_req
      end

      it 'includes product_ticket_id from Account and User current (line 47)' do
        harness = MessageHelperHarness.new(base_channel_params)
        allow(harness).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
        expect(harness.send(:product_ticket_id)).to eq("#{account.id}_#{user.id}")
      end
    end

    context 'when AI agent is not deployed at account level (line 17)' do
      it 'asks Freddy for advice and does not call A3 Advice' do
        harness = MessageHelperHarness.new(base_channel_params)
        allow(harness).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(false)
        allow(harness).to receive(:payload).and_return({ stubbed: true })
        expect(IntegrationServices::Services::A3::Advice).not_to receive(:new)
        freddy = instance_double(IntegrationServices::Services::Freddy::Advice, call: nil)
        expect(IntegrationServices::Services::Freddy::Advice).to receive(:new).with(
          payload: { stubbed: true },
          params: harness.params
        ).and_return(freddy)
        harness.process_req
      end
    end
  end

  describe '#workspace_id' do
    context 'when data_source is nil' do
      it 'returns nil' do
        expect(workspace_id(nil)).to be_nil
      end
    end

    context 'when data_source is false' do
      it 'returns nil' do
        expect(workspace_id(false)).to be_nil
      end
    end

    context 'when data_source has client.channel_unique_id' do
      it 'returns the channel_unique_id from client' do
        data_source = {
          'client' => {
            'channel_unique_id' => 'T01E2HECPHA'
          }
        }
        expect(workspace_id(data_source)).to eq('T01E2HECPHA')
      end

      it 'returns the channel_unique_id even when other keys are present' do
        data_source = {
          'client' => {
            'channel_unique_id' => 'T01E2HECPHA'
          },
          :workspace_id => 'W12345',
          'channel_context' => {
            'channel_unique_id' => 'T99999'
          }
        }
        expect(workspace_id(data_source)).to eq('T01E2HECPHA')
      end
    end

    context 'when data_source has workspace_id symbol key' do
      it 'returns the workspace_id' do
        data_source = {
          workspace_id: 'W12345'
        }
        expect(workspace_id(data_source)).to eq('W12345')
      end

      it 'returns workspace_id when client.channel_unique_id is not present' do
        data_source = {
          'client' => {},
          workspace_id: 'W12345',
          'channel_context' => {
            'channel_unique_id' => 'T99999'
          }
        }
        expect(workspace_id(data_source)).to eq('W12345')
      end

      it 'returns workspace_id when channel_context.channel_unique_id is also present' do
        data_source = {
          workspace_id: 'W12345',
          'channel_context' => {
            'channel_unique_id' => 'T99999'
          }
        }
        expect(workspace_id(data_source)).to eq('W12345')
      end
    end

    context 'when data_source has channel_context.channel_unique_id' do
      it 'returns the channel_unique_id from channel_context' do
        data_source = {
          'channel_context' => {
            'channel_unique_id' => 'T99999'
          }
        }
        expect(workspace_id(data_source)).to eq('T99999')
      end

      it 'returns channel_context.channel_unique_id when other keys are not present' do
        data_source = {
          'client' => {},
          'channel_context' => {
            'channel_unique_id' => 'T99999'
          }
        }
        expect(workspace_id(data_source)).to eq('T99999')
      end
    end

    context 'when data_source has none of the expected keys' do
      it 'returns nil for empty hash' do
        expect(workspace_id({})).to be_nil
      end

      it 'returns nil when keys exist but values are nil' do
        data_source = {
          'client' => {
            'channel_unique_id' => nil
          },
          workspace_id: nil,
          'channel_context' => {
            'channel_unique_id' => nil
          }
        }
        expect(workspace_id(data_source)).to be_nil
      end

      it 'returns nil when keys do not match expected structure' do
        data_source = {
          'client' => {
            'other_key' => 'value'
          },
          'channel_context' => {
            'other_key' => 'value'
          }
        }
        expect(workspace_id(data_source)).to be_nil
      end
    end

    context 'precedence order' do
      it 'prefers client.channel_unique_id over workspace_id' do
        data_source = {
          'client' => {
            'channel_unique_id' => 'T01E2HECPHA'
          },
          workspace_id: 'W12345'
        }
        expect(workspace_id(data_source)).to eq('T01E2HECPHA')
      end

      it 'prefers workspace_id over channel_context.channel_unique_id' do
        data_source = {
          workspace_id: 'W12345',
          'channel_context' => {
            'channel_unique_id' => 'T99999'
          }
        }
        expect(workspace_id(data_source)).to eq('W12345')
      end

      it 'uses all three keys in correct precedence' do
        data_source = {
          'client' => {
            'channel_unique_id' => 'T01E2HECPHA'
          },
          workspace_id: 'W12345',
          'channel_context' => {
            'channel_unique_id' => 'T99999'
          }
        }
        expect(workspace_id(data_source)).to eq('T01E2HECPHA')
      end
    end

    context 'with string keys' do
      it 'works with stringified workspace_id key' do
        data_source = {
          'workspace_id' => 'W12345'
        }
        expect(workspace_id(data_source)).to be_nil # because it expects symbol key :workspace_id
      end
    end

    context 'edge cases' do
      it 'handles deep nesting correctly' do
        data_source = {
          'client' => {
            'nested' => {
              'channel_unique_id' => 'should_not_be_found'
            }
          }
        }
        expect(workspace_id(data_source)).to be_nil
      end

      it 'handles empty strings as values' do
        data_source = {
          'client' => {
            'channel_unique_id' => ''
          },
          workspace_id: '',
          'channel_context' => {
            'channel_unique_id' => ''
          }
        }
        expect(workspace_id(data_source)).to eq('')
      end

      it 'handles numeric values' do
        data_source = {
          workspace_id: 12345
        }
        expect(workspace_id(data_source)).to eq(12345)
      end

      it 'returns first falsy value that matches (empty string)' do
        data_source = {
          'client' => {
            'channel_unique_id' => ''
          }
        }
        expect(workspace_id(data_source)).to eq('')
      end
    end

    context 'with ActiveSupport::HashWithIndifferentAccess' do
      it 'works with indifferent access hash' do
        data_source = {
          'client' => {
            'channel_unique_id' => 'T01E2HECPHA'
          }
        }.with_indifferent_access
        expect(workspace_id(data_source)).to eq('T01E2HECPHA')
      end

      it 'works with symbol workspace_id in indifferent access hash' do
        data_source = {
          workspace_id: 'W12345'
        }.with_indifferent_access
        expect(workspace_id(data_source)).to eq('W12345')
      end
    end
  end
end
