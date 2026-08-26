# frozen_string_literal: true

require_relative '../../spec_helper'
RSpec.describe Change::DevopsController, type: :controller, v2_controller: true do
   routes { Change::Engine.routes }

   include Itil::ChangeHelper

   before(:each) do
     Account.current.add_feature(:devops_platform)
     Account.current.add_feature(:itil_modules)
     setup
   end

   def wrap_cname(params = {})
     { devop: params }
   end

   let(:change) { create_change }
   let(:disassociate_response) { {status: 202} }
   let(:associated_urls) { {associated_entity_urls: []} }
   let(:pull_requests_list_response) { {organisation_name: Faker::Name.name, source_branch: Faker::Internet.url, target_branch: Faker::Internet.url, repo_html_url: Faker::Internet.url} }

   describe 'work_item' do

     before(:each) do
       @entity_type = ::DevopsPlatform::Constants::WORK_ITEM
       stub_private_api
     end

     it 'should return 404 when change is not present' do
       work_item_list = { pull_requests: [ list_response(change).merge!({project: Faker::Name.name, type: Faker::Name.name}) ] }
       allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(work_item_list.to_json)
       get :index, controller_params({ id: change.id, type: 'itil_changes', entity_type: @entity_type})
       expect(response.status).to eq(404)
     end

     it 'should list work_item requests' do
       work_item_list = { pull_requests: [ list_response(change).merge!({project: Faker::Name.name, type: Faker::Name.name}) ] }
       allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(work_item_list.to_json)
       get :index, controller_params({ id: change.display_id, type: 'itil_changes', entity_type: @entity_type})
       expect(JSON.parse(response.body)).to eq(work_item_list.with_indifferent_access)
     end

     it 'should associate work_item' do
       allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associate(change).to_json)
       post :associate, construct_params({application_type: 'github', connection_id: 1, work_item_urls: [Faker::Internet.url], id: change.display_id, type: 'itil_changes', entity_type: @entity_type, application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word, repo: Faker::Lorem.word}}, false)
       expect(JSON.parse(response.body)).to eq(associate(change).with_indifferent_access)
     end

     it 'should dissociate work_item' do
       mock_body = { message: 'accepted' }
       allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 202, body: mock_body.to_json))
       put :disassociate, construct_params({id: change.display_id, type: 'itil_changes', entity_type: @entity_type, disassociate_ids: [12]})
       expect(JSON.parse(response.body)).to eq(mock_body.with_indifferent_access)
     end

     it 'params should encapsulate parent entity for dissociate' do
       mock_body = { message: 'accepted' }
       allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 202, body: mock_body.to_json))
       expect_any_instance_of(Change::DevopsController).to receive(:encapsulate_parent_in_params).and_call_original
       put :disassociate, construct_params({id: change.display_id, type: 'itil_changes', entity_type: @entity_type, disassociate_ids: [12]})
       expect(JSON.parse(response.body)).to eq(mock_body.with_indifferent_access)
     end
   end

   describe 'pull_request_urls' do

     before(:each) do
       @entity_type = DevopsPlatform::Constants::PULL_REQUEST
       stub_private_api
     end

     it 'should list pull_request requests' do
       pull_request_list = { pull_requests: [ list_response(change).merge!(pull_requests_list_response) ] }
       allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(pull_request_list.to_json)
       get :index, controller_params({ id: change.display_id, type: 'itil_changes', entity_type: @entity_type})
       expect(JSON.parse(response.body)).to eq(pull_request_list.with_indifferent_access)
     end
     it 'should associate pull_requests' do
       allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associate(change).to_json)
       post :associate, construct_params({application_type: 'github', connection_id: 1, pull_request_urls: [Faker::Internet.url], id: change.display_id, type: 'itil_changes', entity_type: @entity_type, application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word, repo: Faker::Lorem.word}}, false)
       expect(JSON.parse(response.body)).to eq(associate(change).with_indifferent_access)
     end

     it 'should dissociate pull_requests' do
       mock_body = { message: 'accepted' }
       allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 202, body: mock_body.to_json))
       put :disassociate, construct_params({id: change.display_id, type: 'itil_changes', entity_type: @entity_type, disassociate_ids: [12]})
       expect(JSON.parse(response.body)).to eq(mock_body.with_indifferent_access)
     end
   end

   describe 'associated urls' do
    it 'should list associated_urls' do
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associated_urls.to_json)
      get :associated_urls, controller_params({ id: change.display_id, type: 'itil_changes', entity_type: DevopsPlatform::Constants::PULL_REQUEST})
      expect(JSON.parse(response.body)).to eq(associated_urls.with_indifferent_access)
    end
  end

   describe 'invald inputs' do
     context 'pull_requests' do
       it 'should not list pull_requests if validation fails' do
         pull_request_list = { pull_requests: [ list_response(change).merge!(pull_requests_list_response) ] }
         allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(pull_request_list.to_json)
         get :index, controller_params({ id: change.display_id, type: 'itil_changes', entity_type: @entity_type, per_page: 100})
         match_json([bad_request_error_pattern('per_page', :per_page_invalid, max_value: 30, code: :invalid_value)])
       end

       it 'should not associate pull_requests if validation fails' do
         allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associate(change).to_json)
         post :associate, controller_params({application_type: 'github', pull_request_urls: [Faker::Internet.url], id: change.display_id, type: 'itil_changes', entity_type: @entity_type, application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word, repo: Faker::Lorem.word}}, false)
         match_json([bad_request_error_pattern('connection_id', :missing_field)])
       end

       it 'should not disassociate pull_requests if validation fails' do
         allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(disassociate_response.to_json)
         put :disassociate, controller_params({id: change.display_id, type: 'itil_changes', entity_type: @entity_type, disassociate_id: [12] })
         match_json([bad_request_error_pattern('disassociate_ids', :missing_field)])
       end
     end

     context 'work_item' do
       it 'should not list work_item if validation fails' do
         work_item_list = { pull_requests: [ list_response(change).merge!({project: Faker::Name.name, type: Faker::Name.name}) ] }
         allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(work_item_list.to_json)
         get :index, controller_params({ id: change.display_id, type: 'itil_changes', entity_type: @entity_type, per_page: 100})
         match_json([bad_request_error_pattern('per_page', :per_page_invalid, max_value: 30, code: :invalid_value)])
       end

       it 'should not associate work_item if validation fails' do
         allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associate(change).to_json)
         post :associate, controller_params({application_type: 'github', pull_request_urls: [Faker::Internet.url], id: change.display_id, type: 'itil_changes', entity_type: @entity_type, application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word, repo: Faker::Lorem.word}}, false)
         match_json([bad_request_error_pattern('connection_id', :missing_field)])
       end

       it 'should not disassociate work_item if validation fails' do
         allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(disassociate_response.to_json)
         put :disassociate, controller_params({id: change.display_id, type: 'itil_changes', entity_type: @entity_type, disassociate_id: [12] })
         match_json([bad_request_error_pattern('disassociate_ids', :missing_field)])
       end
     end

     context 'pipeline_run' do
       it 'should not list pipeline_run if validation fails' do
         pipeline_run_list = { pipeline_runs: [list_response(change).merge!({ project: Faker::Name.name, type: Faker::Name.name })] }
         allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(pipeline_run_list.to_json)
         get :index, controller_params({ id: change.display_id, type: 'itil_changes', entity_type: DevopsPlatform::Constants::PIPELINE_RUN, per_page: 100 })
         match_json([bad_request_error_pattern('per_page', :per_page_invalid, max_value: 30, code: :invalid_value)])
       end

       it 'should not associate pipeline_run if validation fails' do
         allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associate(change).to_json)
         post :associate, controller_params({ application_type: 'azure_devops', pipeline_run_url: Faker::Internet.url, id: change.display_id, type: 'itil_changes', entity_type: DevopsPlatform::Constants::PIPELINE_RUN, application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word, repo: Faker::Lorem.word } }, false)
         match_json([bad_request_error_pattern('connection_id', :missing_field)])
       end

       it 'should not disassociate pipeline_run if validation fails' do
         allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(disassociate_response.to_json)
         put :disassociate, controller_params({ id: change.display_id, type: 'itil_changes', entity_type: DevopsPlatform::Constants::PIPELINE_RUN, disassociate_id: [12] })
         match_json([bad_request_error_pattern('disassociate_ids', :missing_field)])
       end
     end
   end

   describe 'pipeline_run' do
     before(:each) do
       @entity_type = DevopsPlatform::Constants::PIPELINE_RUN
       stub_private_api
     end

     it 'should list pipeline_run requests' do
       pipeline_run_list = { pipeline_runs: [list_response(change).merge!({ project: Faker::Name.name, type: Faker::Name.name })] }
       allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(pipeline_run_list.to_json)
       get :index, controller_params({ id: change.display_id, type: 'itil_changes', entity_type: @entity_type })
       expect(JSON.parse(response.body)).to eq(pipeline_run_list.with_indifferent_access)
     end

     it 'should associate pipeline_run' do
       allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associate(change).to_json)
       post :associate, construct_params({ application_type: 'azure_devops', connection_id: 1, pipeline_run_url: Faker::Internet.url, id: change.display_id, type: 'itil_changes', entity_type: @entity_type, application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word } }, false)
       expect(JSON.parse(response.body)).to eq(associate(change).with_indifferent_access)
     end

     it 'should dissociate pipeline_run' do
       mock_body = { message: 'accepted' }
       allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 202, body: mock_body.to_json))
       put :disassociate, construct_params({ id: change.display_id, type: 'itil_changes', entity_type: @entity_type, disassociate_ids: [12] })
       expect(JSON.parse(response.body)).to eq(mock_body.with_indifferent_access)
     end

     it 'should render 404 when change is not present' do
       pipeline_run_list = { pipeline_runs: [list_response(change).merge!({ project: Faker::Name.name, type: Faker::Name.name })] }
       allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(pipeline_run_list.to_json)
       get :index, controller_params({ id: change.id, type: 'itil_changes', entity_type: @entity_type })
       expect(response.status).to eq(404)
     end
   end

   describe 'jira' do
     it 'should associate workitem if application_type is jira' do
       allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associate(change).to_json)
       post :associate, controller_params({application_type: Itil::CredentialsConstants::DEVOPS_APP_NAME[2], connection_id: 1, work_item_urls: [Faker::Internet.url], id: change.display_id, type: 'itil_changes', entity_type: ::DevopsPlatform::Constants::WORK_ITEM, application_config: { host_name: Faker::Lorem.word}}, false)
       expect(JSON.parse(response.body)).to eq(associate(change).with_indifferent_access)
       expect(response.status).to eq(200)
     end
   end

   it 'should not associate if the entity is soft deleted' do
     change.deleted = true
     change.save
     allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associate(change).to_json)
     post :associate, controller_params({application_type: Itil::CredentialsConstants::DEVOPS_APP_NAME[2], connection_id: 1, work_item_urls: [Faker::Internet.url], id: change.display_id, type: 'itil_changes', entity_type: ::DevopsPlatform::Constants::WORK_ITEM, application_config: { host_name: Faker::Lorem.word}}, false)
     expect(JSON.parse(response.body)['message']).to eq(ErrorConstants::ERROR_MESSAGES[:cannot_perform_action_on_deleted_change])
     expect(response.status).to eq(403)
   end

   it 'should not disassociate if the entity is soft deleted' do
     change.deleted = true
     change.save
     allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(associate(change).to_json)
     put :disassociate, controller_params({id: change.display_id, type: 'itil_changes', entity_type: @entity_type, disassociate_id: [12] })
     expect(JSON.parse(response.body)['message']).to eq(ErrorConstants::ERROR_MESSAGES[:cannot_perform_action_on_deleted_change])
     expect(response.status).to eq(403)
   end

   private

   def associate(change)
     {
       status: 202,
       pull_requests: [{}, {}],
       callback_url: "api/_/changes/#{change.id}/associate_status"
     }
   end

   def list_response(change)
     {
       id: Faker::Number.number(digits: 1),
       entity_id: change.id,
       entity_url: Faker::Internet.url,
       entity_web_url: Faker::Internet.url,
       title: Faker::Name.name,
       created_at: '',
       reporter: Faker::Name.name,
       organisation_name: Faker::Name.name,
       assignee: Faker::Name.name,
       status: Faker::Name.name,
       source: 'azure_devops',
       entity_created_time: ''
     }
   end
 end
