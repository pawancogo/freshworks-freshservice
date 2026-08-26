# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::LoadingIntent, type: :unit do
  subject { described_class.new(params: { metadata: { channel_context: { rts_channel: 'test', request_id: 'test' } } }) }

  describe 'template_name' do
    it 'returns :simple_message' do
      expect(subject.send(:template_name)).to eq(:simple_message)
    end
  end

  describe 'template_params' do
    it 'returns translated wait message' do
      expected_translation = I18n.t('integrations.service_bot.portal.wait_a_moment')
      expect(subject.send(:template_params)).to eq({ message: expected_translation })
    end
  end

  describe 'mime_type' do
    it 'returns text/loading' do
      expect(subject.send(:mime_type)).to eq('text/loading')
    end
  end

  describe 'annotations' do
    it 'returns empty array' do
      expect(subject.send(:annotations)).to eq([])
    end
  end
end
