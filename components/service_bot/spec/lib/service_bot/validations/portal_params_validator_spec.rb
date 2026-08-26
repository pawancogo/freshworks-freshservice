# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Validators::PortalParamsValidator, type: :unit do
  subject(:validator) { described_class.new(params) }

  let(:valid_message) do
    [{
      type: 'query',
      content: { markdown_text: 'Hello, I need help' },
      channel_message_id: 'msg-123'
    }]
  end

  let(:valid_context) { { rts_channel: 'fs_va_on_portal_54898_940005825_5ca298a3-20dd-481c-a692-685a04526f6d' } }

  describe '#valid?' do
    context 'with valid message and context' do
      let(:params) { { message: valid_message, context: valid_context } }

      it 'returns true' do
        expect(validator.valid?).to be true
      end
    end

    context 'when message is missing' do
      let(:params) { { context: valid_context } }

      it 'adds error on message presence' do
        expect(validator.valid?).to be false
        expect(validator.errors[:message]).to include("It should not be blank as this is a mandatory field")
      end
    end

    context 'when context is missing' do
      let(:params) { { message: valid_message } }

      it 'adds error on context presence' do
        expect(validator.valid?).to be false
        expect(validator.errors[:context]).to include("It should not be blank as this is a mandatory field")
      end
    end

    context 'when message is not an array' do
      let(:params) { { message: 'not-an-array', context: valid_context } }

      it 'adds error on message type' do
        expect(validator.valid?).to be false
        expect(validator.errors[:message]).to include('must be a non-empty array')
      end
    end

    context 'when message is an empty array' do
      let(:params) { { message: [], context: valid_context } }

      it 'adds error for empty message array' do
        expect(validator.valid?).to be false
        expect(validator.errors[:message]).to include('must be a non-empty array')
      end
    end

    context 'when first message is not a hash' do
      let(:params) do
        {
          message: ['this-is-a-string-not-a-hash'],
          context: valid_context
        }
      end

      it 'adds error for invalid first message format' do
        expect(validator.valid?).to be false
        expect(validator.errors[:message]).to include('first element must be a hash')
      end
    end

    context 'when channel_message_id is missing' do
      let(:params) do
        {
          message: [{ type: 'query', content: { markdown_text: 'hi' } }],
          context: valid_context
        }
      end

      it 'adds error for missing channel_message_id' do
        expect(validator.valid?).to be false
        expect(validator.errors[:channel_message_id]).to include('must be present')
      end
    end

    context 'when markdown_text is missing' do
      let(:params) do
        {
          message: [{ type: 'query', channel_message_id: 'msg-001', content: {} }],
          context: valid_context
        }
      end

      it 'adds error for missing markdown_text' do
        expect(validator.valid?).to be false
        expect(validator.errors[:markdown_text]).to include('must be present')
      end
    end

    context 'when rts_channel is missing in context' do
      let(:params) do
        { message: valid_message, context: {} }
      end

      it 'adds error for missing rts_channel' do
        expect(validator.valid?).to be false
        expect(validator.errors[:rts_channel]).to include('must be present')
      end
    end
  end
  context 'when rts_channel has invalid format' do
    let(:params) do
      { message: valid_message, context: { rts_channel: 'invalid_channel' } }
    end

    it 'adds error for invalid rts_channel format' do
      expect(validator.valid?).to be false
      expect(validator.errors[:rts_channel]).to include("Invalid RTS channel format")
    end
  end

  context 'when rts_channel has wrong prefix' do
    let(:params) do
      { message: valid_message, context: { rts_channel: 'wrong_prefix_123_456_uuid' } }
    end

    it 'adds error for invalid rts_channel format' do
      expect(validator.valid?).to be false
      expect(validator.errors[:rts_channel]).to include("Invalid RTS channel format")
    end
  end

  describe '#preview_params_are_valid' do
    context 'when preview is true and both bot_id and bot_version_id are present' do
      let(:params) do
        {
          message: valid_message,
          context: valid_context,
          preview: true,
          bot_id: 261472,
          bot_version_id: 272276
        }
      end

      it 'is valid' do
        expect(validator.valid?).to be true
        expect(validator.errors[:bot_id]).to be_empty
        expect(validator.errors[:bot_version_id]).to be_empty
      end
    end

    context 'when preview is true and bot_id is missing' do
      let(:params) do
        {
          message: valid_message,
          context: valid_context,
          preview: true,
          bot_version_id: 272276
        }
      end

      it 'adds error on bot_id' do
        expect(validator.valid?).to be false
        expect(validator.errors[:bot_id]).to include(described_class::MUST_BE_PRESENT)
      end
    end

    context 'when preview is true and bot_version_id is missing' do
      let(:params) do
        {
          message: valid_message,
          context: valid_context,
          preview: true,
          bot_id: 261472
        }
      end

      it 'adds error on bot_version_id' do
        expect(validator.valid?).to be false
        expect(validator.errors[:bot_version_id]).to include(described_class::MUST_BE_PRESENT)
      end
    end

    context 'when preview is false and bot_id/bot_version_id are missing' do
      let(:params) do
        {
          message: valid_message,
          context: valid_context,
          preview: false
        }
      end

      it 'does not add preview-related errors' do
        validator.valid?
        expect(validator.errors[:bot_id]).to be_empty
        expect(validator.errors[:bot_version_id]).to be_empty
      end
    end

    context 'when preview is absent and bot_id/bot_version_id are missing' do
      let(:params) { { message: valid_message, context: valid_context } }

      it 'does not add preview-related errors' do
        validator.valid?
        expect(validator.errors[:bot_id]).to be_empty
        expect(validator.errors[:bot_version_id]).to be_empty
      end
    end

    context 'when preview is true with workflow params' do
      let(:params) do
        {
          message: valid_message,
          context: valid_context,
          preview: true,
          bot_id: 261472,
          bot_version_id: 272276,
          workflow_id: 142087,
          workflow_version: 1
        }
      end

      it 'accepts workflow params without requiring them' do
        expect(validator.valid?).to be true
      end
    end
  end
end
