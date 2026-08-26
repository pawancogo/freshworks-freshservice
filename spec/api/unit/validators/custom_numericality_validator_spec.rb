require 'spec_helper'

RSpec.describe CustomNumericalityValidator do
  class CustomNumericalityTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute1, :attribute2, :attribute3, :attribute4, :attribute5, :allow_string_param, :multi_error, :attribute6)
    validates(:multi_error, :data_type => ({ :rules => (Integer), :allow_nil => true }))
    validates(:multi_error, :custom_numericality => ({ :allow_nil => true, :only_integer => true, :greater_than => 0 }))
    validates(:attribute1, :custom_numericality => ({ :allow_nil => true, :only_integer => true, :greater_than => 0 }))
    validates(:attribute2, :custom_numericality => ({ :allow_nil => false, :only_integer => true, :greater_than => 0 }))
    validates(:attribute3, :custom_numericality => ({ :only_integer => true, :allow_nil => true }))
    validates(:attribute4, :custom_numericality => ({ :only_integer => true, :allow_nil => true, :custom_message => "only integers are allowed" }))
    validates(:attribute5, :custom_numericality => ({ :ignore_string => :allow_string_param, :only_integer => true, :greater_than => 0, :allow_nil => true }))
    validates(:attribute6, :custom_numericality => ({ :allow_nil => true, :only_integer => true, :greater_than_or_equal_to => 0 }))
  end
  it "disallow nil" do
    test = CustomNumericalityTestValidation.new
    test.attribute2 = nil
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute2 => :datatype_mismatch))
    expect(error_options).to(eq(:attribute2 => ({ :expected_data_type => :"Positive Integer", :prepend_msg => :input_received, :given_data_type => "Null", :code => :datatype_mismatch })))
  end
  it "allow nil" do
    test = CustomNumericalityTestValidation.new
    test.attribute1 = nil
    test.attribute2 = 2
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "valid values" do
    test = CustomNumericalityTestValidation.new
    test.attribute1 = 1
    test.attribute2 = 1
    test.attribute3 = -2
    test.attribute5 = "787"
    test.allow_string_param = true
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "attributes multiple error" do
    test = CustomNumericalityTestValidation.new
    test.attribute2 = 1
    test.multi_error = "890"
    expect(test.valid?).to(eq(false))
    expect((test.errors.count == 1)).to(be_truthy)
    expect(test.errors.to_h).to(eq(:multi_error => :datatype_mismatch))
  end
  it "grt or eq to eq pass" do
    test = CustomNumericalityTestValidation.new
    test.attribute6 = 0
    pass(test.valid?)
  end
  it "grt or eq to grt pass" do
    test = CustomNumericalityTestValidation.new
    test.attribute6 = 1
    pass(test.valid?)
  end
  it "grt or eq to less fail" do
    test = CustomNumericalityTestValidation.new
    test.attribute6 = -1
    expect(test.valid?).to(eq(false))
    expect((test.errors.count == 1)).to(be_truthy)
  end
  it "custom message" do
    test = CustomNumericalityTestValidation.new
    test.attribute2 = 1
    test.attribute4 = "909"
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute4 => "only integers are allowed"))
  end
  it "invalid values" do
    test = CustomNumericalityTestValidation.new
    test.attribute1 = -1
    test.attribute2 = -1
    test.attribute3 = "9099"
    test.attribute5 = "67"
    test.allow_string_param = false
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors.sort.to_h).to(eq({ :attribute2 => :datatype_mismatch, :attribute1 => :datatype_mismatch, :attribute3 => :datatype_mismatch, :attribute5 => :datatype_mismatch }.sort.to_h))
    expect(error_options.sort.to_h).to(eq({ :attribute2 => ({ :expected_data_type => :"Positive Integer", :code => :invalid_value }), :attribute1 => ({ :expected_data_type => :"Positive Integer", :code => :invalid_value }), :attribute3 => ({ :expected_data_type => :Integer, :prepend_msg => :input_received, :given_data_type => (String), :code => :datatype_mismatch }), :attribute5 => ({ :expected_data_type => :"Positive Integer", :prepend_msg => :input_received, :given_data_type => (String), :code => :datatype_mismatch }) }.sort.to_h))
  end
end
