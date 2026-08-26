# frozen_string_literal: true

require_relative '../../../spec_helper'
RSpec.describe ApiSlaPolicyValidation do

  it "value valid" do
    sla = ApiSlaPolicyValidation.new({ :applicable_to => ({ :company_ids => ([1, 2]) }) }, nil)
    expect(sla.valid?).to(eq(true))
  end

  it "value missing" do
    sla = ApiSlaPolicyValidation.new({}, nil)
    expect(sla.valid?).to(eq(false))
    expect(sla.errors).to be_of_kind(:applicable_to, :datatype_mismatch)
    error = sla.errors.where(:applicable_to, :datatype_mismatch).first
    expect(error.options).to eq({ :expected_data_type => "key/value pair", :code => :missing_field })
  end
  
  it "applicable to nil" do
    sla = ApiSlaPolicyValidation.new({ :applicable_to => nil }, nil)
    expect(sla.valid?).to(eq(false))
    expect(sla.errors).to be_of_kind(:applicable_to, :datatype_mismatch)
  end
  
  it "applicable to invalid data type" do
    sla = ApiSlaPolicyValidation.new({ :applicable_to => ([]) }, nil)
    expect(sla.valid?).to(eq(false))
    expect(sla.errors).to be_of_kind(:applicable_to, :datatype_mismatch)
  end
  
  it "company ids nil" do
    sla = ApiSlaPolicyValidation.new({ :applicable_to => ({ :company_ids => nil }) }, nil)
    expect(sla.valid?).to(eq(false))
    expect(sla.errors).to be_of_kind(:company_ids, :datatype_mismatch)
    error = sla.errors.where(:company_ids, :datatype_mismatch).first
    expect(error.options).to eq({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => "Null" })
  end
  
  it "company ids invalid data type" do
    sla = ApiSlaPolicyValidation.new({ :applicable_to => ({ :company_ids => ({}) }) }, nil)
    expect(sla.valid?).to(eq(false))
    expect(sla.errors).to be_of_kind(:company_ids, :datatype_mismatch)
    error = sla.errors.where(:company_ids, :datatype_mismatch).first
    expect(error.options).to eq({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => "key/value pair" })
  end
  
  it "company ids array has invalid data type" do
    sla = ApiSlaPolicyValidation.new({ :applicable_to => ({ :company_ids => (["123"]) }) }, nil)
    expect(sla.valid?).to(eq(false))
    expect(sla.errors).to be_of_kind(:company_ids, :datatype_mismatch)
  end
end
