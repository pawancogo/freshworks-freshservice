require 'spec_helper'
RSpec.describe FilterValidation do
  it "valid" do
    filter = FilterValidation.new(:page => 1, :per_page => 2)
    expect(filter.valid?).to(eq(true))
  end
  it "nil" do
    filter = FilterValidation.new(:page => nil, :per_page => nil)
    expect(filter.valid?).to(eq(false))
    error = filter.errors.full_messages
    expect(error.include?("Page datatype_mismatch")).to(eq(true))
    expect(error.include?("Per page per_page_invalid")).to(eq(true))
    expect(filter.error_options).to(eq(:page => ({ :expected_data_type => :"Positive Integer", :prepend_msg => :input_received, :given_data_type => "Null", :code => :datatype_mismatch }), :per_page => ({ :expected_data_type => :"Positive Integer", :prepend_msg => :input_received, :given_data_type => "Null", :max_value => 100, :code => :datatype_mismatch })))
  end
end
