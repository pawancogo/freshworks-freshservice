# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::RelationshipTypesController do
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include GroupHelper
  include WorkspaceHelper
  include WorkspacesHelper

  setup :activate_authlogic

  let(:relationship) { create_cmdb_relationship }

  before do
    @account.reload
    login_admin
  end

  describe '#new' do

    it 'should go to the New page' do
      get :new, format: 'js'
      expect(response).to be_successful
      response.body.should =~ /New Relationship Type/
      response.should render_template 'cmdb/relationship_types/new'
    end

  end

  describe '#index' do

    it 'should go to the Index page' do
      5.times { create_cmdb_relationship }
      get :index, format: 'html'
      expect(response).to be_successful
      response.should render_template 'cmdb/relationship_types/index'
      assigns[:items].each do |item|
        response.body.should =~ /#{item.description}/
      end
    end

  end

  describe '#list' do

    it 'should list Relationship Types' do
      5.times { create_cmdb_relationship }
      get :list, format: 'html'
      expect(response).to be_successful
      response.should render_template 'cmdb/relationship_types/_list_relationships'
      assigns[:relationships].each do |item|
        response.body.should =~ /#{item.forward_relationship}/
      end
    end

  end

  describe '#create' do

    it 'should create a New Relationship Type' do
      forward_relationship = Faker::Lorem.characters(number: 30)
      post :create, params: { cmdb_relationship_type: {forward_relationship: forward_relationship, backward_relationship: Faker::Lorem.characters(number: 30),
                            description: Faker::Lorem.sentence(word_count: 2) } }
      @account.relationship_types.find_by(forward_relationship: forward_relationship).forward_relationship.should be_eql(forward_relationship)
      response.should redirect_to cmdb_relationship_type_path(assigns[:item].id)
    end

    it 'should trigger Relationship Type central push on create' do
      expect_any_instance_of(Cmdb::RelationshipType).to receive(:push_to_central_v2).once
      post :create, params: { cmdb_relationship_type: {forward_relationship: Faker::Lorem.characters(number: 30), backward_relationship: Faker::Lorem.characters(number: 30),
                            description: Faker::Lorem.sentence(word_count: 2) } }
      response.should redirect_to cmdb_relationship_type_path(assigns[:item].id)
    end

    it 'should not create a New Relationship Type with an existing Relationship and Inverse Relationship Type' do
      post :create, format: 'html', params: { cmdb_relationship_type: {forward_relationship: relationship.forward_relationship, backward_relationship: relationship.backward_relationship,
                             description: Faker::Lorem.sentence(word_count: 2) } }
      error = assigns[:item].errors.full_messages
      response.body.should =~ /#{error}/
    end

    it 'should create a new relationship type with upstream impact and downstream impact' do
      forward_relationship = Faker::Lorem.characters(number: 30)
      post :create, params: { cmdb_relationship_type: { forward_relationship: forward_relationship, backward_relationship: Faker::Lorem.characters(number: 30),
                                                description:  Faker::Lorem.sentence(word_count: 2), upstream_impact: 'true', downstream_impact: 'false' } }
      relationship = @account.relationship_types.find_by(forward_relationship: forward_relationship)
      expect(relationship.upstream_impact == true)
      expect(relationship.downstream_impact == false)
    end

  end

  describe '#edit' do

    it 'should go to the Edit page' do
      get :edit, format: 'js', params: { id: relationship.id }
      expect(response).to be_successful
      response.should render_template 'cmdb/relationship_types/edit'
      response.body.should =~ /Edit Relationship Type/
    end

  end

  describe '#update' do

    it 'should Update a Relationship' do
      forward_relationship = Faker::Lorem.characters(number: 30)
      put :update, format: 'html', params: { id: relationship.id, cmdb_relationship_type: {forward_relationship: forward_relationship, backward_relationship: Faker::Lorem.characters(number: 30),
                            description: Faker::Lorem.sentence(word_count: 2) } }
      response.should redirect_to cmdb_relationship_type_path(relationship.id)
      relationship.reload.forward_relationship.should be_eql(forward_relationship)
    end

    it 'should trigger Relationship Type central push on Update' do
      relationship
      expect_any_instance_of(Cmdb::RelationshipType).to receive(:push_to_central_v2).once
      put :update, format: 'html', params: { id: relationship.id, cmdb_relationship_type: {forward_relationship: Faker::Lorem.characters(number: 30), backward_relationship: Faker::Lorem.characters(number: 30),
                            description: Faker::Lorem.sentence(word_count: 2) } }
      response.should redirect_to cmdb_relationship_type_path(relationship.id)
    end

    it 'should Update a Relationship' do
      forward_relationship = Faker::Lorem.characters(number: 30)
      put :update, format: 'html', params: { id: relationship.id, cmdb_relationship_type: {forward_relationship: forward_relationship, backward_relationship: Faker::Lorem.characters(number: 30),
                            description: Faker::Lorem.sentence(word_count: 2) } }
      response.should redirect_to cmdb_relationship_type_path(relationship.id)
      relationship.reload.forward_relationship.should be_eql(forward_relationship)
    end

    it 'should not Update a New Relationship Type with an existing Relationship and Inverse Relationship Type' do
      existing_relationship = create_cmdb_relationship
      put :update, format: 'html', params: { id: relationship.id, cmdb_relationship_type: {forward_relationship: existing_relationship.forward_relationship, backward_relationship: existing_relationship.backward_relationship,
                            description: Faker::Lorem.sentence(word_count: 2) } }
      error = assigns[:item].errors.first.message.to_s
      response.body.should =~ /#{error}/
    end

    it 'should update default relationship type with upstream impact and downstream impact' do
      default_relationshiptype = @account.relationship_types.first
      put :update, format: 'html', params: { id: default_relationshiptype.id, cmdb_relationship_type: { upstream_impact: 'true', downstream_impact: 'false' } }
      expect(default_relationshiptype.reload.upstream_impact == true)
      expect(default_relationshiptype.downstream_impact == false)
    end

    it 'should update custom relationship type with upstream impact and downstream impact' do
      existing_relationship = create_cmdb_relationship
      put :update, format: 'html', params: { id: relationship.id, cmdb_relationship_type: { upstream_impact: 'true', downstream_impact: 'false' } }
      expect(existing_relationship.reload.upstream_impact == true)
      expect(existing_relationship.downstream_impact == false)
    end

    it 'should update nil additional_info in relationship_type and retrieve empty JSON' do
      existing_relationship = create_cmdb_relationship
      existing_relationship.additional_info = nil
      expect(existing_relationship.additional_info == {})
    end
  end

  describe '#destroy' do

    it 'should destroy a Relationship Type' do
      delete :destroy, params: { id: relationship.id }, format: 'js'
      expect(response).to be_successful
      @account.relationship_types.find_by(id: relationship.id).should be_nil
    end

    it 'should trigger Relationship Type central push on destroy' do
      relationship
      expect_any_instance_of(Cmdb::RelationshipType).to receive(:push_to_central_v2).once
      delete :destroy, params: { id: relationship.id }, format: 'js'
      expect(response).to be_successful
      @account.relationship_types.find_by(id: relationship.id).should be_nil
    end

    it 'should not destroy a Relationship Type established' do
      create_cmdb_ci_relationship(relationship.id)
      delete :destroy, params: { id: relationship.id }, format: 'js'
      expect(response).to be_successful
      relationship.reload.should_not be_nil
      error = assigns[:items].first.errors.full_messages.first
      response.body.should =~ /#{error}/
    end

  end

  describe '#ESM' do
    before do
      allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      ci_role = create_role({ privilege_list: [:view_ci, :manage_ci, :delete_ci] })
      @accessible_workspace = create_workspaces
      ws_info = {
        workspace_info: [
          {workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      @esm_agent = add_test_esm_agent(@account, ws_info)
    end

    before(:each) do
      log_in(@esm_agent)
    end

    describe '#list' do

      it('should list Relationship Types') do
        5.times { create_cmdb_relationship }
        get :list, format: 'html'
        expect(response).to be_successful
        response.should render_template 'cmdb/relationship_types/_list_relationships'
        assigns[:relationships].each do |item|
          response.body.should =~ /#{item.forward_relationship}/
        end
      end

    end
  end

end
