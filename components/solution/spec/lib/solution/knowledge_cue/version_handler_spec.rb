# frozen_string_literal: true

require 'spec_helper'
require_relative 'kbase_insight_helper'
RSpec.describe Solution::KnowledgeCue::VersionHandler do
  include KbaseInsightHelper
  describe '#call' do
    let(:account) { instance_double(Account) }
    let(:params) { { body: 'data' } }
    let(:handler) { described_class.new(params: params) }
    let(:v1_handler_instance) { double(Solution::KnowledgeCue::KbaseInsightsV1Handler, call: :v1_result) }
    let(:v2_handler_instance) { double(Solution::KnowledgeCue::KbaseInsightsV2Handler, call: :v2_result) }
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Solution::KnowledgeCue::KbaseInsightsV1Handler).to receive(:new).and_return( v1_handler_instance )
      allow(Solution::KnowledgeCue::KbaseInsightsV2Handler).to receive(:new).and_return( v2_handler_instance )
    end
    context 'when kbase_insights_temp_flag_enabled? is true' do
      before { allow(account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true) }
      context 'and Account supports V2 insights' do
        before do
          allow(account).to receive(:kbase_insights_v2?).and_return(true)
        end
        it 'calls the v2 handler' do
          expect(Solution::KnowledgeCue::KbaseInsightsV2Handler).to receive(:new).and_return( v2_handler_instance)
          expect(handler.call).to eq(:v2_result)
        end
      end
      context 'and kbase_insights_v2?? is false and legacy_kb_insights? is true' do
        before do
          allow(account).to receive(:kbase_insights_v2?).and_return(false)
          allow(account).to receive(:legacy_kb_insights?).and_return(true)
        end
        it 'calls the v1 handler' do
          expect(Solution::KnowledgeCue::KbaseInsightsV1Handler).to receive(:new).and_return( v1_handler_instance)
          expect(handler.call).to eq(:v1_result)
        end
      end
      context 'and both kbase_insights_v2? and legacy_kb_insights? are false ' do
        before do
          allow(account).to receive(:kbase_insights_v2?).and_return(false)
          allow(account).to receive(:legacy_kb_insights?).and_return(false)
        end
        it 'raises StandardError when api_version is blank' do
          expect { handler.call }.to raise_error(StandardError)
        end
      end
    end
    context 'when kbase_insights_temp_flag_enabled? is false' do
      before { allow(account).to receive(:kbase_insights_temp_flag_enabled?).and_return(false) }

      context 'and freddy_insights_enabled_without_legacy_kb? is true' do
        before do
          allow(account).to receive(:freddy_insights_enabled?).and_return(true)
          allow(account).to receive(:legacy_kb_insights?).and_return(false)
        end

        it 'calls the v2 handler' do
          expect(Solution::KnowledgeCue::KbaseInsightsV2Handler).to receive(:new).with(params: params)
          expect(handler.call).to eq(:v2_result)
        end
      end

      context 'and freddy_insights_enabled_without_legacy_kb? is false' do
        before do
          allow(account).to receive(:freddy_insights_enabled?).and_return(false)
          allow(account).to receive(:legacy_kb_insights?).and_return(true)
        end

        it 'calls the v1 handler' do
          expect(Solution::KnowledgeCue::KbaseInsightsV1Handler).to receive(:new).with(params: params)
          expect(handler.call).to eq(:v1_result)
        end
      end
    end
  end
end
