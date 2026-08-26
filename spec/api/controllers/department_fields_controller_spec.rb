require 'spec_helper'
RSpec.describe DepartmentFieldsController, type: :controller, v2_controller: true do
  include JsonPattern
  include DepartmentFieldsTestHelper
  before do
    setup
  end
  it "index" do
    get(:index, controller_params)
    assert_response(200)
  end

  it 'Department Fields will be in title case - ITSM mode - private api' do
    allow_any_instance_of(User).to receive(:language).and_return('en')
    get(:index, params: controller_params({})[:params])
    assert_response(200)
    department_fields = JSON.parse(response.body)['department_fields']
    expect(department_fields[0]['label']).to eq('Department Name')
  end

  it 'Department Fields - Department name label will be in sentence case - MSP mode - private api', account_mode: :msp do
    allow_any_instance_of(User).to receive(:language).and_return('en')
    get(:index, params: controller_params({})[:params])
    assert_response(200)
    department_fields = JSON.parse(response.body)['department_fields']
    expect(department_fields[0]['label']).to eq('Department name')
  end

  it 'index private api' do
    stub_private_api
    get(:index, params: controller_params()[:params])
    assert_response(200)
  end
  it "index for listing departments" do
    get(:index, controller_params)
    assert_response(200)
    match_json(department_fields_index_pattern(Account.current.department_form_from_cache.active_fields))
  end
  it "index with link header" do
    per_page = (Account.current.department_form_from_cache.active_fields.count - 1)
    get(:index, controller_params(:per_page => per_page))
    assert_response(200)
    expect((JSON.parse(response.body)["department_fields"].count == per_page)).to be_truthy
    expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/department_fields?per_page=#{per_page}&page=2>; rel=\"next\""))
    get(:index, controller_params(:per_page => per_page, :page => 2))
    assert_response(200)
    expect((JSON.parse(response.body)["department_fields"].count == 1)).to be_truthy
    expect(response.headers["Link"]).to(be_nil)
  end
end
