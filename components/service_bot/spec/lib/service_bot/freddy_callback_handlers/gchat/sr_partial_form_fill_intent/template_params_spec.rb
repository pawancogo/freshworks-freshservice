# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::TemplateParams, type: :controller do
  include Catalog::ItemHelper

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def base_params(options = {})
    {
      conversation_id: 'conv-789',
      message_id: 'msg-trace-3',
      query_text: 'printer issue',
      channel_context: {
        scope: options[:scope] || 'DM',
        channel_type: 'GCHAT',
        user_email: @agent.email,
        account_id: Account.current.id,
        group_id: options[:group_id],
        channel_unique_id: 'gchat-ws',
        channel_message_id: 'msg-3',
        channel_thread_id: options[:channel_thread_id],
        dm_thread_id: options[:dm_thread_id],
        external_group_id: options[:external_group_id],
        ext_channel_id: options[:ext_channel_id]
      },
      responses: [
        {
          intent_type: options[:intent_type] || 'create_service_request_partial_form',
          nlu_intent: 'service_items',
          intent_meta: {
            service_item_id: options[:service_item_id] || 1,
            status: options[:status],
            fields: options[:fields] || [
              { 'name' => 'cf_name', 'value' => 'test_value' }
            ]
          }
        }
      ]
    }.with_indifferent_access
  end

  let(:item) do
    category = create_service_category
    create_service_item(category.id)
  end

  let(:validator_double) do
    double('Validator',
           valid_fields: [{ 'name' => 'cf_name', 'value' => 'test_value' }],
           item_fields_map: {})
  end

  before do
    allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).and_return(validator_double)
    allow_any_instance_of(described_class).to receive(:item).and_return(item)
    allow_any_instance_of(described_class).to receive(:complex_form?).and_return(false)
    allow_any_instance_of(described_class).to receive(:complex_form_intent?).and_return(false)
    allow_any_instance_of(described_class).to receive(:button_label).and_return('Place Request')
    allow_any_instance_of(described_class).to receive(:display_message).and_return('Please fill in the form')
    allow_any_instance_of(described_class).to receive(:freddy_feedback).and_call_original
  end

  describe '#initialize' do
    it 'stores params and account' do
      tp = described_class.new(params: base_params)
      expect(tp.instance_variable_get(:@params)).not_to be_nil
      expect(tp.instance_variable_get(:@account)).to eq(Account.current)
    end
  end

  describe '#call' do
    it 'returns template_params hash' do
      tp = described_class.new(params: base_params)
      result = tp.call
      expect(result).to be_a(HashWithIndifferentAccess)
      expect(result).to include(:item_name, :display_id, :field_value_map, :item_url, :complex, :button_label)
    end

    it 'includes conversation_id and message_id' do
      tp = described_class.new(params: base_params)
      result = tp.call
      expect(result[:conversation_id]).to eq('conv-789')
      expect(result[:message_id]).to eq('msg-trace-3')
    end

    it 'includes scope' do
      tp = described_class.new(params: base_params(scope: 'DM'))
      result = tp.call
      expect(result[:scope]).to eq('DM')
    end

    it 'includes group_id from channel_context' do
      tp = described_class.new(params: base_params(scope: 'GROUP', group_id: 'grp-42'))
      result = tp.call
      expect(result[:group_id]).to eq('grp-42')
    end
  end

  describe '#field_value_map (private)' do
    it 'maps field names to values from valid_fields' do
      tp = described_class.new(params: base_params)
      result = tp.send(:field_value_map)
      expect(result).to eq({ 'cf_name' => 'test_value' })
    end
  end

  describe '#parent_thread_id (private)' do
    it 'returns channel_thread_id when present' do
      tp = described_class.new(params: base_params(channel_thread_id: 'thread-1'))
      expect(tp.send(:parent_thread_id)).to eq('thread-1')
    end

    it 'falls back to channel_message_id when channel_thread_id is nil' do
      tp = described_class.new(params: base_params(channel_thread_id: nil))
      expect(tp.send(:parent_thread_id)).to eq('msg-3')
    end

    it 'falls back to dm_thread_id as last resort' do
      p = base_params(channel_thread_id: nil, dm_thread_id: 'dm-thread-5')
      p[:channel_context][:channel_message_id] = nil
      tp = described_class.new(params: p)
      expect(tp.send(:parent_thread_id)).to eq('dm-thread-5')
    end
  end

  describe '#ext_channel_id (private)' do
    it 'returns external_group_id when present' do
      tp = described_class.new(params: base_params(external_group_id: 'ext-grp-99'))
      expect(tp.send(:ext_channel_id)).to eq('ext-grp-99')
    end

    it 'falls back to ext_channel_id when external_group_id is nil' do
      tp = described_class.new(params: base_params(ext_channel_id: 'ext-ch-77'))
      expect(tp.send(:ext_channel_id)).to eq('ext-ch-77')
    end
  end

  describe '#item_url (private)' do
    it 'appends trace_id and conversation_id to catalog_item_url' do
      tp = described_class.new(params: base_params)
      result = tp.send(:item_url)
      expect(result).to include('trace_id=msg-trace-3')
      expect(result).to include('conversation_id=conv-789')
    end
  end

  describe '#freddy_feedback (private)' do
    it 'returns :browse_service_catalog_clicked when complex_form_intent?' do
      allow_any_instance_of(described_class).to receive(:complex_form_intent?).and_return(true)
      tp = described_class.new(params: base_params)
      expect(tp.send(:freddy_feedback)).to eq(:browse_service_catalog_clicked)
    end

    it 'returns :place_request_partial_form when not complex_form_intent?' do
      allow_any_instance_of(described_class).to receive(:complex_form_intent?).and_return(false)
      tp = described_class.new(params: base_params)
      expect(tp.send(:freddy_feedback)).to eq(:place_request_partial_form)
    end
  end
end
