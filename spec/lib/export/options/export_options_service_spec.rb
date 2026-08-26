require 'spec_helper'

RSpec.describe Export::Options::ExportOptionsService do

 describe 'validate options' do
  # before do
  #  @account.make_current
  #  @agent.make_current
  # end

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

  it 'should validate options without errors when options is empty' do
   errors = described_class.new({}).validate_options
   expect(errors).to eq({})
  end

  it 'should validate options without errors when options is empty' do
   errors = described_class.new({}).validate_options
   expect(errors).to eq({})
  end

  it 'should validate options without errors when options has all the required keys' do
   errors = described_class.new(get_options).validate_options
   expect(errors).to eq({})
  end

  it 'should validate options with errors when options doesnt not have all the required keys' do
   options = get_options
   options.delete(:columns)
   options.delete(:filters)
   options.delete(:format)
   errors = described_class.new(options).validate_options
   expected_errors = {}
   expected_errors[:missing_keys] = [:columns, :filters, :format]
   expect(errors).to eq(expected_errors)
  end

  it 'should_collect_central_options_changes? return false if options is empty' do
   expect(described_class.new({}).should_collect_central_options_changes?).to eq(false)
  end

  it 'should_collect_central_options_changes? return true if options is present' do
   expect(described_class.new(get_options).should_collect_central_options_changes?).to eq(true)
  end

  it 'should collect option changes properly if all keys are present' do
   options = get_options
   expected_central_changes = {}
   expected_central_changes[:columns] = options[:columns]
   expected_central_changes[:filters] = options[:filters]
   expected_central_changes[:format] = options[:format]
   central_changes = described_class.new(options).collect_central_options_changes
   expect(central_changes).to eq(expected_central_changes)
  end

  it 'should collect option changes properly if certain keys are not present' do
   options = get_options
   options.delete(:columns)
   expected_central_changes = {}
   expected_central_changes[:filters] = options[:filters]
   expected_central_changes[:format] = options[:format]
   central_changes = described_class.new(options).collect_central_options_changes
   expect(central_changes).to eq(expected_central_changes)
  end

 end

end