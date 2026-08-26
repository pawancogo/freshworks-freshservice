# frozen_string_literal: true

require 'spec_helper'
require_relative('../../../../../components/ams/spec/helpers/ams/alerts_helper')

describe Search::V2::SuggestController, 'Device42 search coverage', type: :controller do
  include TicketHelper
  include GroupHelper
  include RolesHelper
  include Itil::ItilModuleHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include(Ams::AlertsHelper)
  include WorkspacesHelper
  include SolutionsHelper
  include WorkspaceTestHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper

  setup :activate_authlogic

  before_all do
    new_group = create_group(@account)
    @device42_role = create_role({
      name: Faker::Name.name,
      privilege_list: ['manage_tickets', '0', 'view_ci', 'manage_configuration_settings', '', 'edit_note_own', '0', '0', 'view_admin', 'edit_note_own', '0', '0', 'view_admin'],
      modules_scope: {'tickets_scope' => '0', 'cmdb_scope' => '12'}
    })
    @device42_user = add_agent(@account, {role_ids: [@device42_role.id], active: true, group_id: new_group.id})
  end

  before(:each) do
    login_admin
    allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
    allow(controller).to receive(:current_account).and_return(Account.current)
  end

  describe '#process_device42_results_suggest coverage' do
    context 'when Device42 results are present' do
      it 'should call process_device42_results_suggest when d42_result has devices' do
        allow(controller).to receive(:privilege?).and_return(false)
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        device42_results = {
          'devices' => [{ 'device_id' => 1, 'name' => 'Test Device' }],
          'resources' => [],
          'assets' => [],
          'softwarecomponents' => []
        }
        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(double('handler', query: device42_results))
        allow(SearchService::Client).to receive(:new).and_return(double('client', multi_query: double('response', records_with_ar_multi: [[], []])))
        expect(controller).to receive(:process_device42_results_suggest).once
        get :index, params: { term: 'test' }, format: :json
        expect(response).to be_successful
      end

      it 'should call process_device42_results_suggest when d42_result has resources' do
        allow(controller).to receive(:privilege?).and_return(false)
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
        device42_results = {
          'devices' => [],
          'resources' => [{ 'id' => 1, 'name' => 'Test Resource' }],
          'assets' => [],
          'softwarecomponents' => []
        }
        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(double('handler', query: device42_results))
        allow(SearchService::Client).to receive(:new).and_return(double('client', multi_query: double('response', records_with_ar_multi: [[], []])))
        expect(controller).to receive(:process_device42_results_suggest).once
        get :index, params: { term: 'test' }, format: :json
        expect(response).to be_successful
      end

      it 'should call process_device42_results_suggest when d42_result has assets' do
        allow(controller).to receive(:privilege?).and_return(false)
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        device42_results = {
          'devices' => [],
          'resources' => [],
          'assets' => [{ 'asset_id' => 1, 'name' => 'Test Asset' }],
          'softwarecomponents' => []
        }
        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(double('handler', query: device42_results))
        allow(SearchService::Client).to receive(:new).and_return(double('client', multi_query: double('response', records_with_ar_multi: [[], []])))
        expect(controller).to receive(:process_device42_results_suggest).once
        get :index, params: { term: 'test' }, format: :json
        expect(response).to be_successful
      end

      it 'should call process_device42_results_suggest when d42_result has software components' do
        allow(controller).to receive(:privilege?).and_return(false)
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        device42_results = {
          'devices' => [],
          'resources' => [],
          'assets' => [],
          'softwarecomponents' => [{ 'id' => 1, 'name' => 'Test Software' }]
        }
        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(double('handler', query: device42_results))
        allow(SearchService::Client).to receive(:new).and_return(double('client', multi_query: double('response', records_with_ar_multi: [[], []])))
        expect(controller).to receive(:process_device42_results_suggest).once
        get :index, params: { term: 'test' }, format: :json
        expect(response).to be_successful
      end
    end

    context 'when Device42 results are empty or nil' do
      it 'should not call process_device42_results_suggest when all d42_result arrays are empty' do
        allow(controller).to receive(:privilege?).and_return(false)
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        device42_results = {
          'devices' => [],
          'resources' => [],
          'assets' => [],
          'softwarecomponents' => []
        }
        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(double('handler', query: device42_results))
        allow(SearchService::Client).to receive(:new).and_return(double('client', multi_query: double('response', records_with_ar_multi: [[], []])))
        expect(controller).not_to receive(:process_device42_results_suggest)
        get :index, params: { term: 'test' }, format: :json
        expect(response).to be_successful
      end

      it 'should not call process_device42_results_suggest when d42_result is nil' do
        allow(controller).to receive(:privilege?).and_return(false)
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_raise(StandardError, 'Search failed')
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
        allow(SearchService::Client).to receive(:new).and_return(double('client', multi_query: double('response', records_with_ar_multi: [[], []])))
        expect(controller).not_to receive(:process_device42_results_suggest)
        get :index, params: { term: 'test' }, format: :json
        expect(response).to be_successful
      end
    end

    context 'when testing top_hits action' do
      it 'should call process_device42_results_suggest in top_hits when Device42 results are present' do
        allow(controller).to receive(:privilege?).and_return(false)
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        device42_results = {
          'devices' => [{ 'device_id' => 1, 'name' => 'Test Device' }],
          'resources' => [],
          'assets' => [],
          'softwarecomponents' => []
        }

        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(
          double('handler', query: device42_results)
        )

        allow(SearchService::Client).to receive(:new).and_return(
          double('client', multi_query: double('response', records_with_ar_multi: [[], []]))
        )

        expect(controller).to receive(:process_device42_results_suggest).once

        get :top_hits, params: { term: 'test' }, format: :json
        expect(response).to be_successful
      end
    end
  end

  describe '#search_d42 method coverage' do
    it 'should handle Device42 search exceptions gracefully' do
      allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_raise(StandardError, 'Device42 service unavailable')
      expect(Rails.logger).to receive(:error).with('Device42 search failed in suggest: Device42 service unavailable')
      expect(NewRelic::Agent).to receive(:notice_error)
      allow(SearchService::Client).to receive(:new).and_return(double('client', multi_query: double('response', records_with_ar_multi: [[], []])))
      get :index, params: { term: 'test' }, format: :json
      expect(response).to be_successful
      expect(controller.instance_variable_get(:@d42_result)).to eq({})
    end

    it 'should call GlobalDevice42SearchHandler with correct parameters' do
      handler_double = double('handler', query: {})
      expect(Search::V2::GlobalDevice42SearchHandler).to receive(:new).with({
        account_id: Account.current.id,
        exact_match: false,
        types: %w[device resource asset softwarecomponent businessservice applicationgroup appcomp],
        es_params: hash_including(:search_term, :account_id, :size)
      }).and_return(handler_double)
      allow(SearchService::Client).to receive(:new).and_return(double('client', multi_query: double('response', records_with_ar_multi: [[], []])))
      get :index, params: { term: 'test' }, format: :json
      expect(response).to be_successful
    end
  end
end
