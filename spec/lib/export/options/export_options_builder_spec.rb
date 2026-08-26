require 'spec_helper'

RSpec.describe Export::Options::ExportOptionsBuilder do

 describe 'columns' do

  def get_options(options = {})
   {
    client_ip: '127.0.0.1',
    columns: [
     {
      is_default: true,
      name: "subject"
     },
     {
      is_default: false,
      label: "Custom field 1"
     }
    ],
    columns_workspace: {:display_id=>2, :name=>"IT"},
    filter_view:  {:id=>1, :is_additional_filters_applied=>false, :name=>"All Tickets"},
    filters: [
     {
      :absolute_time_filter => {},
      :date_filter => 1,
      :name => "created_at",
      :relative_time_filter => :twenty_four,
      :type => "time_filter"
     }
    ],
    format: "csv",
    is_agent_portal: true,
    workspace_id: 1
   }.merge(options)
  end


  it 'builds columns' do
   columns = described_class.new({}).build_columns
   expect(columns).to eq([])
  end

  it 'builds filters' do
   filters = described_class.new({}).build_filters
   expect(filters).to eq([])
  end

  it 'builds format' do
   format = described_class.new({}).get_format
   expect(format).to eq('csv')
  end

  it 'builds additional options' do
   additional_options = described_class.new({}).build_additional_options
   expect(additional_options).to eq({})
  end

  it 'builds excluded keys' do
   excluded_keys = described_class.new({}).excluded_keys
   expect(excluded_keys).to eq([])
  end

  it 'exclude_keys_from_options' do
   options = get_options
   actual_options = described_class.new({}).exclude_keys_from_options(options)
    expect(actual_options).to eq(options)
  end

  it 'excluded?' do
   expect(described_class.new({}).excluded?(:columns)).to eq(false)
  end

  it 'excluded?' do
   builder = described_class.new({})
   expect(builder).to receive(:excluded_keys).and_return([:columns])
   expect(builder.excluded?(:columns)).to eq(true)
  end

 end
end