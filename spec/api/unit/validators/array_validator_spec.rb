require 'spec_helper'
class ArrayValidatorSpec < MockTestValidation
  include(ActiveModel::Validations)
  attr_accessor(:emails, :domains, :attributes, :multi_error, :nested_array_level2, :nested_array_level3)
  validates(:emails, :array => ({ :custom_format => ({ :with => (ApiConstants::EMAIL_REGEX), :allow_nil => true, :accepted => :"valid email address" }) }))
  validates(:domains, :array => ({ :data_type => ({ :rules => (String), :allow_blank => true }) }))
  validates(:attributes, :array => ({ :custom_numericality => true }))
  validates(:multi_error, :data_type => ({ :rules => (Array) }), :array => ({ :data_type => ({ :rules => (String), :allow_blank => true }) }), :allow_blank => true)
  validates(:nested_array_level2, :data_type => ({ :rules => (Array) }), :array => ({ :data_type => ({ :rules => (Array) }), :array => ({ :custom_numericality => ({ :only_integer => true, :greater_than => 0 }) }) }))
  validates(:nested_array_level3, :data_type => ({ :rules => (Array) }), :array => ({ :data_type => ({ :rules => (Array) }), :array => ({ :data_type => ({ :rules => (Array) }), :array => ({ :custom_numericality => ({ :only_integer => true, :greater_than => 0 }) }) }) }))
end

RSpec.describe ArrayValidator do
  it "array allow nil blank" do
    test = ArrayValidatorSpec.new
    test.emails = [nil, nil]
    test.domains = ["", ""]
    test.attributes = [1]
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "array invalid values" do
    test = ArrayValidatorSpec.new
    test.emails = [1, 2]
    test.domains = [1, 2]
    test.attributes = [1]
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    expect(errors).to(eq(:emails => :invalid_format, :domains => :datatype_mismatch))
    expect(test.error_options).to(eq(:emails => ({ :accepted => :"valid email address", :nested_field => "[0]" }), :domains => ({ :expected_data_type => (String), :nested_field => "[0]" }), :attributes => ({})))
  end
  it "array valid values" do
    test = ArrayValidatorSpec.new
    test.emails = ["a@b.com", "c@d.com"]
    test.domains = ["test", "rest"]
    test.attributes = [1]
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "array disallow nil" do
    test = ArrayValidatorSpec.new
    test.attributes = [nil]
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    expect(errors).to(eq(:attributes => :datatype_mismatch))
    expect(test.error_options).to(eq(:attributes => ({ :expected_data_type => :Number, :code => :datatype_mismatch, :nested_field => "[0]" })))
  end
  it "attribute with errors" do
    test = ArrayValidatorSpec.new
    test.multi_error = "Junk String"
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    expect(errors).to(eq(:multi_error => :datatype_mismatch))
    expect(test.error_options).to(eq(:multi_error => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String) })))
    expect((errors.count == 1)).to(be_truthy)
  end
  it "array invalid values till level1" do
    test = ArrayValidatorSpec.new
    test.nested_array_level2 = [[1, 2], [1, 2], [1, -2], [1, 2]]
    expect(test.valid?).to be_falsey
    errors = test.errors.to_h
    expect(errors).to(eq(:nested_array_level2 => :datatype_mismatch))
    expect(test.error_options).to(eq(:nested_array_level2 => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :code => :invalid_value, :nested_field => "[2][1]" })))
  end
  it "array invalid values till level2" do
    test = ArrayValidatorSpec.new
    test.nested_array_level3 = [[[1, 2], [1, 2], [1, 20], [1, 2]], [[1, 2], [1, 2], [-1, 2], [1, 2]], [[1, 2], [1, 2], [1, 2], [1, 100]]]
    expect(test.valid?).to be_falsey
    errors = test.errors.to_h
    expect(errors).to(eq(:nested_array_level3 => :datatype_mismatch))
    expect(test.error_options).to(eq(:nested_array_level3 => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :code => :invalid_value, :nested_field => "[1][2][0]" })))
  end
end
