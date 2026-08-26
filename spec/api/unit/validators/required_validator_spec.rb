require 'spec_helper'

RSpec.describe RequiredValidator do
  class RequiredTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:name, :id, :title)
    validates(:name, :title, :required => true)
    validates(:id, :required => ({ :allow_nil => true, :message => :required_and_numericality }))
  end
  it "attribute not defined" do
    test = RequiredTestValidation.new
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:name => :missing_field, :title => :missing_field, :id => :required_and_numericality))
    expect(error_options).to(eq(:name => ({ :code => :missing_field }), :title => ({ :code => :missing_field }), :id => ({ :code => :missing_field })))
  end
  it "attribute blank" do
    test = RequiredTestValidation.new
    test.name = test.title = test.id = ""
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    error_options = test.error_options.to_h
    expect(errors).to(eq(:name => :blank, :title => :blank, :id => :required_and_numericality))
    expect(error_options).to(eq(:name => ({}), :title => ({}), :id => ({})))
  end
  it "disallow nil" do
    test = RequiredTestValidation.new
    test.name = test.title = "test"
    test.id = ""
    expect(test.valid?).to(eq(false))
    errors = test.errors.to_h
    expect(errors).to(eq(:id => :required_and_numericality))
  end
  it "valid values" do
    test = RequiredTestValidation.new
    test.name = test.title = "test"
    test.id = "2"
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end
end
