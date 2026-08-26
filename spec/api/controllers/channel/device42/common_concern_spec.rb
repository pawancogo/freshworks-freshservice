# frozen_string_literal: true

require 'spec_helper'

module Channel
  module Device42
    RSpec.describe CommonConcern, type: :controller do
      let_it_be(:dummy_controller_class) do
        Class.new do
          def self.before_action(*args); end
          def self.skip_before_action(*args); end
        end
      end

      let_it_be(:controller_instance) do
        dummy_controller_class.include(described_class).new
      end

      before_all do
        @account.make_current
      end

      describe '#set_channel_api' do
        context 'MSP mode', account_mode: :msp do
          # Classification: Low Importance | Type: Happy Path | Scenario: sets channel_api flag in MSP | Impact: ensures channel API state is set
          it 'sets channel_api flag in RequestStore' do
            store = {}
            allow(RequestStore).to receive(:store).and_return(store)
            controller_instance.send(:set_channel_api)
            expect(store[:channel_api]).to be true
          end
        end

        context 'ITSM mode', account_mode: :itsm do
          # Classification: Low Importance | Type: Happy Path | Scenario: sets channel_api flag in ITSM | Impact: ensures channel API state is set
          it 'sets channel_api flag in RequestStore' do
            store = {}
            allow(RequestStore).to receive(:store).and_return(store)
            controller_instance.send(:set_channel_api)
            expect(store[:channel_api]).to be true
          end
        end
      end
    end
  end
end
