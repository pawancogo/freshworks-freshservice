# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Change::AutoRefreshHelper, type: :helper do
  include ChatbotSettingsHelper

  before(:each) do
    allow(helper).to receive(:current_account).and_return(@account)
    allow(helper).to receive(:current_user).and_return(@agent)
  end

  describe '#change_auto_refresh_enabled?' do
    context 'when chatbot_setting is present' do
      it 'returns true' do
        chatbot_setting = @account.chatbot_setting ? @account.chatbot_setting : create_chatbot_setting
        allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(chatbot_setting)
        expect(helper.change_auto_refresh_enabled?).to be true
      end
    end

    context 'when chatbot_setting is not present' do
      it 'returns false' do
        allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(nil)
        expect(helper.change_auto_refresh_enabled?).to be false
      end
    end
  end

  describe '#auto_refresh_options' do
    before do
      @chatbot_setting = @account.chatbot_setting ? @account.chatbot_setting : create_chatbot_setting
      allow(helper).to receive(:chatbot_setting).and_return(@chatbot_setting)
      @token = Faker::Lorem.characters
      allow(helper).to receive(:generate_rts_jwt_token).and_return(@token)
      @scope = { scope: :all }
      allow(helper).to receive(:user_options).and_return(@scope)
    end

    context 'when @action is not :show' do
      before do
        helper.instance_variable_set(:@action, :index)
        allow(helper).to receive(:user_options).and_return({ scope: { group: { gp: [1, 2] } } })
      end

      it 'returns the correct auto refresh options' do
        expected_channel_names = ['fs_change_list_group_1', 'fs_change_list_group_2', "fs_change_list_user_#{@agent.id}"]
        expected_options = {
          rtsConfig: {
            rtsToken: @token,
            rtsAccountId: @chatbot_setting.rts_account_id,
            rtsUrl: ConvUiConfig['rts_url'],
            userId: @agent.id.to_s
          },
          channelNames: expected_channel_names,
          userPrivileges: { scope: { group: { gp: [1, 2] } } }
        }

        options = helper.auto_refresh_options
        expect(options).to eq(expected_options)

        expect(options[:channelNames]).to eq(expected_channel_names)
      end
    end
  end

  describe '#show_channel_names' do
    before do
      @item = double(display_id: Faker::Number.number(digits: 4))
      helper.instance_variable_set(:@item, @item)
    end

    it 'returns an array with the correct channel name' do
      expect(helper.send(:show_channel_names)).to eq(["fs_change_update_#{@item.display_id}"])
    end
  end

  describe '#esm_index_channel_names' do

    it 'calls add_esm_group_channels and add_ws_channels' do
      scope = { scope: { group: { gp: [1, 2] } } }
      allow(helper).to receive(:user_options).and_return(scope)
      expected_channels = ['fs_change_list_group_1', 'fs_change_list_group_2', "fs_change_list_user_#{@agent.id}"]
      expect(helper).to receive(:add_esm_group_channels).with(scope[:scope]).and_return(expected_channels)
      expect(helper).to receive(:add_ws_channels).with(expected_channels, scope[:scope]).and_return(nil)

      helper.send(:esm_index_channel_names)
    end

    it 'should return only assignee channel if the user has assignee only assigned access to ws' do
      scope = { scope: { assigned: { ws: [1, 2] } } }
      allow(helper).to receive(:user_options).and_return(scope)
      expected_channels = ["fs_change_list_user_#{@agent.id}"]
      channels = helper.send(:esm_index_channel_names)
      expect(channels).to eq(expected_channels)
    end
  end

  describe '#add_esm_group_channels' do
    context 'when group_gp is not blank' do

      it 'returns the correct group channels' do
        expected_channel_names = ['fs_change_list_group_1', 'fs_change_list_group_2', "fs_change_list_user_#{@agent.id}"]
        channel_names = helper.send(:add_esm_group_channels, { group: { gp: [1, 2] } } )

        expect(channel_names).to eq(expected_channel_names)
      end

      it 'returns the ws channels if group channels size is greater than max channels' do
        scopes = { group: { gp: (1..11).to_a, ws: [1, 2, 3] } }
        expected_channels = %w(fs_change_list_ws_1 fs_change_list_ws_2 fs_change_list_ws_3)
        channel_names = helper.send(:add_esm_group_channels, scopes)

        expect(channel_names).to eq(expected_channels)
      end
    end

    context 'when group_gp is blank' do
      it 'returns an empty array' do
        channel_names = helper.send(:add_esm_group_channels, { })

        expect(channel_names).to eq([])
      end
    end
  end

  describe '#add_ws_channels' do
    context 'when all_scope_ws is not blank' do

      context 'when the total number of channels exceeds MAX_CHANNELS' do

        it 'replaces the channels array with the global channel' do
          channels = %w[fs_change_list_group_1 fs_change_list_group_2]
          expected_channels = ['fs_change_list_global']

          helper.send(:add_ws_channels, channels, all: { ws: (1..11).to_a })

          expect(channels).to eq(expected_channels)
        end
      end

      context 'when the total number of channels does not exceed MAX_CHANNELS' do

        it 'appends the workspace channels to the channels array' do
          channels = ['fs_change_list_group_1']
          expected_channels = %w[fs_change_list_group_1 fs_change_list_ws_1 fs_change_list_ws_2]

          helper.send(:add_ws_channels, channels, all: { ws: [1, 2] })

          expect(channels).to eq(expected_channels)
        end
      end
    end

    context 'when all_scope_ws is blank' do
      it 'does not modify the channels array' do
        channels = ['fs_change_list_group_1']
        expected_channels = channels.dup

        helper.send(:add_ws_channels, channels, {})

        expect(channels).to eq(expected_channels)
      end
    end
  end

  describe '#user_options' do
    context 'call user_options' do
      it 'returns the correct user options' do
        scopes = {
          scope: {
            group: { gp: [1, 2], ws: [1] },
            assigned: { ws: [2] },
            all: { ws: [3] }
          },
          groups: [1, 2]
        }
        allow(@agent).to receive(:privileged_workspaces_groups_by_scope).and_return(scopes[:scope])
        allow(@agent).to receive(:privileged_groups).and_return(scopes[:groups])

        user_options = helper.send(:user_options)

        expect(user_options).to eq(scopes)
      end
    end
  end
end
