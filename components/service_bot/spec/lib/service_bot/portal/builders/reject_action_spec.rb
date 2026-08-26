# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Builders::RejectAction, type: :unit do
  subject(:action_builder) { described_class.new(params: params, item: item) }

  def create_approval_mock(id:, title:, status:)
    {
      id: id,
      approvable: {
        subject: "#{title} Subject",
        class: 'ApprovalType',
        display_id: "DISP-#{id}",
        human_display_id: "HUMAN-#{id}"
      },
      delegatee_id: nil,
      public_url: "http://example.com/#{id}",
      auth_url: "http://auth.com/#{id}",
      approval_status_hash: status,
      created_at: Time.current
    }.with_indifferent_access
  end

  let(:params) { { conversation_id: 'conv_123' }.with_indifferent_access }
  let(:item) { create_approval_mock(id: 'app-1', title: 'Approval 1', status: 'pending') }

  describe '#build' do
    let(:result) { action_builder.build }

    it 'returns the correct id' do
      expect(result[:id]).to eq('FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT')
    end

    it 'returns the correct text from I18n' do
      allow(I18n).to receive(:t).with('integrations.portal_template.approval_reject').and_return('Reject')
      expect(result[:text]).to eq('Reject')
    end

    it 'returns the correct type' do
      expect(result[:type]).to eq('button')
    end

    context 'when item is not provided' do
      it 'returns data hash with conversation_id and nil parent_identifier' do
        expect(result[:data]).to eq({ "conversation_id" => 'conv_123', "parent_identifier" => 'app-1', "id" => 'app-1', "title" => nil })
      end
    end

    context 'when item is provided with id' do
      let(:item) { { id: 'approval_456' } }

      it 'returns data hash with conversation_id and parent_identifier' do
        expect(result[:data]).to eq({ "conversation_id" => 'conv_123', "parent_identifier" => 'approval_456', "id" => 'approval_456', "title" => nil })
      end
    end

    context 'when item is provided without id' do
      let(:item) { { other_field: 'value' } }

      it 'returns data hash with conversation_id and nil parent_identifier' do
        expect(result[:data]).to eq({ "conversation_id" => 'conv_123', "parent_identifier" => nil, "id" => nil, "title" => nil })
      end
    end

    context 'when item is a non-hash object' do
      let(:item) { 'invalid_item' }

      it 'returns data hash with conversation_id and nil parent_identifier' do
        expect(result[:data]).to eq({ "conversation_id" => 'conv_123', "parent_identifier" => nil, "id" => nil, "title" => nil })
      end
    end
  end
end
