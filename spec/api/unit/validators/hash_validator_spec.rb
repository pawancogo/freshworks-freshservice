require 'spec_helper'

RSpec.describe HashValidator do
  class HashTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:id, :nested_hash_level1, :nested_hash_level2, :nested_hash_level3)
    validates(:id, :custom_numericality => ({ :only_integer => true, :greater_than => 0 }))
    validates(:nested_hash_level1, :data_type => ({ :rules => (Hash) }), :hash => ({ :level1_data => ({ :custom_numericality => ({ :only_integer => true, :greater_than => 0 }) }) }))
    validates(:nested_hash_level2, :data_type => ({ :rules => (Hash) }), :hash => ({ :level1_data => ({ :data_type => ({ :rules => (Hash) }), :hash => ({ :level2_data => ({ :custom_numericality => ({ :only_integer => true, :greater_than => 0 }) }) }) }) }))
    validates(:nested_hash_level3, :data_type => ({ :rules => (Hash) }), :hash => ({ :level1_data => ({ :data_type => ({ :rules => (Hash) }), :hash => ({ :level2_data => ({ :data_type => ({ :rules => (Hash) }), :hash => ({ :level3_data => ({ :custom_numericality => ({ :only_integer => true, :greater_than => 0 }) }) }) }) }) }) }))
  end
  it "normal attribute should get validated upon correct value" do
    test = HashTestValidation.new
    test.id = 2
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "normal attribute should not get validated upon incorrect value" do
    test = HashTestValidation.new
    test.id = -2
    expect(test.valid?).to be_falsey
    expect_error = { :id => :datatype_mismatch }
    expect(test.errors.to_h).to(eq(expect_error))
    expected_error_options = { :id => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :code => :invalid_value }) }
    expect(test.error_options).to(eq(expected_error_options))
  end
  it "hash invalid values for normal attribute should show proper error" do
    test = HashTestValidation.new
    test.id = "test_invalid_value"
    expect(test.valid?).to be_falsey
    expect_error = { :id => :datatype_mismatch }
    expect(test.errors.to_h).to(eq(expect_error))
    expected_error_options = { :id => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :prepend_msg => :input_received, :given_data_type => (String), :code => :datatype_mismatch }) }
    expect(test.error_options).to(eq(expected_error_options))
  end
  it "hash invalid values for nested hash level1 should show proper error" do
    test = HashTestValidation.new
    test.nested_hash_level1 = { :level1_data => -1 }
    expect(test.valid?).to be_falsey
    expect_error = { :nested_hash_level1 => :datatype_mismatch }
    expect(test.errors.to_h).to(eq(expect_error))
    expected_error_options = { :nested_hash_level1 => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :nested_field => :level1_data, :code => :invalid_value }) }
    expect(test.error_options).to(eq(expected_error_options))
  end
  it "hash invalid values for nested hash level2 should show proper error" do
    test = HashTestValidation.new
    test.nested_hash_level2 = { :level1_data => ({ :level2_data => -1 }) }
    expect(test.valid?).to be_falsey
    expect_error = { :nested_hash_level2 => :datatype_mismatch }
    expect(test.errors.to_h).to(eq(expect_error))
    expected_error_options = { :nested_hash_level2 => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :nested_field => "level1_data.level2_data", :code => :invalid_value }) }
    expect(test.error_options).to(eq(expected_error_options))
  end
  it "hash invalid values for nested hash level3 should show proper error" do
    test = HashTestValidation.new
    test.nested_hash_level3 = { :level1_data => ({ :level2_data => ({ :level3_data => -1 }) }) }
    expect(test.valid?).to be_falsey
    expect_error = { :nested_hash_level3 => :datatype_mismatch }
    expect(test.errors.to_h).to(eq(expect_error))
    expected_error_options = { :nested_hash_level3 => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :nested_field => "level1_data.level2_data.level3_data", :code => :invalid_value }) }
    expect(test.error_options).to(eq(expected_error_options))
  end
  it "hash invalid values for mutile nested data should show all errors" do
    test = HashTestValidation.new
    test.nested_hash_level1 = { :level1_data => -1 }
    test.nested_hash_level2 = { :level1_data => ({ :level2_data => -1 }) }
    test.nested_hash_level3 = { :level1_data => ({ :level2_data => ({ :level3_data => -1 }) }) }
    expect(test.valid?).to be_falsey
    p("####\n #{test.errors.to_h} , \n #{test.error_options}")
    expect_error = { :nested_hash_level1 => :datatype_mismatch, :nested_hash_level2 => :datatype_mismatch, :nested_hash_level3 => :datatype_mismatch }
    expect(test.errors.to_h).to(eq(expect_error))
    expected_error_options = { :nested_hash_level1 => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :nested_field => :level1_data, :code => :invalid_value }), :nested_hash_level2 => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :nested_field => "level1_data.level2_data", :code => :invalid_value }), :nested_hash_level3 => ({ :expected_data_type => (TestErrorConstant::DATA_TYPE_POSITIVE_INTEGER), :nested_field => "level1_data.level2_data.level3_data", :code => :invalid_value }) }
    expect(test.error_options).to(eq(expected_error_options))
  end
end
