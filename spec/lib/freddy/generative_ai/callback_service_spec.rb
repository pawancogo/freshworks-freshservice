# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::CallbackService  do
  describe '#call' do
    let(:params) do
      {
        "context": {
          "account_domain": "mock_domain",
          "user_id": "mock_id",
          "context_type": "mock_feature",
          "channel_name": "mock_channel",
          "ti": "mock_ti"
        },
        "msg": "mock_msg"
      }
    end

    context 'when call method is called for context_type with default callback implementation' do
      it 'calls PushToRts' do
        allow(Freddy::GenerativeAi::PushToRts).to receive(:new).with(params: params).once.and_return(double('PushToRts', call: nil))
        described_class.new(params: params).call
      end
    end

    context 'ResponseSuggesterHandler CallbackService Cases' do
      it 'Should call the respective handler if context_type is passed' do
        params[:context][:context_type] = "response_suggester"
        allow(Freddy::GenerativeAi::ResponseSuggesterHandler).to receive(:new).with(params: params).once.and_return(double('ResponseSuggesterHandler', call: nil))
        described_class.new(params: params).call
      end
    end

    context 'when context_type is writing_assistant' do
      it 'calls RtsTempSpecialCharHandler' do
        params[:context][:context_type] = "writing_assistant"
        allow(Freddy::GenerativeAi::RtsTempSpecialCharHandler).to receive(:new).with(params: params).once.and_return(double('RtsTempSpecialCharHandler', call: nil))
        described_class.new(params: params).call
      end
    end

    context 'when context_type is freddy_pir' do
      it 'calls RtsTempSpecialCharHandler' do
        params[:context][:context_type] = "freddy_pir"
        allow(Freddy::GenerativeAi::PostIncidentReportHandler).to receive(:new).with(params: params).once.and_return(double('PostIncidentReportHandler', call: nil))
        described_class.new(params: params).call
      end
    end

    context 'when context_type is more_info' do
      it 'calls IntentSuggesterHandler' do
        params[:context][:context_type] = "more_info"
        allow(Freddy::GenerativeAi::IntentSuggesterHandler).to receive(:new).with(params: params).once.and_return(double('IntentSuggesterHandler', call: nil))
        described_class.new(params: params).call
      end
    end

    context 'when context_type is prefilled_incident_summary' do
      it 'calls PrefilledIncidentSummaryHandler' do
        params[:context][:context_type] = "prefilled_incident_summary"
        allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new).with(params: params).once.and_return(double('PrefilledIncidentSummaryHandler', call: nil))
        described_class.new(params: params).call
      end
    end
  end
end
