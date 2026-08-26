# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::GenAiConfigs, type: :service do
  let(:account) { Account.current }

  describe '.enable_flags' do
    let(:common_flags) do
      %i[
        servicebot_chatgpt
        conversational_support_in_slack_channel
        conversational_support_in_msteams_channel
        multiturn_support_in_slack_channel
        slack_dm_thread_support
        virtual_agent_v3
      ]
    end

    context 'when gchat_conversational_va_exai is enabled' do
      before do
        allow(account).to receive(:gchat_conversational_va_exai_enabled?).and_return(true)
      end

      it 'enables all common flags plus gchat channel flag' do
        expected_flags = common_flags + [:conversational_support_in_gchat_channel]
        expected_flags.each do |flag|
          allow(account).to receive("enable_#{flag}!")
        end

        described_class.enable_flags

        expected_flags.each do |flag|
          expect(account).to have_received("enable_#{flag}!")
        end
      end
    end

    context 'when gchat_conversational_va_exai is not enabled' do
      before do
        allow(account).to receive(:gchat_conversational_va_exai_enabled?).and_return(false)
      end

      it 'enables common flags without gchat channel flag' do
        common_flags.each do |flag|
          allow(account).to receive("enable_#{flag}!")
        end

        described_class.enable_flags

        common_flags.each do |flag|
          expect(account).to have_received("enable_#{flag}!")
        end
      end

      it 'does not enable conversational_support_in_gchat_channel' do
        common_flags.each do |flag|
          allow(account).to receive("enable_#{flag}!")
        end
        allow(account).to receive(:enable_conversational_support_in_gchat_channel!)

        described_class.enable_flags

        expect(account).not_to have_received(:enable_conversational_support_in_gchat_channel!)
      end
    end
  end

  describe '.update_freddy_configs' do
    context 'when freddy config already exists' do
      let(:existing_config) { double('Config', config: { 'other_key' => 'value' }) }

      before do
        allow(account).to receive_message_chain(:configs, :freddy).and_return(existing_config)
      end

      it 'deep merges va_summarize true into existing config' do
        expect(existing_config).to receive(:update).with(
          config: a_hash_including('other_key' => 'value', 'va_summarize' => true)
        )

        described_class.update_freddy_configs(va_summarized: true)
      end

      it 'deep merges va_summarize false into existing config' do
        expect(existing_config).to receive(:update).with(
          config: a_hash_including('other_key' => 'value', 'va_summarize' => false)
        )

        described_class.update_freddy_configs(va_summarized: false)
      end
    end

    context 'when freddy config is nil' do
      let(:new_config) { double('Config', config: nil) }

      before do
        allow(account).to receive_message_chain(:configs, :freddy).and_return(nil)
        allow(account).to receive_message_chain(:configs, :new).with(
          config_type: ::Config::TYPES[:freddy]
        ).and_return(new_config)
      end

      it 'creates a new config with va_summarize' do
        expect(new_config).to receive(:update).with(
          config: a_hash_including('va_summarize' => true)
        )

        described_class.update_freddy_configs(va_summarized: true)
      end
    end

    context 'when existing config has nil config hash' do
      let(:existing_config) { double('Config', config: nil) }

      before do
        allow(account).to receive_message_chain(:configs, :freddy).and_return(existing_config)
      end

      it 'treats nil config as empty hash and sets va_summarize' do
        expect(existing_config).to receive(:update).with(
          config: a_hash_including('va_summarize' => true)
        )

        described_class.update_freddy_configs(va_summarized: true)
      end
    end
  end
end
