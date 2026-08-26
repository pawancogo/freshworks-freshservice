require 'spec_helper'
RSpec.describe StringRejectionValidator do
  class StringRejectionTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute1, :attribute2, :attribute3)
    validates(:attribute2, :data_type => ({ :rules => (Array), :allow_nil => true }))
    validates(:attribute1, :string_rejection => ({ :excluded_chars => ([","]), :allow_nil => true }))
    validates(:attribute2, :string_rejection => ({ :excluded_chars => ([",", "junk", "!", "$"]), :allow_nil => true }))
    validates(:attribute3, :string_rejection => ({ :excluded_chars => ([6767]), :allow_nil => true }))
    def initialize(params_hash)
      super
      params_hash.each { |k, v| instance_variable_set("@#{k}", v) }
    end
  end
  it "attribute string invalid" do
    test = StringRejectionTestValidation.new(:attribute1 => "test,hell")
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute1 => :special_chars_present))
    expect(error_options).to(eq(:attribute1 => ({ :chars => "," })))
  end
  it "attribute array invalid" do
    test = StringRejectionTestValidation.new(:attribute2 => (["%$,test", "junk"]))
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute2 => :special_chars_present))
    expect(error_options).to(eq(:attribute2 => ({ :chars => [",", "junk", "!", "$"].join("','") })))
  end
  it "attributes with error" do
    test = StringRejectionTestValidation.new(:attribute2 => "%$,test, junk")
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:attribute2 => :datatype_mismatch))
    expect(test.error_options).to(eq(:attribute2 => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String) })))
    expect((errors.count == 1)).to(be_truthy)
  end
  it "attribute string valid" do
    test = StringRejectionTestValidation.new(:attribute1 => "junkthings")
    expect(test.valid?).to(eq(true))
  end
  it "attribute array valid" do
    test = StringRejectionTestValidation.new(:attribute2 => (["hello", "hell"]))
    expect(test.valid?).to(eq(true))
  end
  it "attribute other data type" do
    test = StringRejectionTestValidation.new(:attribute3 => 6767)
    expect(test.valid?).to(eq(true))
  end
  it "attribute nil" do
    test = StringRejectionTestValidation.new(:attribute2 => nil, :attribute1 => nil, :attribute3 => nil)
    expect(test.valid?).to(eq(true))
  end
end
