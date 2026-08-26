RSpec.describe AgentFilterValidation do
  it "valid" do
    agent_filter = AgentFilterValidation.new(:state => "fulltime", :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.phone_number, :email => Faker::Internet.email)
    expect(agent_filter.valid?).to(eq(true))
  end
  it "nil" do
    agent_filter = AgentFilterValidation.new(:state => nil, :phone => nil, :mobile => nil, :email => nil)
    expect(agent_filter.valid?).to(eq(false))
    error = agent_filter.errors.full_messages
    expect(error.include?("State not_included")).to(eq(true))
    expect(error.include?("Phone datatype_mismatch")).to(eq(true))
    expect(error.include?("Mobile datatype_mismatch")).to(eq(true))
    expect(error.include?("Email datatype_mismatch")).to(eq(true))
  end
end
