# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ApiGroupsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include UsersHelper
  include GroupHelper
  include RolesHelper
  before { setup }
  def wrap_cname(params)
    { api_agent: params }
  end

  context 'Deprecated Agent Group Attribute' do
    it 'test agent_ids presence is failing in validation' do
      allow_any_instance_of(Account).to receive(:block_agent_deprecated_attrs?).and_return(true)
      params = {name: Faker::Name.name, agent_ids: [1]}
      post :create, params: construct_params({}, params)[:params]
      assert_response 400
      JSON.parse(response.body)['description'].should be_eql('Validation failed')
    end

    it 'test agent_ids is not present in response' do
      allow_any_instance_of(Account).to receive(:block_agent_deprecated_attrs?).and_return(true)
      group = create_group(@account)
      get :show, params: construct_params(id: group.id)[:params]
      assert_response 200
      resp = JSON.parse(response.body)
      assert_equal resp['group'].key?('agent_ids'), false
    end
    # Update Group test cases.
    it 'sets assign_time to default value when assign_time is not provided and database value is nil' do
      group = create_group(@account, assign_time: nil) # No pre-existing assign_time in DB
      params = { id: group.id,
                 api_group:{name: 'Updated Group Name' }
      }
      put :update, params: construct_params(params)[:params]
      assert_response 200
      group.reload
      expect(group.assign_time).to eq(1800) # Ensure default value is set
    end

    it 'does not overwrite assign_time if not provided in params and already set in database' do
      group = create_group(@account)
      group.update(assign_time: 900)
      allow(Group).to receive(:find).with(group.id.to_s).and_return(group)
      allow(Group).to receive(:find).with(group.id).and_return(group)
      params = { id: group.id,
                 api_group:{name: 'Updated Group Name'}
      }
      put :update, params: construct_params(params)[:params]
      group.reload
      assert_response 200
      expect(group.assign_time).to eq(900) # Ensures the value is not overwritten
    end
  end
end
