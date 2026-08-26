# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.shared_examples 'vendor index action' do
  it('index') do
    get(:index, controller_params)
    assert_response(200)
  end
  it('index for listing vendors') do
    vendor_array = Account.current.itil_vendors.all
    get(:index, controller_params)
    assert_response(200)
    match_json(vendor_index_pattern(vendor_array))
  end
end
