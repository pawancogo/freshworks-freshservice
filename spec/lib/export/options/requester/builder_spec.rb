# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Export::Options::Requester::Builder do
  it 'should build export options' do
    params = {
      exported_fields: {"First Name" => "first_name"},
      all_contacts: false
    }

    expected_options = {columns: [{is_default: true, label: "First Name", name: "first_name"}], filters: [{all_contacts: false}], format: "csv", workspace_id: 1, client_ip: nil}

    builder = described_class.new(params)
    options = builder.build_export_options
    expect(options).to eq(expected_options)
  end
end
