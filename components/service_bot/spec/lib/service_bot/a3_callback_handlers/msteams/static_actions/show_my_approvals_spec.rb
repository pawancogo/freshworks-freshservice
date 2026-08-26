# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowMyApprovals, type: :unit do
  include A3StaticActionParamsHelper

  def msteams_channel_params(base)
    cc = {
      channel_type: 'MS_TEAMS',
      scope: 'DM',
      user_email: User.current.email,
      channel_unique_id: 'tenant-1',
      fs_request_id: 'fs-1',
      request_id: 'req-1',
      event_type: 'message_received'
    }
    base.deep_merge(metadata: { channel_context: cc }, channel_context: cc)
  end

  before do
    @account.make_current
    @agent.make_current
    allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
    allow(Account.current).to receive(:msteams_v2_account?).and_return(true)
  end

  describe '#call' do
    context 'when action annotation has no approvals payload (empty or missing list)' do
      it 'posts a plain text MESSAGE with answer_bot.all_caught_up' do
        params = msteams_channel_params(msteams_a3_show_my_approvals_params([]))

        captured = nil
        expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
          captured = args[:payload].with_indifferent_access
          double(call: true)
        end

        described_class.new(params: params).call

        expect(captured.dig(:body, 'MS_TEAMS', :type)).to eq('MESSAGE')
        expect(captured.dig(:body, 'MS_TEAMS', :text)).to eq(I18n.t('answer_bot.all_caught_up'))
      end
    end

    context 'when action annotation lists approvals' do
      let(:approval_row) do
        {
          id: 63_037,
          approvable_type: 'Helpdesk::Ticket',
          public_url: 'https://example.com/public/approvals/token',
          created_at: '2026-04-24T09:09:38Z',
          approvable: {
            id: 60,
            subject: 'Request for shyam test : Apple MacBook',
            human_display_id: 'SR-60',
            status: { name: 'Open' },
            priority: { name: 'Medium' }
          }
        }
      end

      it 'posts approval_list from payload without Itil::ApprovalBlueprint' do
        expect(Itil::ApprovalBlueprint).not_to receive(:render_as_hash)

        params = msteams_channel_params(msteams_a3_show_my_approvals_params([approval_row]))
        captured = nil
        expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
          captured = args[:payload].with_indifferent_access
          double(call: true)
        end

        described_class.new(params: params).call

        expect(captured.dig(:body, 'MS_TEAMS', :type)).to eq('ADAPTIVE_CARD')
        expect(captured.dig(:body, 'MS_TEAMS', :card_info, :type)).to eq('AdaptiveCard')
      end

      it 'parses approvals from a JSON string response body' do
        params = msteams_channel_params(msteams_a3_show_my_approvals_params_json_string([approval_row]))

        expect(Itil::ApprovalBlueprint).not_to receive(:render_as_hash)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: params).call
      end
    end

    context 'when MS Teams streaming is enabled' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return('stream-entity-1')
        allow(BaseRedis).to receive(:remove_key)
      end

      it 'uses teams_streaming_payload when payload has no approvals' do
        params = msteams_channel_params(msteams_a3_show_my_approvals_params([]))

        captured_payloads = []
        allow(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
          captured_payloads << args[:payload].with_indifferent_access
          double(call: true)
        end

        described_class.new(params: params).call

        last = captured_payloads.last
        expect(last[:reference_id]).to eq('fs-1')
        expect(last.dig(:body, 'MS_TEAMS')).to be_present
      end

      it 'uses teams_streaming_payload when payload lists approvals' do
        approval_row = {
          id: 63_037,
          approvable_type: 'Helpdesk::Ticket',
          approvable: { subject: 'SR item', human_display_id: 'SR-60' }
        }
        params = msteams_channel_params(msteams_a3_show_my_approvals_params([approval_row]))

        captured_payloads = []
        allow(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
          captured_payloads << args[:payload].with_indifferent_access
          double(call: true)
        end

        described_class.new(params: params).call

        last = captured_payloads.last
        expect(last[:reference_id]).to eq('fs-1')
        expect(last.dig(:body, 'MS_TEAMS')).to be_present
      end
    end

    context 'when scope is GROUP' do
      it 'posts redirect-to-DM before the approval card' do
        approval_row = {
          id: 63_037,
          approvable_type: 'Helpdesk::Ticket',
          approvable: { subject: 'SR item', human_display_id: 'SR-60' }
        }
        cc = {
          channel_type: 'MS_TEAMS',
          scope: 'GROUP',
          user_email: User.current.email,
          channel_unique_id: 'tenant-1',
          group_id: '99',
          fs_request_id: 'fs-1',
          request_id: 'req-1',
          event_type: 'message_received'
        }
        params = msteams_a3_show_my_approvals_params([approval_row]).deep_merge(metadata: { channel_context: cc }, channel_context: cc)

        expect(ServiceBot::Actions::PostMessage).to receive(:new).at_least(:twice).and_return(double(call: true))

        described_class.new(params: params).call
      end
    end
  end

  context 'V1 MS Teams account (msteams_v2_account? false)' do
    before { allow(Account.current).to receive(:msteams_v2_account?).and_return(false) }

    let(:approval_row) do
      {
        id: 555,
        approvable_type: 'Helpdesk::Ticket',
        approvable: { human_display_id: 'SR-555', subject: 'VPN' }
      }
    end

    it 'sends :approval_list via V1::PostMessage with translations and approvals values (DM scope)' do
      params = msteams_channel_params(msteams_a3_show_my_approvals_params([approval_row]))

      built = { 'channelId' => 1 }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:template]).to eq(:approval_list)
        expect(kwargs[:to]).to eq(User.current.email)
        expect(kwargs[:values][:translations].keys).to contain_exactly(:fetch_approval_display, :view_all_approvals)
        expect(kwargs[:values][:approvals].first[:human_display_id]).to eq('SR-555')
        expect(kwargs[:values][:meta][:approvals_count]).to eq(1)
        factory
      end

      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    it 'sends :simple_message_text via V1::PostMessage when approvals are empty' do
      params = msteams_channel_params(msteams_a3_show_my_approvals_params([]))

      built = { 'channelId' => 1 }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:template]).to eq(:simple_message_text)
        expect(kwargs[:values]).to eq(message: I18n.t('answer_bot.all_caught_up'))
        factory
      end
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: params).call
    end

    # V1 MS Teams accounts intentionally bypass the GROUP→DM context-switch:
    # only the DM approvals card is sent via V1::PostMessage (no channel hint).
    it 'sends ONLY the DM approvals via V1::PostMessage when scope is GROUP (no context-switch on V1)' do
      cc = {
        channel_type: 'MS_TEAMS',
        scope: 'GROUP',
        user_email: User.current.email,
        channel_unique_id: 'tenant-1',
        group_id: '99',
        fs_request_id: 'fs-1',
        request_id: 'req-1',
        event_type: 'message_received'
      }
      params = msteams_a3_show_my_approvals_params([approval_row]).deep_merge(metadata: { channel_context: cc }, channel_context: cc)

      built = { 'channelId' => 1 }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      allow(ServiceBot::Message::PayloadFactory).to receive(:new).and_return(factory)
      # Channel-hint MessagePayloadFactory must not be constructed for V1.
      expect(ServiceBot::Actions::MessagePayloadFactory).not_to receive(:new)
      # Exactly one V1 PostMessage — the DM approvals card itself.
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).once.and_return(double(call: true))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    it 'passes nil :to on V1 approval_list when user_email is absent (line 62 safe-nav)' do
      params = msteams_channel_params(msteams_a3_show_my_approvals_params([approval_row]))
      params[:metadata][:channel_context] = params[:metadata][:channel_context].except(:user_email)
      params[:channel_context] = params[:channel_context].except(:user_email)

      captured_tos = []
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_tos << kwargs[:to] if kwargs[:template] == :approval_list
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: params).call

      expect(captured_tos).to include(nil)
    end

    it 'does not send :simple_message_text for V1 GROUP when user_email is absent (no channel hint; only approval_list)' do
      cc_group = {
        channel_type: 'MS_TEAMS',
        scope: 'GROUP',
        channel_unique_id: 'tenant-1',
        group_id: '99',
        fs_request_id: 'fs-1',
        request_id: 'req-1',
        event_type: 'message_received'
      }
      params = msteams_a3_show_my_approvals_params([approval_row]).deep_merge(metadata: { channel_context: cc_group }, channel_context: cc_group)

      captured_simple_to = []
      captured_approval_to = []
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_simple_to << kwargs[:to] if kwargs[:template] == :simple_message_text
        captured_approval_to << kwargs[:to] if kwargs[:template] == :approval_list
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: params).call

      expect(captured_simple_to).to eq([])
      expect(captured_approval_to).to eq([nil])
    end

    it 'passes nil :to on V1 empty approvals payload when user_email is absent (line 127)' do
      params = msteams_channel_params(msteams_a3_show_my_approvals_params([]))
      params[:metadata][:channel_context] = params[:metadata][:channel_context].except(:user_email)
      params[:channel_context] = params[:channel_context].except(:user_email)

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to] if kwargs[:template] == :simple_message_text
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: params).call

      expect(captured_to).to be_nil
    end

    it 'passes nil :to on V1 :approval_list when channel_context is nil (GROUP + approvals; V1 skips channel hint)' do
      cc_group = {
        channel_type: 'MS_TEAMS',
        scope: 'GROUP',
        user_email: User.current.email,
        channel_unique_id: 'tenant-1',
        group_id: '99',
        fs_request_id: 'fs-1',
        request_id: 'req-1',
        event_type: 'message_received'
      }
      params = msteams_a3_show_my_approvals_params([approval_row]).deep_merge(metadata: { channel_context: cc_group }, channel_context: cc_group)

      captured_by_template = {}
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_by_template[kwargs[:template]] = kwargs[:to]
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      handler = described_class.new(params: params)
      allow(handler).to receive(:channel_context).and_return(nil)
      handler.call

      expect(captured_by_template).to eq(approval_list: nil)
    end

    it 'passes nil :to on V1 empty approvals when channel_context is nil (line 127 &. receiver else)' do
      params = msteams_channel_params(msteams_a3_show_my_approvals_params([]))

      captured_tos = []
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_tos << kwargs[:to] if kwargs[:template] == :simple_message_text
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      handler = described_class.new(params: params)
      allow(handler).to receive(:channel_context).and_return(nil)
      handler.call

      expect(captured_tos).to eq([nil])
    end
  end

  describe 'private helpers' do
    let(:handler) { described_class.new(params: msteams_channel_params(msteams_a3_show_my_approvals_params([]))) }

    it 'returns all_caught_up translation for empty_approvals_message' do
      expect(handler.send(:empty_approvals_message)).to eq(I18n.t('answer_bot.all_caught_up'))
    end

    it 'builds approval template row from approvable payload' do
      approval = {
        id: 123,
        approvable_type: 'Helpdesk::Ticket',
        approvable: { human_display_id: 'SR-1', subject: 'VPN' }
      }
      out = handler.send(:build_approval, approval)

      expect(out).to eq(
        approval_id: 123,
        human_display_id: 'SR-1',
        subject: 'VPN',
        type: 'Helpdesk::Ticket'
      )
    end

    it 'falls back to an empty list when get_approvals is nil' do
      allow(handler).to receive(:get_approvals).and_return(nil)
      expect(handler.send(:approvals)).to eq([])
    end
  end

  # V1 MS Teams `to:` coverage — each is a `to: channel_context&.dig(:user_email)`
  # in a different V1 PayloadFactory call site (approval list and empty-approvals).
  describe 'V1 PayloadFactory `to:` line coverage' do
    before { allow(Account.current).to receive(:msteams_v2_account?).and_return(false) }

    let(:approval_row) do
      { id: 555, approvable_type: 'Helpdesk::Ticket', approvable: { human_display_id: 'SR-555', subject: 'VPN' } }
    end

    it 'passes channel_context user_email as :to for v1 approval_list' do
      params = msteams_channel_params(msteams_a3_show_my_approvals_params([approval_row]))

      built = { 'channelId' => 1 }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(template: :approval_list, to: User.current.email)
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: params).call
    end

    it 'passes channel_context user_email as :to for v1 empty-approvals message' do
      params = msteams_channel_params(msteams_a3_show_my_approvals_params([]))

      built = { 'channelId' => 'empty' }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :simple_message_text,
          to: User.current.email,
          values: { message: I18n.t('answer_bot.all_caught_up') }
        )
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: params).call
    end

    # Branch coverage for show_my_approvals.rb:59 — `to: channel_context&.dig(:user_email)`
    # safe-nav else-branch when metadata.channel_context is nil.
    it 'passes nil :to for v1 approval_list when metadata.channel_context is missing (covers safe-nav else-branch on line 59)' do
      bare = msteams_a3_show_my_approvals_params([approval_row])
      bare[:metadata].delete(:channel_context)

      built = { 'channelId' => 'nil-cc' }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :approval_list,
          to: nil,
          params: hash_including(channel_context: {})
        )
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: bare).call
    end

    # Branch coverage for show_my_approvals.rb:113 — `to: channel_context&.dig(:user_email)`
    # safe-nav else-branch when metadata.channel_context is nil.
    it 'passes nil :to for v1 empty-approvals when metadata.channel_context is missing (covers safe-nav else-branch on line 113)' do
      bare = msteams_a3_show_my_approvals_params([])
      bare[:metadata].delete(:channel_context)

      built = { 'channelId' => 'empty-nil' }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :simple_message_text,
          to: nil,
          values: { message: I18n.t('answer_bot.all_caught_up') }
        )
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: bare).call
    end
  end
end
