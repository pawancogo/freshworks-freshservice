# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Problem::FormService::DefaultFieldsTemplateBuilder, type: :feature do
  let(:overriden_fields) { {} }
  let(:config) { double('FormservModuleConfiguration') }
  let(:configs_relation) { double('Account::Configs') }
  let(:account) { double('Account', features_included?: false, id: 1) }

  before do
    allow(account).to receive(:formserv_module_configuration_from_cache).and_return(config)
    allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
    allow(account).to receive(:configs).and_return(configs_relation)
    allow(configs_relation).to receive(:find_by).with(config_type: ::Config::TYPES[:workload_management]).and_return(nil)
    allow(Account).to receive(:current).and_return(account)
    allow(config).to receive(:write_mode_formserv_only?).and_return(true)
  end

  subject(:builder) { described_class.new(overriden_fields: overriden_fields) }

  describe 'class hierarchy' do
    it 'inherits from Itil::FormFields::DefaultFieldsTemplateBuilder' do
      expect(described_class.superclass).to eq(Itil::FormFields::DefaultFieldsTemplateBuilder)
    end
  end

  describe '#default_fields_list' do
    it 'returns 14 default field configurations' do
      list = builder.send(:default_fields_list)
      expect(list.length).to eq(14)
    end

    it 'includes all expected fields in order' do
      list = builder.send(:default_fields_list)
      expected_names = %w[
        workspace_id subject impact category description requester
        status priority group agent department
        planned_start_date planned_end_date planned_effort
      ]
      expect(list.map { |f| f[:name] }).to eq(expected_names)
    end
  end

  describe '#default_fields_config_override' do
    subject(:overrides) { builder.send(:default_fields_config_override) }

    it 'defines overrides for workspace_id at position 1' do
      expect(overrides[:workspace_id][:position]).to eq(1)
    end

    it 'defines overrides for requester at position 2' do
      expect(overrides[:requester]).to include(position: 2, description: 'Problem Requester')
    end

    it 'defines overrides for subject with label Title at position 3' do
      expect(overrides[:subject]).to include(position: 3, label: 'Title', description: 'Problem title')
    end

    it 'defines overrides for description at position 4' do
      expect(overrides[:description]).to include(position: 4, description: 'Problem description')
    end

    it 'defines overrides for status at position 5 with choices' do
      expect(overrides[:status][:position]).to eq(5)
      expect(overrides[:status][:choices]).to be_an(Array)
    end

    it 'defines overrides for priority at position 6 with choices' do
      expect(overrides[:priority][:position]).to eq(6)
      expect(overrides[:priority][:choices]).to be_an(Array)
    end

    it 'defines overrides for impact at position 7 with choices' do
      expect(overrides[:impact][:position]).to eq(7)
      expect(overrides[:impact][:choices]).to be_an(Array)
    end

    it 'defines overrides for group with api_name problem_group' do
      expect(overrides[:group]).to include(position: 8, api_name: 'problem_group')
    end

    it 'defines overrides for agent at position 9' do
      expect(overrides[:agent]).to include(position: 9, description: 'Problem Owner')
    end

    it 'defines overrides for department at position 10' do
      expect(overrides[:department][:position]).to eq(10)
    end

    it 'defines overrides for category at position 11' do
      expect(overrides[:category]).to include(position: 11, description: 'Problem Category')
    end

    it 'defines overrides for planned_start_date at position 12' do
      expect(overrides[:planned_start_date][:position]).to eq(12)
    end

    it 'defines overrides for planned_end_date at position 13' do
      expect(overrides[:planned_end_date][:position]).to eq(13)
    end

    it 'defines overrides for planned_effort at position 14' do
      expect(overrides[:planned_effort][:position]).to eq(14)
    end

    context 'when workload management is disabled via get_wlm_config and configs' do
      it 'sets planned WLM fields visible to a falsey value' do
        expect(overrides[:planned_start_date][:visible]).to be_falsey
        expect(overrides[:planned_end_date][:visible]).to be_falsey
        expect(overrides[:planned_effort][:visible]).to be_falsey
      end
    end

    context 'when workload management is enabled via get_wlm_config' do
      before { allow(account).to receive(:get_wlm_config).and_return({ enabled: true }) }

      it 'sets planned WLM fields visible to true' do
        expect(overrides[:planned_start_date][:visible]).to be true
        expect(overrides[:planned_end_date][:visible]).to be true
        expect(overrides[:planned_effort][:visible]).to be true
      end
    end

    context 'when workload management is enabled only via Config record' do
      let(:wlm_config_record) { Struct.new(:config).new({ enabled: true }) }

      before do
        allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
        allow(configs_relation).to receive(:find_by)
          .with(config_type: ::Config::TYPES[:workload_management])
          .and_return(wlm_config_record)
      end

      it 'sets planned WLM fields visible to true' do
        expect(overrides[:planned_start_date][:visible]).to be true
        expect(overrides[:planned_end_date][:visible]).to be true
        expect(overrides[:planned_effort][:visible]).to be true
      end
    end
  end

  describe '#wlm_config_enabled?' do
    it 'is true when get_wlm_config has enabled: true' do
      allow(account).to receive(:get_wlm_config).and_return({ enabled: true })
      expect(builder.send(:wlm_config_enabled?)).to be true
    end

    it 'is true when get_wlm_config is disabled but workload_management Config is enabled' do
      wlm_config_record = Struct.new(:config).new({ enabled: true })
      allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
      allow(configs_relation).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(wlm_config_record)
      expect(builder.send(:wlm_config_enabled?)).to be true
    end

    it 'is false when get_wlm_config and stored Config are disabled' do
      wlm_config_record = Struct.new(:config).new({ enabled: false })
      allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
      allow(configs_relation).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(wlm_config_record)
      expect(builder.send(:wlm_config_enabled?)).to be false
    end

    it 'is false when get_wlm_config is disabled and no Config row exists' do
      allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
      allow(configs_relation).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(nil)
      expect(builder.send(:wlm_config_enabled?)).to be_falsey
    end

    it 'is false when get_wlm_config is missing :enabled and Config is absent' do
      allow(account).to receive(:get_wlm_config).and_return({})
      allow(configs_relation).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(nil)
      expect(builder.send(:wlm_config_enabled?)).to be_falsey
    end

    it 'is false when workload_management row exists but serialized config is nil' do
      wlm_config_record = Struct.new(:config).new(nil)
      allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
      allow(configs_relation).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(wlm_config_record)
      expect(builder.send(:wlm_config_enabled?)).to be_falsey
    end

    it 'is false when Config hash is present but enabled is nil' do
      wlm_config_record = Struct.new(:config).new({ enabled: nil })
      allow(account).to receive(:get_wlm_config).and_return({ enabled: false })
      allow(configs_relation).to receive(:find_by)
        .with(config_type: ::Config::TYPES[:workload_management])
        .and_return(wlm_config_record)
      expect(builder.send(:wlm_config_enabled?)).to be_falsey
    end

    it 'memoizes the result' do
      call_count = 0
      allow(account).to receive(:get_wlm_config) do
        call_count += 1
        { enabled: true }
      end
      expect(builder.send(:wlm_config_enabled?)).to be true
      expect(builder.send(:wlm_config_enabled?)).to be true
      expect(call_count).to eq(1)
    end
  end
end
