# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Account::TriggerClone, type: :worker do
  describe '#perform' do
    let(:worker) { described_class.new }
    let(:args) do
      {
        'signup_params' => {
          'user_email' => Faker::Internet.email,
          'user_name' => Faker::Name.name,
          'account_name' => 'RSpec Test',
          'account_domain' => 'rspectest',
          'locale' => 'en',
          'time_zone' => 'Perth',
          'ws_signup_params' => 'true',
          'synergy_signup' => 'true'
        },
        'options' => {
          'prod_flag_config_lists' => %w[flag_one flag_two invalid_flag],
          'source_account_id' => '1'
        },
        's3_path' => 'tmp/sandbox/1/account_clone_1.yml',
        'notify_to' => Faker::Internet.email,
        'agent_email' => Faker::Internet.email,
        'source_domain' => 'rspectest',
        'parent_account_support_v2_enabled' => 'false',
        'parent_freshid_v2_enabled' => 'true',
        'source_region' => 'us-east-1',
        'target_method' => 'trigger_cross_pod_clone_worker',
        'digest' => '36c7a0e467102e3e9daa9e0a7ec0aa2b657a9e59f45504e4ed08ecdfc3a2fc88',
        'name_prefix' => 'fdadmin_',
        'path_prefix' => nil,
        'freshops_pod' => {}
      }
    end

    before do
      allow(Account.current).to receive(:respond_to?).with('flag_one?').and_return(true)
      allow(Account.current).to receive(:respond_to?).with('flag_two?').and_return(false)
      allow(Account.current).to receive(:respond_to?).with('invalid_flag?').and_return(false)
      allow(CloudAdapter::Storage).to receive(:read).and_return("---\n:some_key: some_value\n")
    end

    it 'filters prod_flag_config_lists based on enabled features' do
      allow(worker).to receive(:import_clone_diff) do |_signup_params, _diff_hash, _notify_to, _agent_email, options, *|
        expect(options[:prod_flag_config_lists]).to eq(['flag_one'])
      end

      worker.perform(args)
    end

    it 'run worker perform when prod_flag_config_lists is nil' do
      options = args['options']
      options[:prod_flag_config_lists] = nil
      worker.filter_flag_configs(options)
      expect(options[:prod_flag_config_lists]).to eq(nil)
    end

    it 'run worker perform when options is nil' do
      args['options'] = nil
      options = worker.filter_flag_configs(args['options'])
      expect(options).to eq(nil)
    end
  end
end
