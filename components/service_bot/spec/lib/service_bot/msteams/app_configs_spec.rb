# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Msteams::AppConfigs, type: :service do
  describe '#call' do
    context 'when msteams_app is not installed' do
      it 'returns installed and ai_agent_deployed as false' do
        @account.make_current
        allow(Account.current).to receive(:msteams_app).and_return(nil)
        allow(Account.current).to receive(:channel_installation_disabled?).with(:msteams).and_return(false)
        allow(Account.current).to receive(:virtual_agent_with_esm?).and_return(true)
        allow(Account.current).to receive(:chat_ai_agent_deployed_channels).and_return(
          slack: false,
          msteams: false,
          gchat: false,
          support_portal: false
        )

        app_configs = described_class.new.call

        expect(app_configs).to include(:uninstall_in_progress, :installed, :virtual_agent_with_esm, :ai_agent_deployed)
        expect(app_configs[:installed]).to eq(false)
        expect(app_configs[:ai_agent_deployed]).to eq(false)
      end
    end

    context 'when an ai agent is deployed on msteams' do
      it 'returns ai_agent_deployed as true' do
        @account.make_current
        allow(Account.current).to receive(:msteams_app).and_return(nil)
        allow(Account.current).to receive(:chat_ai_agent_deployed_channels).and_return(
          slack: false,
          msteams: true,
          gchat: false,
          support_portal: false
        )

        app_configs = described_class.new.call

        expect(app_configs[:ai_agent_deployed]).to eq(true)
      end
    end
  end
end
