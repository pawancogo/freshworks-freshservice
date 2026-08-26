# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Export::Options::Agent::Service do
  it 'should export options' do
    params = {
      exported_fields: {"First Name" => "first_name"},
      all_agents: false
    }

    allow(Account)
    .to receive(:current)
         .and_return(account)
    allow(account)
    .to receive(:er_agent_export_audit_log?)
         .and_return(true)

    expected_options = {columns: [{is_default: true, label: "First Name", name: "first_name"}], filters: [{all_agents: false}], format: "csv", workspace_id: 1, client_ip: nil}

    options = described_class.build_options(params)
    expect(options).to eq(expected_options)
  end

  it 'should return empty options when flag is not enabled' do
    allow(Account)
    .to receive(:current)
         .and_return(account)
    allow(account)
    .to receive(:er_agent_export_audit_log?)
         .and_return(false)
    options = described_class.build_options({})
    expect(options).to eq({})
  end

  it '#push_to_central_v2?' do
    allow(Account)
    .to receive(:current)
         .and_return(account)
    allow(account)
    .to receive(:er_agent_export_audit_log?)
         .and_return(true)
    expect(described_class.new({}).push_to_central_v2?).to eq(true)
  end

  it 'catch exception when nil is passed and return empty hash' do
    allow(Account)
    .to receive(:current)
         .and_return(account)
    allow(account)
    .to receive(:er_agent_export_audit_log?)
         .and_return(true)
    expect(described_class.build_options(nil)).to eq({})
  end

  it 'should return additional keys' do
    additional_keys = [:workspace_id]
    expect(described_class.new({}).additional_keys).to eq(additional_keys)
  end
end
