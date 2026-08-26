# frozen_string_literal: true
require 'spec_helper'
describe PortalsController, type: :controller, v2_controller: true do

  include WorkspaceTestHelper
  include DepartmentsTestHelper

  before { setup unless RSpec.current_example.metadata[:skip_api_v2_setup] }
  before_all do
    @account.make_current
  end

  def setup_portal_assumptions
    allow(Rails.env).to receive(:staging?).and_return(true)
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow_any_instance_of(Portal).to receive(:update_freshid_portal).and_return(nil)
    Account.current.users.first.make_current
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(false)
  end
  def create_portal
    portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
    portal.save!
    portal.reload
  end

  # Portal::Search matches name OR url (and workspace for MSP). Faker values can share substrings
  # with other portals' names/urls, which makes `expect(...length).to eq(1)` flaky. Returns
  # [decoy_portal, portal_to_find] with disjoint name/url tokens.
  def create_two_distinct_portals_for_search
    token = SecureRandom.hex(8)
    decoy = Portal.new(
      name: "spec-portal-decoy-#{token}",
      account_id: @account.id,
      portal_url: "decoy-#{token}.portals-controller-spec.example"
    )
    decoy.save!
    target = Portal.new(
      name: "spec-portal-target-#{token}",
      account_id: @account.id,
      portal_url: "target-#{token}.portals-controller-spec.example"
    )
    target.save!
    [decoy.reload, target.reload]
  end

  def wrap_cname(params)
    { portal: params }
  end

  describe 'GET #index' do
    context 'when listing all portals' do
      before do
        setup_portal_assumptions
        create_portal
        create_portal
      end

      it 'lists all the portals' do
        stub_private_api
        get(:index, params: controller_params[:params])
        assert_response(200)
        expect(JSON.parse(response.body)['portals']).to be_an(Array)
        expect(JSON.parse(response.body)['portals'].length).to eq(Portal.count)
      end

      it 'gets MSP specific Attributes' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        get(:index, params: controller_params[:params])
        expected_keys = %w[workspaces_count workspaces]
        expect(JSON.parse(response.body)['portals']).to all(include(*expected_keys))
        assert_response(200)
      end

    end

    context 'when searching for portals' do

      let(:workspace1) { create_workspace(primary: false) }
      let(:workspace2) { create_workspace(primary: false) }

      it 'filters portals for ESM accounts with name' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
        setup_portal_assumptions
        _decoy, target_portal = create_two_distinct_portals_for_search
        stub_private_api
        attachment_dummy = instance_double(Helpdesk::Attachment)
        allow_any_instance_of(Portal).to receive(:logo).and_return(attachment_dummy)
        allow(attachment_dummy).to receive(:attachment_url_for_api).and_return('test.com')
        name_to_check = target_portal.name
        get(:index, params: controller_params[:params].merge(query: name_to_check))
        assert_response(200)
        expect(JSON.parse(response.body)['portals'].length).to eq(1)
        expect(JSON.parse(response.body)['portals'][0]['name']).to eq(name_to_check)
      end

      it 'filters portals for ESM accounts with url' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
        setup_portal_assumptions
        _decoy, target_portal = create_two_distinct_portals_for_search
        stub_private_api
        name_to_check = target_portal.portal_url
        get(:index, params: controller_params[:params].merge(query: name_to_check))
        assert_response(200)
        expect(JSON.parse(response.body)['portals'].length).to eq(1)
        expect(JSON.parse(response.body)['portals'][0]['portal_url']).to include(name_to_check)
      end

      it 'filters portals for MSP accounts with name' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        setup_portal_assumptions
        _decoy, target_portal = create_two_distinct_portals_for_search
        stub_private_api
        name_to_check = target_portal.name
        get(:index, params: controller_params[:params].merge(query: name_to_check))
        assert_response(200)
        expect(JSON.parse(response.body)['portals'].length).to eq(1)
        expect(JSON.parse(response.body)['portals'][0]['name']).to eq(name_to_check)
      end

      it 'filters portals for MSP accounts with url' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        setup_portal_assumptions
        _decoy, target_portal = create_two_distinct_portals_for_search
        stub_private_api
        name_to_check = target_portal.portal_url
        get(:index, params: controller_params[:params].merge(query: name_to_check))
        assert_response(200)
        expect(JSON.parse(response.body)['portals'].length).to eq(1)
        expect(JSON.parse(response.body)['portals'][0]['portal_url']).to include(name_to_check)
      end

      it 'filters portals for New MSP accounts with client name' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        setup_portal_assumptions
        portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
        portal.save!
        portal.workspace_ids = [workspace1.display_id, workspace2.display_id]
        portal.save!
        portal.reload
        name_to_check = workspace1.name
        get(:index, params: controller_params[:params].merge(query: name_to_check))
        assert_response(200)
      end

      it 'filters portals for Old MSP accounts with department name' do
        stub_const('WorkspaceStrategies::Helpers::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID', ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
        setup_portal_assumptions
        department = create_department
        portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com", department_id: department.id })
        portal.save!
        portal.reload
        name_to_check = department.name
        get(:index, params: controller_params[:params].merge(query: name_to_check))
        expect(JSON.parse(response.body)['portals'].length).to eq(1)
        assert_response(200)
      end
    end

    context '❌ when search returns no results' do
      it 'returns an empty array' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
        setup_portal_assumptions
        get(:index, params: controller_params[:params].merge(query: 'NonExistent'))
        expect(JSON.parse(response.body)['portals'].length).to eq(0)
        assert_response(200)
      end
    end
  end

  describe 'GET #workspaces' do
    let(:workspace1) { create_workspace(primary: false) }
    let(:workspace2) { create_workspace(primary: false) }

    context 'when fetching workspaces for a portal' do
      it 'returns a successful response' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        setup_portal_assumptions
        portal = Portal.new({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
        portal.save!
        portal.workspace_ids = [workspace1.display_id, workspace2.display_id]
        portal.save!
        portal.reload
        get :workspaces, params: construct_params({ id: portal.id })[:params]
        assert_response(200)
        expect(JSON.parse(response.body)['workspaces']).to be_an(Array)
      end
    end

    context '❌ when an invalid portal ID is requested' do
      it 'returns a 404 error' do
        get :workspaces, params: construct_params({ id: 404 })[:params]
        assert_response(404)
      end
    end
  end

  describe '#validate_params', :skip_api_v2_setup do
    it 'permits preferences[sso_redirect] with id, uri, and display_name' do
      controller.params = ActionController::Parameters.new(
        portal: {
          name: 'Portal',
          preferences: {
            tab_color: '#2362D9',
            sso_redirect: {
              id: '959699622288032502',
              uri: 'https://idp.example/sso',
              display_name: 'Okta'
            }
          }
        }
      )

      permitted = controller.send(:validate_params)

      sso = permitted[:preferences][:sso_redirect]
      expect(sso.to_unsafe_h).to eq(
        'id' => '959699622288032502',
        'uri' => 'https://idp.example/sso',
        'display_name' => 'Okta'
      )
    end

    it 'permits sso_redirect when only a subset of keys is sent' do
      controller.params = ActionController::Parameters.new(
        portal: {
          preferences: {
            sso_redirect: {
              uri: 'https://idp.example/sso'
            }
          }
        }
      )

      permitted = controller.send(:validate_params)
      expect(permitted[:preferences][:sso_redirect].to_unsafe_h).to eq('uri' => 'https://idp.example/sso')
    end
  end

end
