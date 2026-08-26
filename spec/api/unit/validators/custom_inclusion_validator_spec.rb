require 'spec_helper'

RSpec.describe CustomInclusionValidator do
  class CustomInclusionTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute1, :attribute2, :attribute3, :allow_string_param, :attribute4, :multi_error, :range_attr)
    validates(:attribute1, :custom_inclusion => ({ :in => ([1, 2]), :message => "attribute1_invalid", :allow_nil => true }))
    validates(:attribute2, :custom_inclusion => ({ :in => ([1, 2]), :required => true }))
    validates(:attribute3, :custom_inclusion => ({ :in => ([1, 2]), :exclude_list => true, :allow_blank => true }))
    validates(:attribute4, :custom_inclusion => ({ :in => ([1, 2]), :ignore_string => :allow_string_param, :allow_blank => true }))
    validates(:multi_error, :custom_numericality => ({ :allow_nil => true }))
    validates(:multi_error, :custom_inclusion => ({ :in => ([8, 9]), :allow_nil => true }))
    validates(:range_attr, :custom_inclusion => ({ :in => ([("a".."d")]), :allow_nil => true }))
  end
  it "range attr does not include covered attributes" do
    test = CustomInclusionTestValidation.new
    test.attribute2 = 1
    test.range_attr = "cc"
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:range_attr => :not_included))
    expect(error_options).to(eq(:range_attr => ({ :list => "a..d" }), :attribute2 => ({})))
  end
  it "custom message" do
    test = CustomInclusionTestValidation.new
    test.attribute1 = 3
    test.attribute2 = 1
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute1 => "attribute1_invalid"))
    expect(error_options).to(eq(:attribute1 => ({ :list => "1,2" }), :attribute2 => ({})))
  end
  it "attribute not defined" do
    test = CustomInclusionTestValidation.new
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute2 => :not_included))
    expect(error_options).to(eq(:attribute2 => ({ :list => "1,2", :code => :missing_field })))
  end
  it "attribute defined" do
    test = CustomInclusionTestValidation.new
    test.attribute2 = 4
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute2 => :not_included))
    expect(error_options).to(eq(:attribute2 => ({ :list => "1,2" })))
  end
  it "exclude list option present" do
    test = CustomInclusionTestValidation.new
    test.attribute2 = 1
    test.attribute3 = 4
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute3 => :not_included))
  end
  it "disallow nil" do
    test = CustomInclusionTestValidation.new
    test.attribute2 = nil
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute2 => :not_included))
    expect(error_options).to(eq(:attribute2 => ({ :list => "1,2" })))
  end
  it "allow nil and blank" do
    test = CustomInclusionTestValidation.new
    test.attribute1 = nil
    test.attribute2 = 2
    test.attribute3 = ""
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "valid values" do
    test = CustomInclusionTestValidation.new
    test.attribute1 = 1
    test.attribute2 = 1
    test.attribute3 = 2
    test.attribute4 = "2"
    test.allow_string_param = true
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "invalid values" do
    test = CustomInclusionTestValidation.new
    test.attribute1 = 3
    test.attribute3 = 2
    test.attribute4 = "2"
    test.allow_string_param = false
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute1 => "attribute1_invalid", :attribute2 => :not_included, :attribute4 => :not_included))
    expect(error_options).to(eq(:attribute1 => ({ :list => "1,2" }), :attribute2 => ({ :list => "1,2", :code => :missing_field }), :attribute3 => ({}), :attribute4 => ({ :list => "1,2" })))
  end
  it "attributes with errors" do
    test = CustomInclusionTestValidation.new
    test.attribute2 = 1
    test.multi_error = "78"
    expect(test.valid?).to(eq(false))
    expect((test.errors.to_h.keys.count == 1)).to(be_truthy)
    expect(test.errors.to_h).to(eq(:multi_error => :datatype_mismatch))
    expect(test.error_options).to(eq(:attribute2 => ({}), :multi_error => ({ :expected_data_type => :Number, :prepend_msg => :input_received, :given_data_type => (String), :code => :datatype_mismatch })))
  end
end
