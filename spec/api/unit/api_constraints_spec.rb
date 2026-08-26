require 'spec_helper'
RSpec.describe ApiConstraints do
  it "api constraint instance" do
    constraint = ApiConstraints.new(:version => "2")
    expect(constraint.instance_variable_get(:@version)).to(eq("2"))
  end
  it "accept header with version" do
    request = ActionDispatch::TestRequest.new({})
    request.accept = ["application/vnd.freshdesk.v2"]
    constraint = ApiConstraints.new(:version => "2")
    match = constraint.matches?(request)
    expect(match).to(eq(true))
  end
  it "accept header wrong version" do
    request = ActionDispatch::TestRequest.new({})
    request.accept = ["application/vnd.freshdesk.v3"]
    constraint = ApiConstraints.new(:version => "2")
    match = constraint.matches?(request)
    expect(match).to(eq(false))
  end
  it "no accept header" do
    request = ActionDispatch::TestRequest.new({})
    constraint = ApiConstraints.new(:version => "2")
    match = constraint.matches?(request)
    expect(match).to(be_nil)
  end
end
