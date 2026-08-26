# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Freddy::Instrumentation::KbInsightsHandler, type: :helper do
  context 'when kb_insight is not enabled' do
    it 'returns early when event_type is not in EVENT_DATA_MAP' do
      expect(VirtualAgent::Metrics).not_to receive(:new)
      expect(Copilot::Metrics).not_to receive(:new)
      result = Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :invalid_event}).call
      expect(result).to be_nil
    end
  end

  it 'sends metrics via both VirtualAgent::Metrics and Copilot::Metrics for page_opened' do
    virtual_agent_metrics_double = instance_double(VirtualAgent::Metrics)
    copilot_metrics_double = instance_double(Copilot::Metrics)

    expect(VirtualAgent::Metrics).to receive(:new).with(
      type: :kb_insights,
      params: { event_type: :page_opened },
      event_type: :page_opened,
      source: :freshservice
    ).and_return(virtual_agent_metrics_double)
    expect(virtual_agent_metrics_double).to receive(:call)

    expect(Copilot::Metrics).to receive(:new).with(
      type: :kb_insights,
      params: { event_type: :page_opened },
      event_type: :page_opened,
      source: :freshservice
    ).and_return(copilot_metrics_double)
    expect(copilot_metrics_double).to receive(:call)

    Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :page_opened}).call
  end

  it 'sends metrics via both VirtualAgent::Metrics and Copilot::Metrics for cue_opened' do
    cue_id = Faker::Number.number(digits: 5)
    virtual_agent_metrics_double = instance_double(VirtualAgent::Metrics)
    copilot_metrics_double = instance_double(Copilot::Metrics)

    expect(VirtualAgent::Metrics).to receive(:new).with(
      type: :kb_insights,
      params: { cue_id: cue_id, event_type: :cue_opened },
      event_type: :cue_opened,
      source: :freshservice
    ).and_return(virtual_agent_metrics_double)
    expect(virtual_agent_metrics_double).to receive(:call)

    expect(Copilot::Metrics).to receive(:new).with(
      type: :kb_insights,
      params: { cue_id: cue_id, event_type: :cue_opened },
      event_type: :cue_opened,
      source: :freshservice
    ).and_return(copilot_metrics_double)
    expect(copilot_metrics_double).to receive(:call)

    Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :cue_opened, cue_id: cue_id}).call
  end

  it "should log cue_assigned metric to log file" do
    cue_id = Faker::Number.number(digits: 5)
    virtual_agent_metrics_double = instance_double(VirtualAgent::Metrics)
    expect(VirtualAgent::Metrics).to receive(:new).with(
      type: :kb_insights,
      params: { cue_id: cue_id, event_type: :cue_assigned },
      event_type: :cue_assigned,
      source: :freshservice
    ).and_return(virtual_agent_metrics_double)
    expect(virtual_agent_metrics_double).to receive(:call)
    Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :cue_assigned, cue_id: cue_id}).call
  end

  context 'when mee_log_metrics_to_copilot_log is enabled' do
    before do
      Account.current.enable_mee_log_metrics_to_copilot_log!
    end

    after do
      Account.current.clear_mee_log_metrics_to_copilot_log!
    end

    it 'sends metrics via both VirtualAgent::Metrics and Copilot::Metrics for page_opened' do
      virtual_agent_metrics_double = instance_double(VirtualAgent::Metrics)
      copilot_metrics_double = instance_double(Copilot::Metrics)

      expect(VirtualAgent::Metrics).to receive(:new).with(
        type: :kb_insights,
        params: { event_type: :page_opened },
        event_type: :page_opened,
        source: :freshservice
      ).and_return(virtual_agent_metrics_double)
      expect(virtual_agent_metrics_double).to receive(:call)

      expect(Copilot::Metrics).to receive(:new).with(
        type: :kb_insights,
        params: { event_type: :page_opened },
        event_type: :page_opened,
        source: :freshservice
      ).and_return(copilot_metrics_double)
      expect(copilot_metrics_double).to receive(:call)

      Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :page_opened}).call
    end

    it 'sends metrics via both VirtualAgent::Metrics and Copilot::Metrics for cue_opened' do
      cue_id = 12345
      virtual_agent_metrics_double = instance_double(VirtualAgent::Metrics)
      copilot_metrics_double = instance_double(Copilot::Metrics)

      expect(VirtualAgent::Metrics).to receive(:new).with(
        type: :kb_insights,
        params: { cue_id: cue_id, event_type: :cue_opened },
        event_type: :cue_opened,
        source: :freshservice
      ).and_return(virtual_agent_metrics_double)
      expect(virtual_agent_metrics_double).to receive(:call)

      expect(Copilot::Metrics).to receive(:new).with(
        type: :kb_insights,
        params: { cue_id: cue_id, event_type: :cue_opened },
        event_type: :cue_opened,
        source: :freshservice
      ).and_return(copilot_metrics_double)
      expect(copilot_metrics_double).to receive(:call)

      Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :cue_opened, cue_id: cue_id}).call
    end
  end

  context 'when mee_log_metrics_to_copilot_log is disabled' do
    before do
      Account.current.clear_mee_log_metrics_to_copilot_log!
    end

    it 'sends metrics via both VirtualAgent::Metrics and Copilot::Metrics for page_opened' do
      virtual_agent_metrics_double = instance_double(VirtualAgent::Metrics)
      copilot_metrics_double = instance_double(Copilot::Metrics)

      expect(VirtualAgent::Metrics).to receive(:new).with(
        type: :kb_insights,
        params: { event_type: :page_opened },
        event_type: :page_opened,
        source: :freshservice
      ).and_return(virtual_agent_metrics_double)
      expect(virtual_agent_metrics_double).to receive(:call)

      expect(Copilot::Metrics).to receive(:new).with(
        type: :kb_insights,
        params: { event_type: :page_opened },
        event_type: :page_opened,
        source: :freshservice
      ).and_return(copilot_metrics_double)
      expect(copilot_metrics_double).to receive(:call)

      Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :page_opened}).call
    end

    it 'sends metrics via both VirtualAgent::Metrics and Copilot::Metrics for cue_opened' do
      cue_id = 67890
      virtual_agent_metrics_double = instance_double(VirtualAgent::Metrics)
      copilot_metrics_double = instance_double(Copilot::Metrics)

      expect(VirtualAgent::Metrics).to receive(:new).with(
        type: :kb_insights,
        params: { cue_id: cue_id, event_type: :cue_opened },
        event_type: :cue_opened,
        source: :freshservice
      ).and_return(virtual_agent_metrics_double)
      expect(virtual_agent_metrics_double).to receive(:call)

      expect(Copilot::Metrics).to receive(:new).with(
        type: :kb_insights,
        params: { cue_id: cue_id, event_type: :cue_opened },
        event_type: :cue_opened,
        source: :freshservice
      ).and_return(copilot_metrics_double)
      expect(copilot_metrics_double).to receive(:call)

      Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :cue_opened, cue_id: cue_id}).call
    end
  end

  context 'central analytics' do
    let(:workspace) { double('Workspace', display_id: 2) }
    let(:workspaces) { double('Workspaces', find_by: workspace) }
    let(:account) { double('Account', workspaces: workspaces) }
    let(:agent) { double('Agent', account: account) }
    let(:user) { double('User', id: 1, copilot_abilities_role?: true, agent: agent) }
    let(:cue_id) { 12345 }

    before do
      allow(User).to receive(:current).and_return(user)
    end

    described_class::CENTRAL_EVENTS.each do |event_type|
      context "when event_type is #{event_type}" do
        it 'sends central analytics with correct model properties' do
          params = { event_type: event_type.to_sym }
          params[:cue_id] = cue_id if event_type != 'page_opened'

          expected_properties = {
            id: user.id,
            feature_type: 'KB Insights',
            feature_type_id: 11,
            action: event_type,
            module_id: (event_type == 'page_opened') ? nil : cue_id,
            module_name: 'Knowledge Cue',
            copilot_usage_workspace: 2
          }

          expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(
            model_properties: expected_properties
          ).and_return(double('PushToCentral', call: nil))

          Freddy::Instrumentation::KbInsightsHandler.new(params: params).call
        end
      end
    end

    context 'when user does not have copilot abilities role' do
      let(:workspace) { double('Workspace', display_id: 2) }
      let(:workspaces) { double('Workspaces', find_by: workspace) }
      let(:account) { double('Account', workspaces: workspaces) }
      let(:agent) { double('Agent', account: account) }
      let(:user) { double('User', id: 1, copilot_abilities_role?: false, agent: agent) }

      it 'does not send central analytics' do
        expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)
        Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :page_opened}).call
      end
    end

    context 'when event_type is not in CENTRAL_EVENTS' do
      it 'does not send central analytics' do
        expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)
        Freddy::Instrumentation::KbInsightsHandler.new(params: {event_type: :unknown_event}).call
      end
    end
  end
end

RSpec.describe ApplicationHelper, type: :helper do
  describe '#show_kbase_insights_menu?' do
    let(:current_account) { double('Account') }

    before do
      allow(Account).to receive(:current).and_return(current_account)
    end

    context 'when kbase_insights_temp_flag_enabled? is true' do
      before do
        allow(current_account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true)
      end

      context 'when kbase_insights_page_visible? is true' do
        before do
          allow(current_account).to receive(:kbase_insights_page_visible?).and_return(true)
        end

        it 'returns true' do
          expect(helper.send(:show_kbase_insights_menu?)).to eq(true)
        end
      end

      context 'when kbase_insights_page_visible? is false' do
        before do
          allow(current_account).to receive(:kbase_insights_page_visible?).and_return(false)
        end

        it 'returns false' do
          expect(helper.send(:show_kbase_insights_menu?)).to eq(false)
        end
      end
    end

    context 'when kbase_insights_temp_flag_enabled? is false' do
      before do
        allow(current_account).to receive(:kbase_insights_temp_flag_enabled?).and_return(false)
      end

      context 'when knowledge_insights_enabled? is true' do
        before do
          allow(helper).to receive(:knowledge_insights_enabled?).and_return(true)
        end

        it 'returns true' do
          expect(helper.send(:show_kbase_insights_menu?)).to eq(true)
        end
      end

      context 'when knowledge_insights_enabled? is false' do
        before do
          allow(helper).to receive(:knowledge_insights_enabled?).and_return(false)
        end

        it 'returns false' do
          expect(helper.send(:show_kbase_insights_menu?)).to eq(false)
        end
      end
    end
  end
end
