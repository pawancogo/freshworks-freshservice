# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Copilot::Metrics, type: :unit do
  let(:account) { Account.current }
  let(:user) { double('User', id: 123) }

  before do
    allow(User).to receive(:current).and_return(user)
  end

  describe '#call' do
    context 'when type is tracked' do
      it 'logs to copilot log for response_suggester' do
        params = { 'context' => { 'ticket_id' => '456' } }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'response_suggester', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for ticket_summary' do
        params = { 'context' => { 'ticket_id' => '456' }, summary: 'Test summary', initiated_by: 1, regenerated: false }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'ticket_summary', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for ticket_resolution_notes' do
        params = { 'context' => { 'ticket_id' => '789' } }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'ticket_resolution_notes', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for similar_incident_suggester' do
        params = { 'context' => { 'ticket_id' => '101' } }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'similar_incident_suggester', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for article_generator' do
        params = {}
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'article_generator', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for writing_assistant' do
        params = { 'context' => { 'ticket_id' => '102' } }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'writing_assistant', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for conversation_summary' do
        params = { 'context' => { 'ticket_id' => '103' } }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'conversation_summary', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for translation' do
        params = { 'context' => { 'ticket_id' => '104' } }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'translation', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for auto_translate' do
        params = { module_name: 'Ticket', module_id: 105, auto_translate_disabled: false }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'auto_translate', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for user_privilege_access' do
        params = { user_id: 123, ai_freddy_insights: true }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'user_privilege_access', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for kb_insights' do
        params = { event_type: :page_opened }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'kb_insights', params: params, source: :freshservice).call
      end

      it 'logs to copilot log for single_click_copilot_license_assignment' do
        params = { account_id: 123, user_id: 456, event_type: 'banner_shown' }
        expect(FsLogger).to receive(:copilot)
        described_class.new(type: 'single_click_copilot_license_assignment', params: params, source: :freshservice, event_type: 'banner_shown').call
      end
    end

    context 'when type is not tracked' do
      it 'does not log to copilot log' do
        params = {}
        expect(FsLogger).not_to receive(:copilot)
        described_class.new(type: 'unknown_type', params: params, source: :freshservice).call
      end
    end

    context 'when an error occurs' do
      it 'logs the error to Rails logger' do
        params = nil
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Error while logging copilot metrics with uuid/)
        described_class.new(type: 'response_suggester', params: params, source: :freshservice).call
      end
    end

    context 'with event_type, freddy_message_id, and submitted_response' do
      it 'includes them in logging text' do
        params = { 'context' => { 'ticket_id' => '456' } }
        expect(FsLogger).to receive(:copilot).with(/evt:test_event,fid:msg_123,sub_res:test_response/)
        described_class.new(
          type: 'response_suggester',
          params: params,
          source: :freshservice,
          event_type: 'test_event',
          freddy_message_id: 'msg_123',
          submitted_response: 'test_response'
        ).call
      end
    end
  end

  describe '.copilot_body' do
    context 'when ticket_id is in context' do
      it 'returns JSON with ticket_id and created_at' do
        params = { 'context' => { 'ticket_id' => '456' } }
        result = described_class.copilot_body(params)
        parsed = JSON.parse(result)
        expect(parsed['ticket_id']).to eq('456')
        expect(parsed['created_at']).to be_present
      end
    end

    context 'when module_id and module_name is Ticket' do
      it 'returns JSON with ticket_id from module_id' do
        params = { module_id: 789, module_name: 'Ticket' }
        result = described_class.copilot_body(params)
        parsed = JSON.parse(result)
        expect(parsed['ticket_id']).to eq(789)
      end
    end

    context 'when module_name is not Ticket' do
      it 'returns JSON without ticket_id' do
        params = { module_id: 789, module_name: 'Change' }
        result = described_class.copilot_body(params)
        expect(result).not_to be_nil
        parsed = JSON.parse(result)
        expect(parsed).not_to have_key('ticket_id')
        expect(parsed).to have_key('created_at')
      end
    end

    context 'when no ticket_id is available' do
      it 'returns JSON without ticket_id' do
        params = {}
        result = described_class.copilot_body(params)
        expect(result).not_to be_nil
        parsed = JSON.parse(result)
        expect(parsed).not_to have_key('ticket_id')
        expect(parsed).to have_key('created_at')
      end
    end

    context 'with extra params' do
      it 'includes allowed extra params' do
        params = {
          'context' => { 'ticket_id' => '456' },
          reply_id: 1,
          source: 'test',
          intent: 'confirm_resolution',
          reply_using_ai: true,
          dummy_param: 'should_not_appear'
        }
        result = described_class.copilot_body(params)
        parsed = JSON.parse(result)
        expect(parsed['reply_id']).to eq(1)
        expect(parsed['source']).to eq('test')
        expect(parsed['intent']).to eq('confirm_resolution')
        expect(parsed['reply_using_ai']).to eq(true)
        expect(parsed).not_to have_key('dummy_param')
      end
    end
  end

  describe '.ticket_summary_copilot_body' do
    context 'when ticket_id is available' do
      it 'returns JSON with ticket_id, summary, initiated_by, and regenerated' do
        params = {
          'context' => { 'ticket_id' => '456' },
          summary: 'Test summary',
          initiated_by: 1,
          regenerated: true
        }
        result = described_class.ticket_summary_copilot_body(params)
        parsed = JSON.parse(result)
        expect(parsed['ticket_id']).to eq('456')
        expect(parsed['summary']).to eq('Test summary')
        expect(parsed['initiated_by']).to eq(1)
        expect(parsed['regenerated']).to eq(true)
      end
    end

    context 'when ticket_id is from module_id' do
      it 'returns JSON with ticket_id from module_id' do
        params = {
          module_id: 789,
          module_name: 'Ticket',
          summary: 'Test summary'
        }
        result = described_class.ticket_summary_copilot_body(params)
        parsed = JSON.parse(result)
        expect(parsed['ticket_id']).to eq(789)
        expect(parsed['summary']).to eq('Test summary')
      end
    end

    context 'when no ticket_id is available' do
      it 'returns nil' do
        params = { summary: 'Test summary' }
        result = described_class.ticket_summary_copilot_body(params)
        expect(result).to be_nil
      end
    end

    context 'with nil values' do
      it 'compacts nil values from result' do
        params = {
          'context' => { 'ticket_id' => '456' },
          summary: nil,
          initiated_by: 1
        }
        result = described_class.ticket_summary_copilot_body(params)
        parsed = JSON.parse(result)
        expect(parsed).not_to have_key('summary')
        expect(parsed['initiated_by']).to eq(1)
      end
    end
  end

  describe '.fetch_ticket_id' do
    context 'when ticket_id is in context' do
      it 'returns ticket_id from context' do
        params = { 'context' => { 'ticket_id' => '456' } }
        expect(described_class.fetch_ticket_id(params)).to eq('456')
      end
    end

    context 'when module_name is Ticket' do
      it 'returns module_id as ticket_id' do
        params = { module_id: 789, module_name: 'Ticket' }
        expect(described_class.fetch_ticket_id(params)).to eq(789)
      end
    end

    context 'when module_name is not Ticket' do
      it 'returns nil' do
        params = { module_id: 789, module_name: 'Change' }
        expect(described_class.fetch_ticket_id(params)).to be_nil
      end
    end

    context 'when neither context nor module_id is present' do
      it 'returns nil' do
        params = {}
        expect(described_class.fetch_ticket_id(params)).to be_nil
      end
    end

    context 'when both context and module_id are present' do
      it 'prefers context ticket_id' do
        params = { 'context' => { 'ticket_id' => '456' }, module_id: 789, module_name: 'Ticket' }
        expect(described_class.fetch_ticket_id(params)).to eq('456')
      end
    end
  end

  describe 'user_id private method' do
    context 'when user_id is in params' do
      it 'uses user_id from params' do
        params = { 'context' => { 'ticket_id' => '456' }, user_id: 999 }
        expect(FsLogger).to receive(:copilot).with(/usr_id:999/)
        described_class.new(type: 'response_suggester', params: params, source: :freshservice).call
      end
    end

    context 'when user_id is not in params' do
      it 'uses User.current.id' do
        params = { 'context' => { 'ticket_id' => '456' } }
        expect(FsLogger).to receive(:copilot).with(/usr_id:123/)
        described_class.new(type: 'response_suggester', params: params, source: :freshservice).call
      end
    end

    context 'when User.current is nil' do
      before do
        allow(User).to receive(:current).and_return(nil)
      end

      it 'handles nil User.current gracefully' do
        params = { 'context' => { 'ticket_id' => '456' } }
        expect(FsLogger).to receive(:copilot).with(/usr_id:/)
        described_class.new(type: 'response_suggester', params: params, source: :freshservice).call
      end
    end
  end

  describe 'EVENTS_MAP coverage' do
    it 'has all expected event types for freshservice source' do
      expected_types = %i[
        response_suggester
        ticket_summary
        ticket_resolution_notes
        similar_incident_suggester
        article_generator
        writing_assistant
        conversation_summary
        translation
        auto_translate
        user_privilege_access
        kb_insights
      ]
      expected_types.each do |type|
        expect(described_class::EVENTS_MAP[:freshservice]).to have_key(type)
      end
    end

    context 'auto_translate body format' do
      it 'includes module_name, module_id, and auto_translate_disabled' do
        params = { module_name: 'Ticket', module_id: 105, auto_translate_disabled: true }
        expect(FsLogger).to receive(:copilot) do |log_text|
          expect(log_text).to include('body:')
          expect(log_text).to include('module_name')
          expect(log_text).to include('Ticket')
          expect(log_text).to include('module_id')
          expect(log_text).to include('105')
          expect(log_text).to include('auto_translate_disabled')
        end
        described_class.new(type: 'auto_translate', params: params, source: :freshservice).call
      end
    end

    context 'user_privilege_access body format' do
      it 'includes full params hash' do
        params = { user_id: 123, ai_freddy_insights: true, analytics_view_tickets: false }
        expect(FsLogger).to receive(:copilot) do |log_text|
          expect(log_text).to include('body:')
          expect(log_text).to include('user_id')
          expect(log_text).to include('123')
          expect(log_text).to include('ai_freddy_insights')
          expect(log_text).to include('analytics_view_tickets')
        end
        described_class.new(type: 'user_privilege_access', params: params, source: :freshservice).call
      end
    end

    context 'kb_insights body format' do
      it 'includes full params hash' do
        params = { event_type: :cue_opened, cue_id: 12345 }
        expect(FsLogger).to receive(:copilot) do |log_text|
          expect(log_text).to include('body:')
          expect(log_text).to include('event_type')
          expect(log_text).to include('cue_opened')
          expect(log_text).to include('cue_id')
          expect(log_text).to include('12345')
        end
        described_class.new(type: 'kb_insights', params: params, source: :freshservice).call
      end
    end

    context 'single_click_copilot_license_assignment body format' do
      it 'includes full params hash' do
        params = { account_id: 123, user_id: 456, event_type: 'banner_shown', old_license_count: 10 }
        expect(FsLogger).to receive(:copilot) do |log_text|
          expect(log_text).to include('body:')
          expect(log_text).to include('account_id')
          expect(log_text).to include('123')
          expect(log_text).to include('user_id')
          expect(log_text).to include('456')
          expect(log_text).to include('old_license_count')
        end
        described_class.new(type: 'single_click_copilot_license_assignment', params: params, source: :freshservice, event_type: 'banner_shown').call
      end
    end

    context 'article_generator body format' do
      it 'has empty body' do
        params = { some_param: 'value' }
        expect(FsLogger).to receive(:copilot).with(/body:,evt:/)
        described_class.new(type: 'article_generator', params: params, source: :freshservice).call
      end
    end
  end

  describe 'logging_text format' do
    it 'includes all expected components' do
      params = { 'context' => { 'ticket_id' => '456' } }
      expect(FsLogger).to receive(:copilot) do |log_text|
        expect(log_text).to include("acc_id:#{account.id}")
        expect(log_text).to include("usr_id:123")
        expect(log_text).to include("act:response_suggester")
        expect(log_text).to include("src:freshservice")
        expect(log_text).to include("body:")
        expect(log_text).to include("evt:")
        expect(log_text).to include("fid:")
        expect(log_text).to include("sub_res:")
      end
      described_class.new(type: 'response_suggester', params: params, source: :freshservice).call
    end
  end
end
