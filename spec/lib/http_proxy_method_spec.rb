require 'spec_helper'

RSpec.describe HttpProxyMethods do 
  it "should test construct_render_hash" do
    test_instance = Object.new.extend(HttpProxyMethods)
    test_params = {"{{ticket.ri_84_cf_department}}"=>"test"}
    render_hash = test_instance.construct_render_hash(test_params)
    expect(render_hash).to eql({"ticket"=>{"ri_84_cf_department"=>"test"}})
  end

  it "should test construct_render_hash" do
    test_instance = Object.new.extend(HttpProxyMethods)
    test_params = {}
    render_hash = test_instance.construct_render_hash(test_params)
    expect(render_hash).to eql({})
  end

  it "keeps JSON arrays as JSON strings for dotted placeholders" do
    test_instance = Object.new.extend(HttpProxyMethods)
    test_params = { "{{E1.result}}" => '["123","124"]' }
    render_hash = test_instance.construct_render_hash(test_params)
    expect(render_hash).to eql({ "E1" => { "result" => '["123","124"]' } })
  end

  it "parses JSON objects for dotted placeholders" do
    test_instance = Object.new.extend(HttpProxyMethods)
    test_params = { "{{E1.result}}" => '{"id":123,"name":"ops"}' }
    render_hash = test_instance.construct_render_hash(test_params)

    expect(render_hash.dig("E1", "result")).to eq({ "id" => 123, "name" => "ops" })
  end

  it "parses JSON scalars for dotted placeholders" do
    test_instance = Object.new.extend(HttpProxyMethods)
    test_params = { "{{E1.result}}" => "123" }
    render_hash = test_instance.construct_render_hash(test_params)
    expect(render_hash).to eql({ "E1" => { "result" => 123 } })
  end
end