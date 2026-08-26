# frozen_string_literal: true
require 'spec_helper'

RSpec.shared_examples 'Workspace.single_workspace_mode: copilot_usage_workspace is default_workspace_id' do |context_type|
  let(:user) { double('User', id: 1) }
  let(:primary_workspace_record) { double('Workspace', display_id: 5) }

  before do
    allow(User).to receive(:current).and_return(user)
    allow(User).to receive(:find_by).with(id: 'mock_id').and_return(user)
    allow(user).to receive(:make_current)
    allow(Account.current).to receive_message_chain(:solution_articles, :find_by).and_return(nil)
    allow(Workspace).to receive(:single_workspace_mode).and_return(true)
    allow(Workspace).to receive(:primary_workspace).and_return(primary_workspace_record)
  end

  it 'passes default_workspace_id when Workspace.single_workspace_mode is true' do
    instance = described_class.new(params: {
      context_type: context_type,
      user_id: 'mock_id'
    })

    expect(Freddy::GenerativeAi::PushToCentral).to receive(:new) do |args|
      expect(args[:model_properties][:copilot_usage_workspace]).to eq(instance.send(:default_workspace_id))
      double('PushToCentral', call: nil)
    end

    instance.call
    expect(Workspace).to have_received(:single_workspace_mode).at_least(:once)
  end

  it 'uses default_workspace_id from Workspace.primary_workspace_display_id when primary_workspace is nil' do
    allow(Workspace).to receive(:primary_workspace).and_return(nil)
    allow(Workspace).to receive(:primary_workspace_display_id).and_return(42)

    instance = described_class.new(params: {
      context_type: context_type,
      user_id: 'mock_id'
    })

    expect(Freddy::GenerativeAi::PushToCentral).to receive(:new) do |args|
      expect(args[:model_properties][:copilot_usage_workspace]).to eq(instance.send(:default_workspace_id))
      double('PushToCentral', call: nil)
    end

    instance.call
  end

  it 'passes default_workspace_id when article_id is set but article is not found' do
    instance = described_class.new(params: {
      context_type: context_type,
      user_id: 'mock_id',
      article_id: 999_999
    })

    expect(Freddy::GenerativeAi::PushToCentral).to receive(:new) do |args|
      expect(args[:model_properties][:copilot_usage_workspace]).to eq(instance.send(:default_workspace_id))
      double('PushToCentral', call: nil)
    end

    instance.call
  end
end

RSpec.describe Freddy::CopilotReportsGenerate do
  describe '#call' do
    before do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    end

    let(:params) do
      {
        "context": {
          "account_domain": "mock_domain",
          "user_id": "mock_id",
          "context_type": "response_suggester",
          "channel_name": "mock_channel",
          "ti": "mock_ti"
        },
        "msg": "mock_msg"
      }
    end

    context 'when called' do
      it 'calls safe_send' do
        agent = double('Agent', id: 1)
        copilot_model_properties = {id: 1, feature_type: 'Reply Suggester', feature_type_id: 4, action: nil, intent: nil, copilot_usage_workspace: nil}
        allow(User).to receive(:current).and_return(agent)
        allow(Workspace).to receive(:primary_workspace).and_return(nil)
        allow(Workspace).to receive(:primary_workspace_display_id).and_return(nil)
        allow(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(model_properties: copilot_model_properties).and_return(double('PushToCentral', call: nil))
        Freddy::CopilotReportsGenerate.new(params: params.with_indifferent_access).call
      end

      it 'does not skip report generation when context nests response_suggester' do
        instance = described_class.new(params: params.with_indifferent_access)
        expect(instance.send(:skip_report_generation?)).to be false
      end
    end

    context 'with action and intent fields' do
      let(:params_with_action) do
        {
          context_type: 'response_suggester',
          user_id: 'mock_id',
          action: 'suggested_response_accepted',
          intent: 'acknowledgement'
        }
      end

      it 'includes action and intent in model properties' do
        agent = double('Agent', id: 1)
        allow(User).to receive(:current).and_return(agent)

        expect(Freddy::GenerativeAi::PushToCentral).to receive(:new) do |args|
          expect(args[:model_properties][:action]).to eq('suggested_response_accepted')
          expect(args[:model_properties][:intent]).to eq('acknowledgement')
          double('PushToCentral', call: nil)
        end

        Freddy::CopilotReportsGenerate.new(params: params_with_action).call
      end
    end

    context 'COPILOT_FEATURES mapping' do
      let(:agent) { double('Agent', id: 1) }

      before do
        allow(User).to receive(:current).and_return(agent)
        allow(Workspace).to receive(:primary_workspace).and_return(nil)
        allow(Freddy::GenerativeAi::PushToCentral).to receive(:new).and_return(double('PushToCentral', call: nil))
      end

      {
        response_suggester: 'Reply Suggester',
        ticket_summary: 'Summary Generator',
        ticket_resolution_notes: 'Resolution Note Generator',
        article_generator: 'Solution Article Generator',
        writing_assistant: 'Writing Assistant',
        conversation_summary: 'Summary Generator',
        freddy_pir: 'Post Incident Report Generator'
      }.each do |context_type, feature_type|
        it "maps #{context_type} to #{feature_type}" do
          expect(Freddy::GenerativeAi::PushToCentral).to receive(:new) do |args|
            expect(args[:model_properties][:feature_type]).to eq(feature_type)
            double('PushToCentral', call: nil)
          end

          Freddy::CopilotReportsGenerate.new(params: { context_type: context_type.to_s, user_id: 'mock_id' }).call
        end
      end
    end

    context 'flagged features' do
      let(:agent) { double('Agent', id: 1) }

      before do
        allow(User).to receive(:current).and_return(agent)
      end

      described_class::FLAGGED_FEATURES.each do |feature|
        context "when context_type is #{feature}" do
          it 'sends central analytics' do
            expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).and_return(double('PushToCentral', call: nil))
            Freddy::CopilotReportsGenerate.new(params: { context_type: feature.to_s, user_id: 'mock_id' }).call
          end
        end
      end
    end

    context 'non-copilot features' do
      let(:agent) { double('Agent', id: 1) }

      before do
        allow(User).to receive(:current).and_return(agent)
      end

      %w[lang_detect lang_translate unknown_feature].each do |context_type|
        it "skips report generation for #{context_type}" do
          expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)
          Freddy::CopilotReportsGenerate.new(params: { context_type: context_type, user_id: 'mock_id' }).call
        end
      end
    end

    context 'article_generator with article_id' do
      let(:agent) { double('Agent', id: 1) }
      let(:article) { double('Article', id: 123, workspace_id: 2) }

      before do
        allow(User).to receive(:current).and_return(agent)
        allow(Account.current).to receive_message_chain(:solution_articles, :find_by).and_return(article)
      end

      it 'includes article module_id and module_name in model properties' do
        expect(Freddy::GenerativeAi::PushToCentral).to receive(:new) do |args|
          expect(args[:model_properties][:module_id]).to eq(123)
          expect(args[:model_properties][:module_name]).to eq('Solution')
          expect(args[:model_properties][:copilot_usage_workspace]).to eq(2)
          double('PushToCentral', call: nil)
        end

        Freddy::CopilotReportsGenerate.new(params: {
          context_type: 'article_generator',
          user_id: 'mock_id',
          article_id: 123
        }).call
      end
    end

    context 'article_generator without saved article' do
      include_examples 'Workspace.single_workspace_mode: copilot_usage_workspace is default_workspace_id', 'article_generator'
    end

    context 'writing_assistant without ticket or article' do
      include_examples 'Workspace.single_workspace_mode: copilot_usage_workspace is default_workspace_id', 'writing_assistant'
    end

    context 'when Workspace.single_workspace_mode is false and there is no ticket or article' do
      let(:user) { double('User', id: 1) }

      before do
        allow(User).to receive(:current).and_return(user)
        allow(User).to receive(:find_by).with(id: 'mock_id').and_return(user)
        allow(user).to receive(:make_current)
        allow(Account.current).to receive_message_chain(:solution_articles, :find_by).and_return(nil)
        allow(Workspace).to receive(:primary_workspace).and_return(double('Workspace', display_id: 99))
        allow(Workspace).to receive(:primary_workspace_display_id).and_return(99)
      end

      it 'does not pass default_workspace_id when Workspace.single_workspace_mode is false' do
        expect(Freddy::GenerativeAi::PushToCentral).to receive(:new) do |args|
          expect(args[:model_properties][:copilot_usage_workspace]).to be_nil
          double('PushToCentral', call: nil)
        end

        described_class.new(params: {
          context_type: 'writing_assistant',
          user_id: 'mock_id'
        }).call

        expect(Workspace).to have_received(:single_workspace_mode).at_least(:once)
      end
    end
  end
end
