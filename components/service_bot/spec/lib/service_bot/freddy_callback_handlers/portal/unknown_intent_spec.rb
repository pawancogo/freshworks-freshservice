# frozen_string_literal: true

require 'spec_helper'
require_relative 'portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent, type: :unit do
  include PortalIntentParamsHelper

  describe '#template_name' do
    it 'returns :simple_message' do
      intent_instance = described_class.new(params: unknown_params)
      expect(intent_instance.send(:template_name)).to eq(:simple_message)
    end
  end

  describe '#template_params' do
    context 'when policy violation occurs' do
      let(:intent_instance) { described_class.new(params: policy_violation_params) }

      it 'returns policy violation message' do
        allow(intent_instance).to receive(:policy_violation_message).and_return('Policy violation')
        template_params = intent_instance.send(:template_params)
        expect(template_params[:message]).to eq('Policy violation')
      end
    end

    context 'when follow up is required' do
      let(:intent_instance) { described_class.new(params: followup_params) }

      it 'returns message text' do
        template_params = intent_instance.send(:template_params)
        expect(template_params[:message]).to eq('Please provide more details.')
      end
    end

    context 'when params message is present' do
      let(:intent_instance) { described_class.new(params: params_with_message('Custom message')) }

      it 'returns params message' do
        template_params = intent_instance.send(:template_params)
        expect(template_params[:message]).to eq('Custom message')
      end
    end

    context 'when attachment is not supported' do
      let(:intent_instance) { described_class.new(params: attachment_not_supported_params) }

      it 'returns attachment error message' do
        allow(I18n).to receive(:t).with('answer_bot.templates.attachment_found_error_message').and_return('Attachment error')
        template_params = intent_instance.send(:template_params)
        expect(template_params[:message]).to eq('Attachment error')
      end
    end

    context 'when default case' do
      let(:intent_instance) { described_class.new(params: unknown_params) }

      it 'returns raise ticket message' do
        allow(I18n).to receive(:t).with('answer_bot.templates.raise_a_ticket_message').and_return('Raise a ticket')
        template_params = intent_instance.send(:template_params)

        expect(template_params[:message]).to eq('Raise a ticket')
        expect(template_params[:raise_a_ticket]).to be true
      end
    end
  end
end
