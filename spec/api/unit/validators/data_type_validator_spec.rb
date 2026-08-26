require 'spec_helper'

RSpec.describe DataTypeValidator do
  class DataTypeTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:array, :hash, :allow_unset_param, :allow_string_param, :required_param, :allow_string_boolean, :boolean, :multi_error, :set_boolean)
    validates(:multi_error, :required => true)
    validates(:allow_unset_param, :data_type => ({ :rules => (String), :allow_unset => true }))
    validates(:required_param, :data_type => ({ :rules => (Array), :required => true }))
    validates(:array, :multi_error, :data_type => ({ :rules => (Array), :allow_nil => false, :allow_unset => true }))
    validates(:hash, :data_type => ({ :rules => (Hash), :allow_nil => false, :allow_unset => true }))
    validates(:boolean, :data_type => ({ :rules => "Boolean", :allow_nil => true }))
    validates(:allow_string_boolean, :data_type => ({ :rules => "Boolean", :ignore_string => :allow_string_param, :allow_nil => true }))
    validates(:set_boolean, :data_type => ({ :rules => "Boolean", :allow_unset => true }))
  end
  it "disallow nil" do
    test = DataTypeTestValidation.new
    test.hash = nil
    test.array = nil
    test.required_param = [1, 2, 3]
    test.multi_error = [1, 2]
    expect(test.valid?).to(eq(false))
    errors = [test.errors.to_h.sort, test.error_options.to_h.sort]
    expect(errors).to(eq([{ :hash => :datatype_mismatch, :array => :datatype_mismatch }.sort, { :hash => ({ :expected_data_type => "key/value pair", :given_data_type => "Null", :prepend_msg => :input_received }), :array => ({ :expected_data_type => (Array), :given_data_type => "Null", :prepend_msg => :input_received }), :multi_error => ({}), :required_param => ({}) }.sort]))
  end
  it "valid values" do
    test = DataTypeTestValidation.new
    test.allow_string_param = true
    test.array = [1, 2]
    test.multi_error = [1, 2]
    test.hash = { :a => 1 }
    test.boolean = true
    test.required_param = [1, 2, 3]
    test.allow_string_boolean = "false"
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "allow nil" do
    test = DataTypeTestValidation.new
    test.multi_error = [1, 2]
    test.hash = { :a => 1 }
    test.boolean = nil
    test.required_param = [1, 2, 3]
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "allow unset invalid" do
    test = DataTypeTestValidation.new
    test.allow_string_param = true
    test.allow_unset_param = nil
    test.multi_error = [1, 2]
    test.boolean = true
    test.required_param = [1, 2, 3]
    test.allow_string_boolean = "false"
    expect(test.valid?).to(eq(false))
    expect(test.errors.to_h).to(eq(:allow_unset_param => :datatype_mismatch))
    expect(test.error_options.to_h).to(eq(:allow_unset_param => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => "Null", :prepend_msg => :input_received }), :boolean => ({}), :allow_string_boolean => ({}), :multi_error => ({}), :required_param => ({})))
  end
  it "attributes multiple error" do
    test = DataTypeTestValidation.new
    test.hash = { :o => 9 }
    test.required_param = [1, 2, 3]
    expect(test.valid?).to(eq(false))
    expect((test.errors.count == 1)).to(be_truthy)
    expect(test.errors.to_h).to(eq(:multi_error => :missing_field))
  end
  it "valid values invalid" do
    test = DataTypeTestValidation.new
    test.allow_string_param = false
    test.array = { 1 => 2 }
    test.hash = [1, 2, 3]
    test.boolean = "true"
    test.allow_string_boolean = "false"
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h.sort
    error_options = test.error_options.to_h.sort
    expect(errors).to(eq({ :array => :datatype_mismatch, :hash => :datatype_mismatch, :boolean => :datatype_mismatch, :allow_string_boolean => :datatype_mismatch, :multi_error => :missing_field, :required_param => :datatype_mismatch }.sort))
    expect(error_options).to(eq({ :allow_string_boolean => ({ :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => (String) }), :array => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => "key/value pair" }), :boolean => ({ :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => (String) }), :hash => ({ :expected_data_type => "key/value pair", :prepend_msg => :input_received, :given_data_type => (Array) }), :multi_error => ({ :code => :missing_field }), :required_param => ({ :expected_data_type => (Array), :code => :missing_field }) }.sort))
  end
  it "allow unset" do
    test = DataTypeTestValidation.new
    test.set_boolean = nil
    test.array = [1, 2]
    test.multi_error = [1, 2]
    test.hash = { :a => 1 }
    test.boolean = true
    test.required_param = [1, 2, 3]
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h.sort
    error_options = test.error_options.to_h.sort
    expect(errors).to(eq({ :set_boolean => :datatype_mismatch }.sort))
    expect(error_options).to(eq({ :set_boolean => ({ :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => "Null", :prepend_msg => :input_received }), :boolean => ({}), :array => ({}), :hash => ({}), :multi_error => ({}), :required_param => ({}) }.sort))
  end
end
