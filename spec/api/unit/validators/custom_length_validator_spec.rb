require 'spec_helper'

RSpec.describe CustomLengthValidator do
  class CustomLengthTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute1, :attribute2)
    validates(:attribute1, :custom_length => ({ :maximum => 10 }))
    validates(:attribute2, :custom_length => ({ :maximum => 10, :minimum => 2, :message => "test" }))
  end
  it "allow nil" do
    test = CustomLengthTestValidation.new
    test.attribute2 = nil
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "attribute not responding to length" do
    test = CustomLengthTestValidation.new
    test.attribute2 = true
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "default error message" do
    test = CustomLengthTestValidation.new
    test.attribute2 = ([1] * 11)
    expect(test.valid?).to(eq(false))
    expect(test.errors.full_messages).to(eq(["Attribute2 test"]))
    expect(test.error_options).to(eq(:attribute2 => ({ :min_count => 2, :max_count => 10, :current_count => 11, :element_type => :characters })))
    test = CustomLengthTestValidation.new
    test.attribute2 = [1]
    expect(test.valid?).to(eq(false))
    expect(test.errors.full_messages).to(eq(["Attribute2 test"]))
    expect(test.error_options).to(eq(:attribute2 => ({ :min_count => 2, :max_count => 10, :current_count => 1, :element_type => :characters })))
  end
  it "custom error message" do
    test = CustomLengthTestValidation.new
    test.attribute1 = ([1] * 11)
    expect(test.valid?).to(eq(false))
    expect(test.errors.full_messages).to(eq(["Attribute1 too_long"]))
    expect(test.error_options).to(eq(:attribute1 => ({ :min_count => 0, :max_count => 10, :current_count => 11, :element_type => :characters })))
  end
  it "valid" do
    test = CustomLengthTestValidation.new
    test.attribute1 = ([1] * 10)
    test.attribute2 = ("0" * 10)
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
end
