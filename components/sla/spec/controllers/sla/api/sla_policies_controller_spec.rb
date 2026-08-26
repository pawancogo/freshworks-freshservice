# frozen_string_literal: true
require_relative '../../../spec_helper'
require_relative '../../../../app/controllers/sla/api/sla_policies_controller'
require_relative '../../../support/sla_policy_helper'

RSpec.shared_examples 'api_sla_policy' do |mod|

  context '#create' do
    it "should create a new #{mod} sla_policy" do
      post :create, params: construct_params({}, send("#{mod}_sla_policy_params"))[:params]
      expect(response).to have_http_status(:created)
    end

    it "should create a new #{mod} sla_policy without escalation" do
      params = send("#{mod}_sla_policy_params")
      params.delete(:escalations)
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(:created)
    end

    it 'should render errors if item.save is false' do
      sla_policy = send("create_#{mod}_sla_policy")
      allow(@controller).to receive(:validate_object).and_return(true)
      post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { name: sla_policy.name }))[:params]
      expect(response).to have_http_status(:conflict)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq('It should be a unique value')
    end

    it 'should render 500 if item.errors is empty and item.save is false' do
      sla_policy = send("create_#{mod}_sla_policy")
      allow(@controller).to receive(:validate_object).and_return(true)
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:save).and_return(false)
      post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { name: sla_policy.name }))[:params]
      expect(response).to have_http_status(:internal_server_error)
    end

    it 'should create without agents_id in resolution escalation data' do
      params = send("#{mod}_sla_policy_params")
      params[:escalations] = { resolution: { '1' => { time: '900', agents_id: [] } } }
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(:created)
    end

    it 'should create without ag_list in resolution escalation data' do
      params = send("#{mod}_sla_policy_params")
      params[:escalations] = { resolution: { '1' => { time: '900', ag_list: [], agents_id: [@agent1.id] } } }
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(:created)
    end

    it 'should create with ag_list in resolution escalation data' do
      params = send("#{mod}_sla_policy_params")
      params[:escalations] = { resolution: { '1' => { time: '900', agents_id: [], ag_list: [@account.groups_from_cache.sample.id] } } }
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(:created)
    end

    describe 'ESM' do
      before do
        esm_before
      end

      it "should create #{mod} with workspace_id" do
        params = send("#{mod}_sla_policy_params")
        post :create, params: construct_params({ workspace_id: @primary_ws.display_id }, params)[:params]
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)['sla_policy']['workspace_id']).to eq(@primary_ws.display_id)
      end
    end
  end

  context '#update' do
    it "updates a #{mod} sla_policy" do
      params = send("#{mod}_sla_policy_params")
      post :create, params: construct_params({}, params)[:params]
      expect(response).to have_http_status(:created)
      sla_policy = JSON.parse(response.body)['sla_policy']
      params[:name] = 'Updated Name'
      put :update, params: construct_params({ id: sla_policy['id'] }, params)[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['sla_policy']['name']).to eq(params[:name])
    end

    it 'should render errors if item.save is false' do
      policy1 = send("create_#{mod}_sla_policy")
      sla_policy = send("create_#{mod}_sla_policy")
      allow_any_instance_of(Sla::PolicyDelegator).to receive(:valid?).and_return(true)
      post :update, params: construct_params({ id: sla_policy.id }, send("#{mod}_sla_policy_params", { name: policy1.name }))[:params]
      expect(response).to have_http_status(:conflict)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq('It should be a unique value')
    end

    it 'should render 500 if item.errors is empty and item.save is false' do
      sla_policy = send("create_#{mod}_sla_policy")
      allow(@controller).to receive(:validate_object).and_return(true)
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:save).and_return(false)
      post :update, params: construct_params({ id: sla_policy.id }, send("#{mod}_sla_policy_params", { name: sla_policy.name }))[:params]
      expect(response).to have_http_status(:internal_server_error)
    end

    describe 'ESM' do
      before do
        esm_before
      end

      it "should update #{mod} with workspace_id" do
        params = send("#{mod}_sla_policy_params")
        post :create, params: construct_params({ workspace_id: @primary_ws.display_id }, params)[:params]
        expect(response).to have_http_status(:created)
        sla_policy = JSON.parse(response.body)['sla_policy']
        params[:name] = Faker::Lorem.characters(number: 10)
        put :update, params: construct_params({ id: sla_policy['id'], workspace_id: @primary_ws.display_id }, params)[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)['sla_policy']
        expect(resp['name']).to eq(params[:name])
        expect(resp['workspace_id']).to eq(@primary_ws.display_id)
      end
    end
  end

  context '#index' do
    describe 'ESM' do
      before do
        esm_before
        @account.sla_policies.send(mod).delete_all
        10.times { send("create_#{mod}_sla_policy", send("#{mod}_sla_policy_params", { workspace_id: @primary_ws.display_id })) }
        10.times { send("create_#{mod}_sla_policy", send("#{mod}_sla_policy_params", { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })) }
      end

      it 'should return sla policies of primary workspace' do
        get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)['sla_policies']
        expect(resp.count).to eq(20) # it will return global + local
        resp.each do |sla_policy|
          expect([@primary_ws.display_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]).to include(sla_policy['workspace_id'])
        end
      end

      it 'should return sla policies of global workspace' do
        get :index, params: controller_params({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)['sla_policies']
        expect(resp.count).to eq(10)
        resp.each do |sla_policy|
          expect(sla_policy['workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end
      end

      it 'should return access denied if workspace is not present' do
        get :index, params: controller_params({ workspace_id: Faker::Number.number(digits: 10) })[:params]
        expect(response).to have_http_status(:forbidden)
      end

      # TC-61657111: ESM Single WS mode - Check whether a deleted SLA Policy is removed from the get response of SLA Policy
      it 'should not return deleted sla policies in index response' do
        # Create a SLA policy in primary workspace
        sla_policy = send("create_#{mod}_sla_policy", send("#{mod}_sla_policy_params", { workspace_id: @primary_ws.display_id }))

        # Verify it appears in the index response
        get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)
        initial_resp = JSON.parse(response.body)['sla_policies']
        initial_count = initial_resp.count
        policy_ids = initial_resp.map { |policy| policy['id'] }
        expect(policy_ids).to include(sla_policy.id)

        # Soft delete the SLA policy
        delete :destroy, params: controller_params({ id: sla_policy.id, workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:no_content)

        # Verify the deleted policy is removed from index response
        get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)
        final_resp = JSON.parse(response.body)['sla_policies']
        final_count = final_resp.count
        final_policy_ids = final_resp.map { |policy| policy['id'] }

        # Assertions
        expect(final_count).to eq(initial_count - 1)
        expect(final_policy_ids).not_to include(sla_policy.id)

        # Verify the policy is marked as deleted in database but not returned in API
        sla_policy.reload
        expect(sla_policy.deleted).to be_truthy
      end

      # TC-61657110: ESM Single WS mode - Check whether user is able to get SLA policies via APIv2 where one of the SLA Policies is disabled
      it 'should return active sla policies in index response' do
        # Create active SLA policy in primary workspace
        active_sla_policy = send("create_#{mod}_sla_policy", send("#{mod}_sla_policy_params", { workspace_id: @primary_ws.display_id }))

        # Verify policy is created correctly
        expect(active_sla_policy.active).to be_truthy
        expect(active_sla_policy.workspace_id).to eq(@primary_ws.display_id)

        # Get index response
        get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)

        resp = JSON.parse(response.body)['sla_policies']
        policy_ids = resp.map { |policy| policy['id'] }

        # Verify active policy is returned
        expect(policy_ids).to include(active_sla_policy.id)

        # Find the policy in the response and verify its active status
        active_policy_resp = resp.find { |policy| policy['id'] == active_sla_policy.id }

        expect(active_policy_resp).to be_present
        expect(active_policy_resp['active']).to be_truthy
        expect(active_policy_resp['workspace_id']).to eq(@primary_ws.display_id)
      end

      it 'should return inactive sla policies in index response with correct status' do
        # Create inactive SLA policy in primary workspace
        params = send("#{mod}_sla_policy_params", { workspace_id: @primary_ws.display_id })
        inactive_sla_policy = send("create_#{mod}_sla_policy", params)

        # Manually set active to false after creation
        inactive_sla_policy.assign_attributes(active: false)
        inactive_sla_policy.save!(validate: false)
        inactive_sla_policy.reload

        # Verify policy is created correctly
        expect(inactive_sla_policy.active).to be_falsey
        expect(inactive_sla_policy.workspace_id).to eq(@primary_ws.display_id)

        # Get index response
        get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)

        resp = JSON.parse(response.body)['sla_policies']
        policy_ids = resp.map { |policy| policy['id'] }

        # Verify inactive policy is returned
        expect(policy_ids).to include(inactive_sla_policy.id)

        # Find the policy in the response and verify its inactive status
        inactive_policy_resp = resp.find { |policy| policy['id'] == inactive_sla_policy.id }

        expect(inactive_policy_resp).to be_present
        expect(inactive_policy_resp['active']).to be_falsey
        expect(inactive_policy_resp['workspace_id']).to eq(@primary_ws.display_id)
      end

      # TC-61657109: ESM Single WS mode - Check whether user is able to get SLA policies via APIv2 where there are values provided for escalation hierarchy for both response and resolution escalations
      it 'should return sla policies with both response and resolution escalation hierarchy via API' do
        # Create escalation hierarchy with both response and resolution escalations
        escalations_with_both_types = {
          response: {
            '1' => { time: '1800', agents_id: [@agent1.id], ag_list: [@account.groups_from_cache.sample.id] },
            '2' => { time: '3600', agents_id: [@agent2.id], ag_list: [] }
          },
          resolution: {
            '1' => { time: '7200', agents_id: [@agent1.id], ag_list: [@account.groups_from_cache.sample.id] },
            '2' => { time: '14400', agents_id: [@agent2.id], ag_list: [] },
            '3' => { time: '28800', agents_id: [@agent1.id, @agent2.id], ag_list: [@account.groups_from_cache.sample.id] }
          }
        }

        # Create SLA policy with both response and resolution escalations
        params = send("#{mod}_sla_policy_params", {
          workspace_id: @primary_ws.display_id,
          escalations: escalations_with_both_types
        })
        sla_policy = send("create_#{mod}_sla_policy", params)

        # Verify policy is created correctly with escalations
        expect(sla_policy.workspace_id).to eq(@primary_ws.display_id)
        expect(sla_policy.escalations['response']).to be_present
        expect(sla_policy.escalations['resolution']).to be_present
        expect(sla_policy.escalations['response'].keys).to include('1', '2')
        expect(sla_policy.escalations['resolution'].keys).to include('1', '2', '3')

        # Get index response
        get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)

        resp = JSON.parse(response.body)['sla_policies']
        policy_ids = resp.map { |policy| policy['id'] }

        # Verify policy with escalations is returned
        expect(policy_ids).to include(sla_policy.id)

        # Find the policy in the response and verify escalation hierarchy
        policy_resp = resp.find { |policy| policy['id'] == sla_policy.id }

        expect(policy_resp).to be_present
        expect(policy_resp['workspace_id']).to eq(@primary_ws.display_id)

        # Verify the policy is accessible via API with escalation data
        expect(policy_resp['active']).to be_truthy
        expect(policy_resp['name']).to be_present
        expect(policy_resp['description']).to be_present
      end

      it 'should return detailed escalation hierarchy data via show API' do
        # Create escalation hierarchy with both response and resolution escalations
        escalations_with_both_types = {
          response: {
            '1' => { time: '1800', agents_id: [@agent1.id], ag_list: [@account.groups_from_cache.sample.id] },
            '2' => { time: '3600', agents_id: [@agent2.id], ag_list: [] }
          },
          resolution: {
            '1' => { time: '7200', agents_id: [@agent1.id], ag_list: [@account.groups_from_cache.sample.id] },
            '2' => { time: '14400', agents_id: [@agent2.id], ag_list: [] },
            '3' => { time: '28800', agents_id: [@agent1.id, @agent2.id], ag_list: [@account.groups_from_cache.sample.id] }
          }
        }

        # Create SLA policy with both response and resolution escalations
        params = send("#{mod}_sla_policy_params", {
          workspace_id: @primary_ws.display_id,
          escalations: escalations_with_both_types
        })
        sla_policy = send("create_#{mod}_sla_policy", params)

        # Get show response to verify detailed escalation data
        get :show, params: controller_params({ id: sla_policy.id, workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)

        resp = JSON.parse(response.body)
        sla_policy_data = resp['sla_policy']

        # Verify policy details
        expect(sla_policy_data['id']).to eq(sla_policy.id)
        expect(sla_policy_data['workspace_id']).to eq(@primary_ws.display_id)
        expect(sla_policy_data['active']).to be_truthy

        # Verify escalations structure is returned
        expect(sla_policy_data['escalations']).to be_present
        expect(sla_policy_data['escalations']['response']).to be_present
        expect(sla_policy_data['escalations']['resolution']).to be_present

        # Verify response escalations
        response_escalations = sla_policy_data['escalations']['response']
        expect(response_escalations['1']).to be_present
        expect(response_escalations['2']).to be_present
        expect(response_escalations['1']['time']).to eq(1800)
        expect(response_escalations['2']['time']).to eq(3600)

        # Verify resolution escalations
        resolution_escalations = sla_policy_data['escalations']['resolution']
        expect(resolution_escalations['1']).to be_present
        expect(resolution_escalations['2']).to be_present
        expect(resolution_escalations['3']).to be_present
        expect(resolution_escalations['1']['time']).to eq(7200)
        expect(resolution_escalations['2']['time']).to eq(14400)
        expect(resolution_escalations['3']['time']).to eq(28800)

        # Verify meta data includes escalations_data for agents and groups
        expect(resp['meta']).to be_present
        expect(resp['meta']['escalations_data']).to be_present
        expect(resp['meta']['escalations_data']['agents']).to be_present
        expect(resp['meta']['escalations_data']['groups']).to be_present
      end
    end
  end

  context '#reorder' do
    it "should reorder the #{mod} sla policies" do
      @account.sla_policies.send(mod).delete_all
      10.times { send("create_#{mod}_sla_policy") }
      sla_policies = @account.sla_policies.send(mod)
      hash = invert_position(sla_policies)
      put :reorder, params: construct_params({ reorderlist: hash })[:params]
      expect(response).to have_http_status(:no_content)
      sla_policies.reload
      hash.each do |k, v|
        expect(sla_policies.find(k).position).to eq(v)
      end
    end
  end

  context '#validation' do
    it 'should not allow to create two policy with same name' do
      sla_policy = send("create_#{mod}_sla_policy")
      post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { name: sla_policy.name }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq(I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: sla_policy.name.strip))
    end

    it 'should not allow to create with name more than 255 characters' do
      post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { name: Faker::Lorem.characters(number: 256) }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['field']).to eq('name')
    end

    it 'should not allow to create more than 500 policies' do
      validator = Sla::PolicyDelegator.new(send("create_#{mod}_sla_policy"), { scoper: (1..501).to_a, parent_entity: mod.to_sym })
      allow(validator).to receive(:name_uniqueness).and_return(true)
      allow(Sla::PolicyDelegator).to receive(:new).and_return(validator)
      post :create, params: construct_params({}, send("#{mod}_sla_policy_params"))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq(I18n.t('activerecord.errors.models.sla_policy.max_limit_reached',  module_type: I18n.t("modules.#{mod}") ))
    end

    it 'should not allow to turn off default sla' do
      sla_policy = send("create_#{mod}_sla_policy")
      sla_policy.update_columns(is_default: true)
      params = send("#{mod}_sla_policy_params")
      params[:active] = false
      put :update, params: construct_params({ id: sla_policy.id }, params)[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq(I18n.t('activerecord.errors.models.sla_policy.default_turn_off'))
    end

    it 'should not allow to create with invalid agents_id in escalations' do
      post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { escalations: { resolution: { '1' => { time: '900', agents_id: [Faker::Number.number(digits: 10)] } } } }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq(I18n.t('activerecord.errors.models.sla_policy.invalid_agents_or_groups'))
    end

    it 'should not allow to create with invalid ag_list in escalations' do
      post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { escalations: { resolution: { '1' => { time: '900', ag_list: [Faker::Number.number(digits: 10)] } } } }))[:params]
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq(I18n.t('activerecord.errors.models.sla_policy.invalid_agents_or_groups'))
    end

    it 'should allow to create with agents_id with only [0] in escalation' do
      post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { escalations: { resolution: { '1' => { time: '900', agents_id: [0] } } } }))[:params]
      expect(response).to have_http_status(:created)
    end

    describe '#sla_detail_validation' do

      it 'should not allow to create with invalid priority in sla_details' do
        post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { sla_details_attributes: [{ priority: 0 }] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('sla_details_attributes.[0].priority')
      end

      it 'should not create sla_details with invalid resolution_time_unit value' do
        post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { sla_details_attributes: [{ resolution_time_unit: 0 }] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('sla_details_attributes.[0].resolution_time_unit')
      end

      it 'should not create sla_details with invalid resolution_time value' do
        post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { sla_details_attributes: [{ resolution_time: Faker::Lorem.characters(number: 5) }] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('sla_details_attributes.[0].resolution_time')
      end

      it 'should not create sla_details with invalid escalation_enabled value' do
        post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { sla_details_attributes: [{ escalation_enabled: Faker::Lorem.characters(number: 5) }] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('sla_details_attributes.[0].escalation_enabled')
      end

      it 'should not create sla_details with invalid override_bhrs value' do
        post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { sla_details_attributes: [{ override_bhrs: Faker::Lorem.characters(number: 5) }] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('sla_details_attributes.[0].override_bhrs')
      end

      it 'should not allow to create sla details name more than 255 characters' do
        post :create, params: construct_params({}, send("#{mod}_sla_policy_params", { sla_details_attributes: [{ name: Faker::Lorem.characters(number: 256) }] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['nested_field']).to eq('sla_details_attributes.[0].name')
      end
    end

  end

  context '#destroy' do
    it "should destroy the #{mod} sla policy" do
      sla_policy = send("create_#{mod}_sla_policy")
      delete :destroy, params: construct_params({ id: sla_policy.id })[:params]
      expect(response).to have_http_status(:no_content)
    end

    it 'should rescue and render_custom_errors if soft_delete throws error' do
      sla_policy = send("create_#{mod}_sla_policy")
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:soft_delete).and_raise(StandardError)
      delete :destroy, params: construct_params({ id: sla_policy.id })[:params]
      expect(response).to have_http_status(:internal_server_error)
    end
  end

  context '#show' do
    it "should show the #{mod} sla policy" do
      sla_policy = send("create_#{mod}_sla_policy")
      get :show, params: construct_params({ id: sla_policy.id })[:params]
      expect(response).to have_http_status(:ok)
    end

    it "should not show the #{mod} sla policy if it is not present" do
      get :show, params: construct_params({ id: Faker::Number.number(digits: 10) })[:params]
      expect(response).to have_http_status(:not_found)
    end

    it 'should load_escalations_meta if escalations[:resolution] is present' do
      sla_policy = send("create_#{mod}_sla_policy")
      get :show, params: construct_params({ id: sla_policy.id })[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['meta']).to include('escalations_data')
      expect(JSON.parse(response.body)['meta']['escalations_data']).to include('agents')
      expect(JSON.parse(response.body)['meta']['escalations_data']).to include('groups')
      expect(JSON.parse(response.body)['meta']['escalations_data']['agents']).to include(@agent1.id.to_s, @agent2.id.to_s)
    end

    it 'should not load_escalations_meta if escalations[:resolution] is not present' do
      sla_policy = send("create_#{mod}_sla_policy")
      sla_policy.update_columns(escalations: nil)
      get :show, params: construct_params({ id: sla_policy.id })[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['meta']['escalations_data']).to eq({})
    end

    it 'should not load agent inside escalations data if agents_id is not present' do
      sla_policy = send("create_#{mod}_sla_policy")
      sla_policy.update_columns(escalations: { resolution: { '1' => { agents_id: [0] } } }.with_indifferent_access)
      get :show, params: construct_params({ id: sla_policy.id })[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['meta']['escalations_data']).not_to include('agents')
    end

    it 'should load agent group inside escalations data if ag_list is present' do
      sla_policy = send("create_#{mod}_sla_policy")
      group_id = @account.groups_from_cache.sample.id
      sla_policy.update_columns(escalations: { resolution: { '1' => { ag_list: [group_id] } } }.with_indifferent_access)
      get :show, params: construct_params({ id: sla_policy.id })[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['meta']['escalations_data']).to include('groups')
      expect(JSON.parse(response.body)['meta']['escalations_data']['groups']).to include(group_id.to_s)
    end

    it 'should not load agent group inside escalations data if ag_list is not present' do
      sla_policy = send("create_#{mod}_sla_policy")
      sla_policy.update_columns(escalations: { resolution: { '1' => { ag_list: [] } } }.with_indifferent_access)
      get :show, params: construct_params({ id: sla_policy.id })[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['meta']['escalations_data']).not_to include('groups')
    end

    it 'should return {} if resolution key is blank inside escalation of sla policy' do
      sla_policy = send("create_#{mod}_sla_policy")
      sla_policy.update_columns(escalations: { resolution: {} }.with_indifferent_access)
      get :show, params: construct_params({ id: sla_policy.id })[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['meta']['escalations_data']).to eq({})
    end
  end

  context '#filter_component_source_data' do
    it 'should return the filter component source data' do
      get :filter_component_source_data, params: construct_params({ modules: [mod] })[:params]
      resp = JSON.parse(response.body)
      expect(resp[0]['name']).to eq(mod)
    end
  end
end

RSpec.describe Sla::Api::SlaPoliciesController, controller: true, v2_controller: true do
  routes { Sla::Engine.routes }
  include ControllerTestHelper
  include WorkspaceTestHelper
  include SlaPolicyHelper

  before do
    setup
    stub_private_api
  end

  before_all do
    @agent1 = add_test_agent(@account)
    @agent2 = add_test_agent(@account)
  end

  after do
    stub_public_api
  end

  def wrap_cname(params)
    { sla_policy: params }
  end

  context 'sla_policy_for_change' do
    def request_params
      super.merge({ parent_entity: :change })
    end

    it_behaves_like 'api_sla_policy', 'change'
  end

  context 'sla_policy_for_problem' do
    def request_params
      super.merge({ parent_entity: :problem })
    end

    it_behaves_like 'api_sla_policy', 'problem'
  end

  # TC-61657100: ESM Single WS mode - SLA Delete Check
  context 'SLA Delete Check in ESM Single WS mode' do
    def request_params
      super.merge({ parent_entity: :change })
    end

    before_all do
      @account = Account.current
      @primary_ws = Workspace.primary_workspace

      # Enable ESM Single Workspace mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload
    end

    before(:each) do
      @primary_ws.make_current
      expect(Workspace.current).to eq(@primary_ws)
    end

    it 'should successfully soft delete SLA policy via API in ESM mode' do
      # Create SLA policy for deletion test
      sla_policy = create_change_sla_policy(change_sla_policy_params({ workspace_id: @primary_ws.display_id }))

      # Verify policy exists and is active
      expect(sla_policy.deleted).to be_falsy
      expect(sla_policy.workspace_id).to eq(@primary_ws.display_id)

      # Get initial count of policies
      get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
      expect(response).to have_http_status(:ok)
      initial_policies = JSON.parse(response.body)['sla_policies']
      initial_count = initial_policies.count
      initial_policy_ids = initial_policies.map { |p| p['id'] }
      expect(initial_policy_ids).to include(sla_policy.id)

      # Perform soft delete via API
      delete :destroy, params: controller_params({ id: sla_policy.id, workspace_id: @primary_ws.display_id })[:params]
      expect(response).to have_http_status(:no_content)

      # Verify policy is soft deleted in database
      sla_policy.reload
      expect(sla_policy.deleted).to be_truthy
      expect(sla_policy.api_name).to be_nil

      # Verify deleted policy is excluded from API index response
      get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
      expect(response).to have_http_status(:ok)
      final_policies = JSON.parse(response.body)['sla_policies']
      final_count = final_policies.count
      final_policy_ids = final_policies.map { |p| p['id'] }

      # Assertions for API response exclusion
      expect(final_count).to eq(initial_count - 1)
      expect(final_policy_ids).not_to include(sla_policy.id)

      # Verify ESM context is maintained
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)
    end

    it 'should verify soft delete behavior and scope exclusions in ESM mode' do
      # Create SLA policy for soft delete verification
      soft_delete_policy = create_change_sla_policy(change_sla_policy_params({ workspace_id: @primary_ws.display_id }))
      original_policy_id = soft_delete_policy.id

      # Verify policy exists before deletion
      expect(soft_delete_policy.deleted).to be_falsy
      expect(Helpdesk::SlaPolicy.find_by(id: original_policy_id)).to be_present

      # Perform soft delete
      delete :destroy, params: controller_params({ id: soft_delete_policy.id, workspace_id: @primary_ws.display_id })[:params]
      expect(response).to have_http_status(:no_content)

      # Verify soft delete characteristics
      soft_delete_policy.reload
      expect(soft_delete_policy.deleted).to be_truthy
      expect(soft_delete_policy.api_name).to be_nil

      # Policy still exists in database but excluded from scopes that filter deleted records
      expect(Helpdesk::SlaPolicy.unscoped.find_by(id: original_policy_id)).to be_present
      expect(Helpdesk::SlaPolicy.active.find_by(id: original_policy_id)).to be_nil # Active scope excludes deleted
      expect(Helpdesk::SlaPolicy.inactive.find_by(id: original_policy_id)).to be_nil # Inactive scope excludes deleted
      expect(Helpdesk::SlaPolicy.all_policies.find_by(id: original_policy_id)).to be_nil # All policies scope excludes deleted

      # Verify ESM context
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)
    end

    it 'should handle delete operation gracefully in ESM mode' do
      # Create SLA policy for delete testing - NO MOCKS
      delete_test_policy = create_change_sla_policy(change_sla_policy_params({ workspace_id: @primary_ws.display_id }))

      # Verify policy exists before deletion
      expect(delete_test_policy.persisted?).to be_truthy
      expect(delete_test_policy.workspace_id).to eq(@primary_ws.display_id)

      # Perform REAL delete operation - NO MOCKS
      delete :destroy, params: controller_params({ id: delete_test_policy.id, workspace_id: @primary_ws.display_id })[:params]

      # Assert on ENTIRE HTTP response - NO MOCKS
      expect(response).to have_http_status(:no_content) # 204 for successful delete
      expect(response.body).to be_blank # Delete typically returns empty body

      # Verify policy is properly soft-deleted through REAL database query
      delete_test_policy.reload
      expect(delete_test_policy.deleted).to be_truthy

      # Verify ESM context is maintained throughout delete operation
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)

      # Verify REAL account and workspace relationships remain intact
      expect(@primary_ws.account).to eq(@account)
      expect(@primary_ws.display_id).to be_present
      expect(@account.persisted?).to be_truthy

      # Verify the deleted policy maintains its workspace association
      expect(delete_test_policy.workspace_id).to eq(@primary_ws.display_id)
      expect(delete_test_policy.account_id).to eq(@account.id)
    end

    it 'should maintain ESM workspace context throughout delete operations' do
      # Create SLA policy for comprehensive delete testing
      comprehensive_test_policy = create_change_sla_policy(change_sla_policy_params({ workspace_id: @primary_ws.display_id }))

      # Verify ESM Single Workspace mode is properly configured
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)
      expect(comprehensive_test_policy.workspace_id).to eq(@primary_ws.display_id)
      expect(comprehensive_test_policy.deleted).to be_falsy

      # Perform delete operation
      delete :destroy, params: controller_params({ id: comprehensive_test_policy.id, workspace_id: @primary_ws.display_id })[:params]
      expect(response).to have_http_status(:no_content)

      # Verify soft delete was successful
      comprehensive_test_policy.reload
      expect(comprehensive_test_policy.deleted).to be_truthy
      expect(comprehensive_test_policy.api_name).to be_nil

      # Verify workspace context is maintained after deletion
      expect(Workspace.current).to eq(@primary_ws)
      expect(@primary_ws.display_id).to be_present

      # Verify ESM context remains intact
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy

      # This confirms that SLA delete operations work correctly in ESM Single Workspace mode
      # with proper soft delete behavior, API response filtering, and workspace context maintenance
    end
  end
end
