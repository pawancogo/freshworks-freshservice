require 'spec_helper'

RSpec.describe FileSizeValidator do
  class FileValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute1, :item_size, :attribute2, :multi_error)
    validates(:multi_error, :data_type => ({ :rules => (String), :allow_nil => true }))
    validates(:attribute1, :multi_error, :file_size => ({ :min => 0, :max => 100, :base_size => (proc { |x| x.item_size }) }))
    validates(:attribute2, :file_size => ({ :min => 1, :max => 100 }))
  end
  it "base size proc valid" do
    test = FileValidation.new
    test.attribute1 = [[1]]
    test.item_size = 10
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "attribute with error" do
    test = FileValidation.new
    test.multi_error = ([[2]] * 101)
    test.item_size = 0
    expect(test.valid?).to(eq(false))
    expect((test.errors.count == 1)).to(be_truthy)
    expect(test.errors.to_h).to(eq(:multi_error => :datatype_mismatch))
    expect(test.error_options).to(eq(:multi_error => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Array) })))
  end
  it "base size proc invalid" do
    test = FileValidation.new
    test.attribute1 = [[1]]
    test.item_size = 100
    expect(test.valid?).to(eq(false))
    expect(:attribute1 => :invalid_size).to(eq(test.errors.to_h))
    expect(test.error_options).to(eq(:attribute1 => ({ :current_size => "101 Bytes", :max_size => "100 Bytes" })))
  end
  it "base size absent" do
    test = FileValidation.new
    test.attribute2 = ([1] * 101)
    expect(test.valid?).to(eq(false))
    expect(:attribute2 => :invalid_size).to(eq(test.errors.to_h))
    expect(test.error_options).to(eq(:attribute2 => ({ :current_size => "808 Bytes", :max_size => "100 Bytes" })))
  end
  it "min size invalid" do
    test = FileValidation.new
    test.attribute2 = []
    expect(test.valid?).to(eq(false))
    expect(:attribute2 => :invalid_size).to(eq(test.errors.to_h))
    expect(test.error_options).to(eq(:attribute2 => ({ :current_size => "0 Bytes", :max_size => "100 Bytes" })))
  end
  it "single attachment valid" do
    test = FileValidation.new
    test.attribute2 = "aaa"
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "single attachment invalid" do
    test = FileValidation.new
    test.attribute2 = ("aaaaaaaaaa" * 11)
    expect(test.valid?).to(eq(false))
    expect(:attribute2 => :invalid_size).to(eq(test.errors.to_h))
    expect(test.error_options).to(eq(:attribute2 => ({ :current_size => "110 Bytes", :max_size => "100 Bytes" })))
  end
end
