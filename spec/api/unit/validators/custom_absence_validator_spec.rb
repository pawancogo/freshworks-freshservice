require 'spec_helper'

RSpec.describe CustomAbsenceValidator do
  class CustomAbsenceValidatorTest < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:name, :id)
    validates(:name, :custom_absence => true)
    validates(:id, :custom_absence => ({ :allow_nil => true, :message => :required_and_numericality }))
  end
  it "attribute defined" do
    test = CustomAbsenceValidatorTest.new
    test.name = "hjhj"
    test.instance_variable_set(:@name_set, true)
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    expect(errors).to(eq(:name => :present))
  end
  it "attribute not defined" do
    test = CustomAbsenceValidatorTest.new
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "allow nil" do
    test = CustomAbsenceValidatorTest.new
    test.id = nil
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
  it "disallow nil" do
    test = CustomAbsenceValidatorTest.new
    test.name = nil
    test.instance_variable_set(:@name_set, true)
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    expect(errors).to(eq(:name => :present))
  end
  it "custom message" do
    test = CustomAbsenceValidatorTest.new
    test.id = "nnn"
    test.instance_variable_set(:@id_set, true)
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    expect(errors).to(eq(:id => :required_and_numericality))
  end
end
