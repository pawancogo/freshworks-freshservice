# frozen_string_literal: true

require 'rails_helper'

RSpec::describe Seeds::Account::TimeTrackingConfigs, type: :model do
  let(:time_tracking_config_class) { described_class.new }

  describe '#seed', account_mode: :msp do
    it 'should seed the default time tracking configs in the account' do
      time_tracking_config_class.seed
      expect(::Config.time_tracking_config.keys).to eq([:time_sheet_configs, :ticket_time_entry_configs])
    end

    it 'should seed itil_modules configs for the msp account if itil_modules enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      time_tracking_config_class.seed
      expect(::Config.time_tracking_config.keys).to eq([:time_sheet_configs, :ticket_time_entry_configs, :problem_time_entry_configs, :change_time_entry_configs, :release_time_entry_configs])
    end

    it 'should throw error if the saving is failed' do
      ::Config.time_tracking&.destroy
      config = ::Config.new
      allow(::Config).to receive(:time_tracking=).and_raise(ActiveRecord::RecordInvalid.new(config))
      time_tracking_config_class.seed
      expect(::Config.time_tracking_config).to eq(nil)
    end
  end
end
