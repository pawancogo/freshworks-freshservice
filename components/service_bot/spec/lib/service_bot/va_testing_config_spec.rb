# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::VaTestingConfig, type: :controller do
  let(:params) { {} }

  describe "#call" do
    let(:platform) { "slack" }
    let(:initial_config) { { testing_mode: true, testing_group: { channel_id: "C123", users: ["U1"] } } }
    let(:params) { {} }
    subject { described_class.new(platform, initial_config, params) }

    it "delegates to the config_handler's call method" do
      config_handler = subject.config_handler
      expect(config_handler).to receive(:call).and_return(initial_config)
      expect(subject.call).to eq(initial_config)
    end

    context "with different platforms" do
      %w[slack ms_teams gchat support_portal].each do |platform_name|
        it "returns the result from #{platform_name} config handler" do
          subject = described_class.new(platform_name, initial_config, params)
          result = subject.call
          expect(result).to be_a(Hash)
          expect(result).to have_key(:testing_mode)
        end
      end
    end
  end

  describe "#call" do
    let(:platform) { "slack" }
    let(:initial_config) { { testing_mode: true, testing_group: { channel_id: "C123", users: ["U1"] } } }
    let(:params) { {} }
    subject { described_class.new(platform, initial_config, params) }

    it "delegates to the config_handler's call method" do
      config_handler = subject.config_handler
      expect(config_handler).to receive(:call).and_return(initial_config)
      expect(subject.call).to eq(initial_config)
    end

    context "with different platforms" do
      %w[slack ms_teams gchat support_portal].each do |platform_name|
        it "returns the result from #{platform_name} config handler" do
          subject = described_class.new(platform_name, initial_config, params)
          result = subject.call
          expect(result).to be_a(Hash)
          expect(result).to have_key(:testing_mode)
        end
      end
    end
  end

  describe "Slack configuration" do
    let(:platform) { "slack" }
    let(:initial_config) { { testing_mode: true, testing_group: { channel_id: "C123", users: ["U1"] } } }
    subject { described_class.new(platform, initial_config, params).config_handler }

    context "when testing mode is disabled in config" do
      let(:initial_config) { { testing_mode: false, testing_group: {} } }
      it "returns the unchanged config" do
        expect(subject.call).to eq(initial_config.with_indifferent_access)
      end
    end

    context "coverage for testing_group empty case" do
      let(:initial_config) { { testing_mode: true } }
      it "returns the unchanged config" do
        expect(subject.call).to include(initial_config.with_indifferent_access)
      end
    end

    context "when testing mode is enabled but disabled in params" do
      let(:params) { { testing_mode: false, workspace_id: 'ABCD1234' } }
      it "disables testing mode and sets end_date" do
        testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
        allow(ServiceBot::Services::TestingConfigService).to receive(:new)
                                                               .with(params: { channel_type: platform, workspace_id: 'ABCD1234' }).and_return(testing_config_service)
        expect(testing_config_service).to receive(:disable_testing_mode)
        result = subject.call
        expect(result[:testing_mode]).to be_falsey
        expect(result[:testing_group][:end_date]).not_to be_nil
      end
    end

    context "when testing mode is enabled and no disable in params" do
      let(:params) { {} }
      let(:initial_config) { { testing_mode: true, testing_group: { channel_id: "C123", users: ["U1"] } } }

      context "and channel update is required" do
        let(:params) { { testing_group: { channel_name: "TestChannel" } } }
        before do
          # Force channel update by setting channel_id to empty.
          subject.instance_variable_get(:@testing_group)[:channel_id] = ""
          testing_channel_manager = instance_double("ServiceBot::Slack::TestingChannelManager")
          allow(subject).to receive(:testing_channel_manager).and_return(testing_channel_manager)
          allow(testing_channel_manager).to receive(:call).and_return({ channel_id: "NEW_C456", users: [] })
        end

        it "updates the testing_group with new channel config" do
          result = subject.call
          expect(result[:testing_group][:channel_id]).to eq("NEW_C456")
        end
      end

      context "and users update is required" do
        let(:params) { { testing_group: { users: %w[U1 U2 U1] } } }
        before do
          # Ensure channel update is not triggered.
          subject.instance_variable_get(:@testing_group)[:channel_id] = "C123"
          testing_user_manager = instance_double("ServiceBot::Slack::TestingUserManager")
          allow(subject).to receive(:testing_user_manager).and_return(testing_user_manager)
          allow(testing_user_manager).to receive(:call)
        end

        it "updates the users list uniquely and calls set_users_to_cache" do
          testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
          allow(subject).to receive(:testing_config_service).and_return(testing_config_service)
          expect(testing_config_service).to receive(:set_users_to_cache).with(%w[U1 U2])
          result = subject.call
          expect(result[:testing_group][:users]).to eq(%w[U1 U2])
        end
      end

      context "and both channel and users update are required" do
        let(:params) { { testing_group: { channel_name: "TestChannel", users: %w[U1 U2 U1] } } }
        before do
          subject.instance_variable_get(:@testing_group)[:channel_id] = ""
          testing_channel_manager = instance_double("ServiceBot::Slack::TestingChannelManager")
          allow(subject).to receive(:testing_channel_manager).and_return(testing_channel_manager)
          allow(testing_channel_manager).to receive(:call).and_return({ channel_id: "NEW_C456", users: %w[U1 U2] })

          testing_user_manager = instance_double("ServiceBot::Slack::TestingUserManager")
          allow(subject).to receive(:testing_user_manager).and_return(testing_user_manager)
          allow(testing_user_manager).to receive(:call)

          testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
          allow(subject).to receive(:testing_config_service).and_return(testing_config_service)
          allow(testing_config_service).to receive(:set_users_to_cache)
        end

        it "updates both channel config and users" do
          result = subject.call
          expect(result[:testing_group][:channel_id]).to eq("NEW_C456")
          expect(result[:testing_group][:users]).to eq(%w[U1 U2])
        end
      end
    end

    describe "#update_testing_group_in_config" do
      let(:initial_config) { { testing_mode: true, testing_group: { channel_id: "C123", users: [] } } }
      it "writes testing_group back to the config for Slack" do
        subject.call
        expect(subject.instance_variable_get(:@config)[:testing_group]).to eq(subject.instance_variable_get(:@testing_group))
      end
    end
  end

  describe "MS Teams configuration" do
    let(:platform) { "ms_teams" }
    let(:initial_config) do
      { inputs: { testing_mode: true, testing_group: { channel_id: "T123", users: ["U1"] } } }
    end
    subject { described_class.new(platform, initial_config, params).config_handler }

    context "when testing mode is disabled in config" do
      let(:initial_config) { { inputs: { testing_mode: false, testing_group: {} } } }
      it "returns the unchanged config" do
        expect(subject.call).to eq(initial_config.with_indifferent_access)
      end
    end

    context "when testing mode is enabled but disabled in params" do
      let(:params) { { testing_mode: false, workspace_id: 'ABCD1234' } }
      it "disables testing mode and sets end_date" do
        testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
        allow(ServiceBot::Services::TestingConfigService).to receive(:new)
                                                               .with(params: { channel_type: platform, workspace_id: 'ABCD1234' }).and_return(testing_config_service)
        expect(testing_config_service).to receive(:disable_testing_mode)
        result = subject.call
        expect(result.dig(:inputs, :testing_mode)).to be_falsey
        expect(result.dig(:inputs, :testing_group, :end_date)).not_to be_nil
      end
    end

    context "when testing mode is enabled and not disabled in params" do
      let(:params) { {} }
      let(:initial_config) do
        { inputs: { testing_mode: true, testing_group: { channel_id: "T123", users: ["U1"] } } }
      end

      context "and channel update is required" do
        let(:params) { { testing_group: { channel_name: "TeamChannel" } } }
        before do
          subject.instance_variable_get(:@testing_group)[:channel_id] = ""
          testing_channel_manager = instance_double("ServiceBot::Msteams::TestingChannelManager")
          allow(subject).to receive(:testing_channel_manager).and_return(testing_channel_manager)
          allow(testing_channel_manager).to receive(:call).and_return({ channel_id: "NEW_T456", users: %w[U1] })
        end

        it "updates the testing_group with new channel config" do
          result = subject.call
          expect(result.dig(:inputs, :testing_group)[:channel_id]).to eq("NEW_T456")
        end
      end

      context "and users update is required" do
        let(:params) { { testing_group: { users: %w[U1 U2 U1] } } }
        before do
          subject.instance_variable_get(:@testing_group)[:channel_id] = "T123"
          allow(subject).to receive(:testing_channel_manager) # not used here
        end

        it "updates the users list uniquely and calls set_users_to_cache" do
          testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
          allow(subject).to receive(:testing_config_service).and_return(testing_config_service)
          expect(testing_config_service).to receive(:set_users_to_cache).with(%w[U1 U2])
          result = subject.call
          expect(result.dig(:inputs, :testing_group)[:users]).to eq(%w[U1 U2])
        end
      end

      context "and both channel and users update are required" do
        let(:params) { { testing_group: { channel_name: "TeamChannel", users: %w[U1 U2 U1] } } }
        before do
          subject.instance_variable_get(:@testing_group)[:channel_id] = ""
          testing_channel_manager = instance_double("ServiceBot::Msteams::TestingChannelManager")
          allow(subject).to receive(:testing_channel_manager).and_return(testing_channel_manager)
          allow(testing_channel_manager).to receive(:call).and_return({ channel_id: "NEW_T456", users: %w[U1 U2] })

          allow(subject).to receive(:testing_user_manager) # not used for ms_teams

          testing_config_service = instance_double("ServiceBot::Services::TestingConfigService")
          allow(subject).to receive(:testing_config_service).and_return(testing_config_service)
          allow(testing_config_service).to receive(:set_users_to_cache)
        end

        it "updates both channel config and users" do
          result = subject.call
          expect(result.dig(:inputs, :testing_group)[:channel_id]).to eq("NEW_T456")
          expect(result.dig(:inputs, :testing_group)[:users]).to eq(%w[U1 U2])
        end
      end
    end

    describe "#update_testing_group_in_config" do
      let(:initial_config) do
        { inputs: { testing_mode: true, testing_group: { channel_id: "T123", users: [] } } }
      end
      it "writes testing_group back to the config for MS Teams" do
        subject.call
        expect(subject.instance_variable_get(:@original_config)[:inputs][:testing_group]).to eq(subject.instance_variable_get(:@testing_group))
      end
    end
  end

  describe "#testing_channel_manager" do
    context "for Slack" do
      let(:platform) { "slack" }
      subject { described_class.new(platform, { testing_mode: true, testing_group: {} }, {}).config_handler }
      it "returns an instance of ServiceBot::Slack::TestingChannelManager" do
        dummy = double("dummy")
        allow(ServiceBot::Slack::TestingChannelManager).to receive(:new).and_return(dummy)
        expect(subject.send(:testing_channel_manager)).to eq(dummy)
      end
    end

    context "for MS Teams" do
      let(:platform) { "ms_teams" }
      subject { described_class.new(platform, { inputs: { testing_mode: true, testing_group: {} } }, {}).config_handler }
      it "returns an instance of ServiceBot::Msteams::TestingChannelManager" do
        dummy = double("dummy")
        allow(ServiceBot::Msteams::TestingChannelManager).to receive(:new).and_return(dummy)
        expect(subject.send(:testing_channel_manager)).to eq(dummy)
      end
    end
  end

  describe "#testing_user_manager" do
    context "for Slack" do
      let(:platform) { "slack" }
      subject { described_class.new(platform, { testing_mode: true, testing_group: { channel_id: "C123", users: ["U1"] } }, {}).config_handler }
      it "returns an instance of ServiceBot::Slack::TestingUserManager" do
        dummy = double("dummy")
        allow(subject).to receive(:new_users).and_return(["new_user"])
        expect(ServiceBot::Slack::TestingUserManager).to receive(:new).with("C123", ["new_user"], nil).and_return(dummy)
        expect(subject.send(:testing_user_manager)).to eq(dummy)
      end
    end
  end

  describe "#new_users" do
    context "when current users are present" do
      let(:platform) { "slack" }
      let(:initial_config) { { testing_mode: true, testing_group: { channel_id: "C123", users: ["U1"] } } }
      subject { described_class.new(platform, initial_config, { testing_group: { users: %w[U1 U2 U1] } }).config_handler }
      it "returns the new users not already present" do
        expect(subject.send(:new_users)).to eq(["U2"])
      end
    end
  end

  describe "Portal configuration" do
    let(:platform) { "support_portal" }
    let(:portal) { double('Portal', id: 123) }
    let(:params) { { portal: portal, workspace_id: portal.id } }
    let(:initial_config) { { enabled: false, testing_mode: true, testing_group: { channel_id: "C123", users: ["U1"] } } }
    subject { described_class.new(platform, initial_config, params).config_handler }
    context "when testing mode is disabled in config" do
      it "returns the unchanged config" do
        expect(subject.call).to eq(initial_config.merge({ testing_mode: false }).with_indifferent_access)
      end
    end

    context "when testing mode is enabled in params and start_date needs to be set" do
      let(:params) { { testing_mode: true } }
      let(:initial_config) { { enabled: false, testing_mode: false, testing_group: { start_date: Time.current, end_date: nil } } }

      subject { described_class.new(platform, initial_config, params).config_handler }

      it "sets the start_date and end_date to nil" do
        allow(subject).to receive(:testing_mode_enabled?).and_return(false, true)

        result = subject.call

        expect(result[:testing_group]).to include(
                                            start_date: be_a(Time),
                                            end_date: nil
                                          )
      end
    end
    context "when testing mode is enabled in config" do
      subject { described_class.new(platform, initial_config, { testing_mode: true }).config_handler }
      context "when testing mode is newly enabled" do
        let(:initial_config) { { enabled: true, testing_mode: false, testing_group: { end_date: nil, users: ["U1"] } } }
        let(:params) { { enabled: true, testing_mode: true, testing_group: { users: ["U1"] }, portal: portal, workspace_id: portal.id } }
        subject { described_class.new(platform, initial_config, params).config_handler }

        it "returns the unchanged config" do
          allow(subject).to receive(:notify_users?).and_return(true)
          expect(subject.call).to include("enabled" => true,
                                          "testing_mode" => true,
                                          "testing_group" => hash_including(
                                            "end_date" => nil,
                                            "users" => ["U1"]
                                          ))
        end

        it "schedules activation reminder" do
          allow(subject).to receive(:update_users)
          allow(subject).to receive(:update_testing_group_in_config)
          allow(subject).to receive(:send_notifications)

          testing_config_service = instance_double(ServiceBot::Services::TestingConfigService)
          allow(subject).to receive(:testing_config_service).and_return(testing_config_service)
          expect(testing_config_service).to receive(:set_activation_reminder)
          allow(testing_config_service).to receive(:set_users_to_cache)

          expect(subject.call).to be_a(Hash)
        end
      end

      context "when testing mode was already enabled" do
        let(:initial_config) { { enabled: true, testing_mode: true, testing_group: { users: ["U1"] } } }
        let(:params) { { enabled: true, testing_mode: true, testing_group: { users: ["U1"] }, portal: portal, workspace_id: portal.id } }
        subject { described_class.new(platform, initial_config, params).config_handler }

        it "does not schedule activation reminder" do
          allow(subject).to receive(:testing_mode_enabled?).and_return(true)
          allow(subject).to receive(:update_users)
          allow(subject).to receive(:update_testing_group_in_config)

          testing_config_service = instance_double(ServiceBot::Services::TestingConfigService)
          allow(subject).to receive(:testing_config_service).and_return(testing_config_service)
          expect(testing_config_service).not_to receive(:set_activation_reminder)

          expect(subject.call).to be_a(Hash)
        end
      end
    end

    context "when testing mode is disabled in params" do
      let(:params) { { testing_mode: false, testing_group: {}, portal: portal, workspace_id: portal.id } }
      subject { described_class.new(platform, initial_config, params).config_handler }
      it "returns the unchanged config" do
        expect(subject.call).to include({ testing_mode: false })
      end
    end
  end
end
