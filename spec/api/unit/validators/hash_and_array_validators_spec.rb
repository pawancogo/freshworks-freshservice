require 'spec_helper'
class HashAndArrayValidatorsTest < MockTestValidation
  include(ActiveModel::Validations)
  attr_accessor(:nested_hash_within_array, :nested_array_within_hash)
  validates(:nested_array_within_hash, :data_type => ({ :rules => (Hash) }), :hash => ({ :level1_data => ({ :data_type => ({ :rules => (Array) }), :array => ({ :custom_numericality => ({ :only_integer => true, :greater_than => 0 }) }) }) }))
  validates(:nested_hash_within_array, :data_type => ({ :rules => (Array) }), :array => ({ :data_type => ({ :rules => (Hash) }), :hash => ({ :level2_data => ({ :custom_numericality => ({ :only_integer => true, :greater_than => 0 }) }) }) }))
end

RSpec.describe HashAndArrayValidatorsTest do
  it "invalid values for nested array within nested hash should show proper error" do
    test = HashAndArrayValidatorsTest.new
    test.nested_array_within_hash = { :level1_data => ([1, 2, 4, 3, 6, 3, -23, 1, 2658, 23, 54]) }
    expect(test.valid?).to be_falsey
    expect_error = { :nested_array_within_hash => :datatype_mismatch }
    expect(test.errors.to_h).to(eq(expect_error))
    expected_error_options = { :nested_array_within_hash => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :nested_field => "level1_data[6]", :code => :invalid_value }) }
    expect(test.error_options).to(eq(expected_error_options))
  end
  it "invalid values for nested hash within nested array should show proper error" do
    test = HashAndArrayValidatorsTest.new
    test.nested_hash_within_array = [{ :level2_data => 7 }, { :level2_data => 2 }, { :level2_data => -8 }, { :level2_data => 14 }, { :level2_data => 1 }, { :level2_data => 2 }, { :level2_data => 69 }]
    expect(test.valid?).to be_falsey
    expect_error = { :nested_hash_within_array => :datatype_mismatch }
    expect(test.errors.to_h).to(eq(expect_error))
    expected_error_options = { :nested_hash_within_array => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :nested_field => "[2].level2_data", :code => :invalid_value }) }
    expect(test.error_options).to(eq(expected_error_options))
  end
end
