require 'spec_helper'
RSpec.describe ApiGroupValidation do
  it "value valid" do
    group = ApiGroupValidation.new({ :name => Faker::Name.name, :unassigned_for => "30m", :escalate_to => 1, :description => Faker::Lorem.paragraph, :auto_ticket_assign => false, :agent_ids => ([1, 2]) }, nil)
    expect(group.valid?).to(eq(true))
  end
  it "value invalid" do
    group = ApiGroupValidation.new({ :unassigned_for => "30hh", :escalate_to => "23", :description => 123, :auto_ticket_assign => "false", :agent_ids => 123 }, nil)
    expect(group.valid?).to(eq(false))
    errors = group.errors.full_messages
    expect(errors.include?("Name datatype_mismatch")).to(eq(true))
    expect(errors.include?("Unassigned for not_included")).to(eq(true))
    expect(errors.include?("Escalate to datatype_mismatch")).to(eq(true))
    expect(errors.include?("Agent ids datatype_mismatch")).to(eq(true))
    expect(errors.include?("Description datatype_mismatch")).to(eq(true))
    expect(errors.include?("Auto ticket assign datatype_mismatch")).to(eq(true))
  end
  it "array nil" do
    group = ApiGroupValidation.new({ :name => Faker::Name.name, :agent_ids => nil }, nil)
    expect(group.valid?).to(eq(false))
    errors = group.errors.full_messages
    expect(errors.include?("Agent ids datatype_mismatch")).to(eq(true))
  end
end
