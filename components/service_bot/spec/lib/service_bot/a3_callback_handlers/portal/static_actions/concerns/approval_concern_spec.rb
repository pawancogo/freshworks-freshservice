# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::StaticActions::Concerns::ApprovalConcern, type: :unit do
  include A3StaticActionParamsHelper

  let(:test_class) do
    Class.new(ServiceBot::A3CallbackHandlers::Portal::StaticActions::Base) do
      include ServiceBot::A3CallbackHandlers::Portal::StaticActions::Concerns::ApprovalConcern

      def approvals_found_text
        'Found approvals'
      end

      def no_approvals_text
        'No approvals found'
      end
    end
  end

  describe 'default #approvals_found_text from the concern' do
    let(:bare_approval_class) do
      Class.new(ServiceBot::A3CallbackHandlers::Portal::StaticActions::Base) do
        include ServiceBot::A3CallbackHandlers::Portal::StaticActions::Concerns::ApprovalConcern
      end
    end

    it 'interpolates the signed-in user first name into the i18n string' do
      allow(Account).to receive(:current).and_return(instance_double(Account, id: 1))
      params = params_with_approvals([sample_approval_data])
      user = instance_double(User)
      allow(user).to receive(:first_name).with(strip: true).and_return('Ada')
      allow(User).to receive(:current).and_return(user)
      allow(I18n).to receive(:t).with('answer_bot.approvals_show_message', user_name: 'Ada').and_return('Hello Ada')

      intent = bare_approval_class.new(params: params)
      expect(intent.send(:approvals_found_text)).to eq('Hello Ada')
    end
  end

  describe '#approvals' do
    context 'when system_action_annotation has approvals data' do
      it 'returns an array of indifferent-access hashes' do
        params = params_with_approvals([sample_approval_data, sample_approval_data(id: 502)])
        intent = test_class.new(params: params)

        approvals = intent.send(:approvals)

        expect(approvals.length).to eq(2)
        expect(approvals.first).to be_a(ActiveSupport::HashWithIndifferentAccess)
        expect(approvals.first[:id]).to eq(501)
      end
    end

    context 'when response body is a JSON string' do
      it 'parses the string and returns approvals' do
        params = params_with_approvals_json_string([sample_approval_data])
        intent = test_class.new(params: params)

        approvals = intent.send(:approvals)

        expect(approvals.length).to eq(1)
        expect(approvals.first[:id]).to eq(501)
      end
    end

    context 'when system_action_annotation has empty body' do
      it 'returns an empty array' do
        params = params_without_approvals
        intent = test_class.new(params: params)

        expect(intent.send(:approvals)).to eq([])
      end
    end

    context 'when system_action_annotation is nil' do
      it 'returns an empty array' do
        params = params_with_no_annotations
        intent = test_class.new(params: params)

        expect(intent.send(:approvals)).to eq([])
      end
    end

    context 'when response body contains non-hash elements' do
      it 'filters out non-hash values' do
        mixed_body = [sample_approval_data, 'not-a-hash', nil, 42]
        params = params_with_approvals(mixed_body)
        intent = test_class.new(params: params)

        approvals = intent.send(:approvals)

        expect(approvals.length).to eq(1)
        expect(approvals.first[:id]).to eq(501)
      end
    end

    context 'when response body contains a null approvals value' do
      it 'returns an empty array' do
        response_body = { output: { result: { approvals: nil } } }
        annotation = system_action_annotation_with_tickets(response_body)
        params = static_action_base_params(message_source_type: 'SHOW_MY_APPROVALS', action_annotations: [annotation])
        intent = test_class.new(params: params)

        expect(intent.send(:approvals)).to eq([])
      end
    end

    context 'when response body contains an empty approval hash' do
      it 'filters out the empty hash and returns an empty array' do
        params = params_with_approvals([{}])
        intent = test_class.new(params: params)

        expect(intent.send(:approvals)).to eq([])
      end
    end
  end

  describe '#approval_items' do
    it 'transforms each approval into the expected structure' do
      params = params_with_approvals([sample_approval_data])
      intent = test_class.new(params: params)

      items = intent.send(:approval_items)

      expect(items.length).to eq(1)
      expect(items.first).to include(
        id: 501,
        title: 'VPN not working',
        type: 'Helpdesk::Ticket',
        display_id: 101,
        human_display_id: '#SR-101',
        approval_url: '/approvals/501',
        approval_status: 'requested',
        created_on: '2026-03-19'
      )
    end

    it 'returns empty array when no approvals' do
      params = params_without_approvals
      intent = test_class.new(params: params)

      expect(intent.send(:approval_items)).to eq([])
    end

    context 'when approvable is nil' do
      it 'falls back to empty hash for approvable fields' do
        approval_without_approvable = sample_approval_data.except(:approvable).merge(approvable: nil)
        params = params_with_approvals([approval_without_approvable])
        intent = test_class.new(params: params)

        result = intent.send(:approval_items).first

        expect(result[:title]).to be_nil
        expect(result[:display_id]).to be_nil
        expect(result[:human_display_id]).to be_nil
      end
    end
  end

  describe '#summary_text' do
    context 'when approvals are present' do
      it 'returns approvals_found_text' do
        params = params_with_approvals([sample_approval_data])
        intent = test_class.new(params: params)

        expect(intent.send(:summary_text)).to eq('Found approvals')
      end
    end

    context 'when approvals are empty' do
      it 'returns no_approvals_text' do
        params = params_without_approvals
        intent = test_class.new(params: params)

        expect(intent.send(:summary_text)).to eq('No approvals found')
      end
    end
  end

  describe '#mime_type' do
    context 'when approvals are present' do
      it 'returns card/approvals' do
        params = params_with_approvals([sample_approval_data])
        intent = test_class.new(params: params)

        expect(intent.send(:mime_type)).to eq('card/approvals')
      end
    end

    context 'when approvals are empty' do
      it 'returns text/md' do
        params = params_without_approvals
        intent = test_class.new(params: params)

        expect(intent.send(:mime_type)).to eq('text/md')
      end
    end
  end

  describe '#tickets' do
    it 'delegates to approvals' do
      params = params_with_approvals([sample_approval_data])
      intent = test_class.new(params: params)

      expect(intent.send(:tickets)).to eq(intent.send(:approvals))
    end
  end

  describe '#build_content' do
    context 'when approvals are present' do
      it 'returns content with type approvals and populated items' do
        params = params_with_approvals([sample_approval_data])
        intent = test_class.new(params: params)

        content = intent.send(:build_content)

        expect(content[:summary_text]).to eq('Found approvals')
        expect(content[:type]).to eq('approvals')
        expect(content[:items].length).to eq(1)
        expect(content[:items].first[:title]).to eq('VPN not working')
      end
    end

    context 'when approvals are empty' do
      it 'returns content with type message and empty items' do
        params = params_without_approvals
        intent = test_class.new(params: params)

        content = intent.send(:build_content)

        expect(content[:summary_text]).to eq('No approvals found')
        expect(content[:type]).to eq('message')
        expect(content[:items]).to eq([])
      end
    end
  end
end
