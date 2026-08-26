# frozen_string_literal: true

require 'spec_helper'
require_relative '../portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyApprovals, type: :unit do
  include PortalIntentParamsHelper
  include TicketHelper
  include Itil::ApprovalHelper

  before(:each) do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end


  describe '#template_name' do
    context 'when approvals are present' do
      it 'returns :approvals_list' do
        intent_instance = described_class.new(params: show_my_approvals_params)
        allow(intent_instance).to receive(:approvals).and_return([double('approval')])
        expect(intent_instance.send(:template_name)).to eq(:approvals_list)
      end
    end

    context 'when no approvals are present' do
      it 'returns :simple_message' do
        intent_instance = described_class.new(params: show_my_approvals_params)
        allow(intent_instance).to receive(:approvals).and_return([])
        expect(intent_instance.send(:template_name)).to eq(:simple_message)
      end
    end
  end

  describe '#template_params' do
    context 'when approvals are present' do
      it 'returns approvals and message' do
        intent_instance = described_class.new(params: show_my_approvals_params)
        mock_approvals = [double('approval')]
        allow(intent_instance).to receive(:approvals).and_return(mock_approvals)
        template_params = intent_instance.send(:template_params)
        expect(template_params).to have_key(:message)
        expect(template_params).to have_key(:approvals)
        expect(template_params[:approvals]).to eq(mock_approvals)
      end
    end

    context 'when no approvals are present' do
      it 'returns caught up message' do
        intent_instance = described_class.new(params: show_my_approvals_params)
        allow(intent_instance).to receive(:approvals).and_return([])
        template_params = intent_instance.send(:template_params)
        expect(template_params).to have_key(:message)
      end
    end
  end

  describe '#mime_type' do
    it 'returns card/approvals if approvals is present' do
      intent_instance = described_class.new(params: show_my_approvals_params)
      allow(intent_instance).to receive(:approvals).and_return([double('approval')])
      expect(intent_instance.send(:mime_type)).to eq('card/approvals')
    end
    it 'returns text/md if approvals is blank' do
      intent_instance = described_class.new(params: show_my_approvals_params)
      allow(intent_instance).to receive(:approvals).and_return([])
      expect(intent_instance.send(:mime_type)).to eq('text/md')
    end
  end
end
