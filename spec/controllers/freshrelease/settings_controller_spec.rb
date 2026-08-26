require 'spec_helper'

RSpec.describe Freshrelease::SettingsController do

  it "should return input params in expected structure for single email" do
    result=@controller.send(:users_api_params,"add",nil,["admin@freshbugs.com"])
    expected={"setting"=>{:users=>[{:email=>"admin@freshbugs.com"}]}}
    result.should eq(expected)
  end

  it "should return input params in expected structure for multiple emails" do
    result=@controller.send(:users_api_params,"add",nil,["admin@freshbugs.com","fsfr@freshservice.com"])
    expected={"setting"=>{:users=>[{:email=>"admin@freshbugs.com"},{:email=> "fsfr@freshservice.com"}]}}
    result.should eq(expected)
  end

  it 'should trigger freshrelease for project and issue association with success at freshrelease' do
    begin
      response = double
      allow(response).to receive(:code).and_return(200)
      allow(response).to receive(:body).and_return({ issue: { name: 'issue1', key: 'PRJ1-ISSUE' }, project: { name: 'PRJ1', key: 'PRJ1-PROJECT' } }.to_json)
      allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:save!).and_return(true)
      allow_any_instance_of(Freshrelease::SettingsController).to receive(:external_attr).and_return({ rule: false })
      mocked_fr = Integrations::InstalledApplication.new({ id: 1, application: Integrations::Application.new({ id: 3 }), configs: { inputs: { domain: 'test.padayappa.in' } } })
      allow_any_instance_of(Account).to receive(:installed_app_data).and_return(mocked_fr)
      params = {
        issue: {
          title: Faker::Name.name, description: Faker::Lorem.word,
          issue_type_id: 1312, reporter_email: @agent.email,
          start_date: Time.now.to_s, due_by: Time.now.to_s,
          owner_email: @agent.email, priority_id: 3
        },
        placeholder: {
          projectId: 1, resourceId: 1, resourceType: 'Project'
        },
        remote_resource_id: 1, remote_resource_type: 'Helpdesk::Ticket',
        meta: { subject: Faker::Lorem.word }
      }
      @controller.send(:load_app)
      expect { @controller.send(:trigger_fr_call, :create_issue, params, 'issue', :ticket) }.not_to raise_error
    end
  end

  it 'should trigger freshrelease for project and issue association with error at freshrelease' do
    begin
      response = double
      allow(response).to receive(:code).and_return(400)
      allow(response).to receive(:body).and_return({ errors: [{ 'field' => 'base', 'message' => ' not found', 'error_code' => 400 }] }.to_json)
      allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:save!).and_return(true)
      allow_any_instance_of(Freshrelease::SettingsController).to receive(:external_attr).and_return({ rule: false })
      mocked_fr = Integrations::InstalledApplication.new({ id: 1, application: Integrations::Application.new({ id: 3 }), configs: { inputs: { domain: 'test.padayappa.in' } } })
      allow_any_instance_of(Account).to receive(:installed_app_data).and_return(mocked_fr)
      params = {
        issue: {
          title: Faker::Name.name, description: Faker::Lorem.word,
          issue_type_id: 1312, reporter_email: @agent.email,
          start_date: Time.now.to_s, due_by: Time.now.to_s,
          owner_email: @agent.email, priority_id: 3
        },
        placeholder: {
          projectId: 1, resourceId: 1, resourceType: 'Project'
        },
        remote_resource_id: 1, remote_resource_type: 'Helpdesk::Ticket',
        meta: { subject: Faker::Lorem.word }
      }
      @controller.send(:load_app)
      expect { @controller.send(:trigger_fr_call, :create_issue, params, 'project', :ticket) }.not_to raise_error
    end
  end

  it 'should create rest url with query hash' do
    params = {
      query_params: {
        query_hash: {
          '0' => { condition: 'issue_type.level', operator: 'is', value: 'standard' },
          '1' => { condition: 'status_id', operator: 'is_in', value: '-101' }
        }
      }
    }
    result = @controller.send(:create_rest_url, :filter_issues, params)
    expected = 'fw_api/issues?query_hash[0][condition]=issue_type.level&query_hash[0][operator]=is&query_hash[0][value]=standard&query_hash[1][condition]=status_id&query_hash[1][operator]=is_in&query_hash[1][value]=-101'
    result.should eq(expected)
  end

  it 'should create rest url with query hash and placeholder' do
    params = {
      placeholder: {
        query: 'abc'
      },
      query_params: {
        query_hash: {
          '0' => { condition: 'owner_id', operator: 'is', value: '1' },
          '1' => { condition: 'status_id', operator: 'is_in', value: '-101' }
        }
      }
    }
    result = @controller.send(:create_rest_url, :filter_projects, params)
    expected = 'fw_api/projects?q=abc&query_hash[0][condition]=owner_id&query_hash[0][operator]=is&query_hash[0][value]=1&query_hash[1][condition]=status_id&query_hash[1][operator]=is_in&query_hash[1][value]=-101'
    result.should eq(expected)
  end
end
