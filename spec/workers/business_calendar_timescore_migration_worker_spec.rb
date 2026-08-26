# frozen_string_literal: true
require 'rails_helper'

RSpec.describe BusinessCalendarTimescoreMigrationWorker, type: :worker do

  it { is_expected.to be_processed_in :adhoc_backend_migration }

  let(:shards) { %w[shard_1 shard_2] }
  let(:args) { { shards: shards } }

  let(:migrator_class_instance) { instance_double('BusinessHour::TimescoreMigrator') }

  before do
    allow(BusinessHour::TimescoreMigrator).to receive(:new).with(args: args).and_return(migrator_class_instance)
    allow(migrator_class_instance).to receive(:migrate_timescores)
  end

  it 'initializes and calls migrate_timescores on TimescoreMigrator' do
    described_class.new.perform(args)

    expect(BusinessHour::TimescoreMigrator).to have_received(:new).with(args: args)
    expect(migrator_class_instance).to have_received(:migrate_timescores)
  end
end
