require 'spec_helper'
RSpec.describe ParamsHelper do
  it "assign and clean params with false values" do
    params_hash = { :modified => :existing, :altered => :current }
    controller_params = { :modified => false, :altered => false }
    ParamsHelper.assign_and_clean_params(params_hash, controller_params)
    expect(controller_params).to(eq(:existing => false, :current => false))
  end
  it "clean params" do
    controller_params = { :a => 1, :b => 2 }
    params_to_be_deleted = [:a, :c]
    ParamsHelper.clean_params(params_to_be_deleted, controller_params)
    expect(controller_params).to(eq(:b => 2))
  end

  it 'unescapes html keys in request param value for & character in string' do
    params_hash = {cf_test_dropdown: 'Test&1'}.with_indifferent_access
    values_in_array_to_be_sanitized = ['cf_test_dropdown']
    ParamsHelper.unescape_html_keys_in_request_params_for(values_in_array_to_be_sanitized, params_hash)
    expect(params_hash).to(eq({cf_test_dropdown: 'Test&amp;1'}.with_indifferent_access))
  end

  it 'unescapes html keys in request param value for < character in string' do
    params_hash = {cf_test_dropdown: 'Test<1'}.with_indifferent_access
    values_in_array_to_be_sanitized = ['cf_test_dropdown']
    ParamsHelper.unescape_html_keys_in_request_params_for(values_in_array_to_be_sanitized, params_hash)
    expect(params_hash).to(eq({cf_test_dropdown: 'Test&lt;1'}.with_indifferent_access))
  end

  it 'unescapes html keys in request param value for > character in string' do
    params_hash = {cf_test_dropdown: 'Test>1'}.with_indifferent_access
    values_in_array_to_be_sanitized = ['cf_test_dropdown']
    ParamsHelper.unescape_html_keys_in_request_params_for(values_in_array_to_be_sanitized, params_hash)
    expect(params_hash).to(eq({cf_test_dropdown: 'Test&gt;1'}.with_indifferent_access))
  end

  it 'unescapes html keys in request params value for &<> character in array' do
    params_hash = {msf_test_multidropdown: ['Test&1', 'Test<2', 'Test>3']}.with_indifferent_access
    values_in_array_to_be_sanitized = ['msf_test_multidropdown']
    ParamsHelper.unescape_html_keys_in_request_params_for(values_in_array_to_be_sanitized, params_hash)
    expect(params_hash).to(eq({msf_test_multidropdown: ['Test&amp;1', 'Test&lt;2', 'Test&gt;3']}.with_indifferent_access))
  end

  it 'should not unescape html keys in request params value for integer' do
    params_hash = {cf_test_number: 1}.with_indifferent_access
    values_in_array_to_be_sanitized = ['cf_test_number']
    ParamsHelper.unescape_html_keys_in_request_params_for(values_in_array_to_be_sanitized, params_hash)
    expect(params_hash).to(eq({cf_test_number: 1 }.with_indifferent_access))
  end

  it 'should unescape html keys in request params only for value present' do
    params_hash = {cf_test_dropdown: 'Test&1'}.with_indifferent_access
    values_in_array_to_be_sanitized = %w(msf_test_multidropdown cf_test_dropdown)
    ParamsHelper.unescape_html_keys_in_request_params_for(values_in_array_to_be_sanitized, params_hash)
    expect(params_hash).to(eq({cf_test_dropdown: 'Test&amp;1' }.with_indifferent_access))
  end

  it 'converts lookup values to ids for Helpdesk::Ticket' do
    item = Helpdesk::Ticket.new
    ticket_field_double = double('Helpdesk::TicketField')
    custom_fields = { field_name: 'value' }
    allow(ParamsHelper).to receive(:all_lookup_fields).and_return({ field_name: ticket_field_double})
    allow(ticket_field_double).to receive(:bo_lookup?).and_return(false)
    allow(ticket_field_double).to receive(:data_source).and_return('users')
    allow(item.workspace).to receive(:memoized_ticket_multi_lookup_fields).and_return({ field_name: ticket_field_double })
    allow(ParamsHelper).to receive(:datasource_choice_list).and_return([1])
    result = ParamsHelper.convert_lookup_values_to_ids(item, custom_fields)
    expect(result[:field_name]).to eq([1])
  end
  it 'converts lookup values to ids for Invalid entity' do
    item = Cmdb::Location.new
    custom_fields = { field_name: 'value' }
    result = ParamsHelper.convert_lookup_values_to_ids(item, custom_fields)
    expect(result).to eq(nil)
  end
end
