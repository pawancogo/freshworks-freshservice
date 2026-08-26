# frozen_string_literal: true

require 'spec_helper'

describe Itil::MultiplePortalsController, '#launch_to_everyone - validate_main_portal_launch', type: :controller do
  include Itil::ItilModuleHelper
  include Itil::MultiportalHelper

  setup :activate_authlogic

  before_all do
    @account.make_current
    @account.add_feature(:msp_plugin)
    @account.enable_skip_portal_cname_chk!
    RSpec::Mocks.with_temporary_scope do
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({ status: true })
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    end
  end

  before(:each) do
    log_in(@agent)
    allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({ status: true })
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow(Account).to receive(:current).and_return(@account)
    allow_any_instance_of(Account).to receive(:virtual_agent_portal_enabled?).and_return(true)
    allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(true)
  end

  let(:portal) { @account.main_portal_from_cache }
  let(:va_testing_config) do
    {
      enabled: true,
      testing_mode: true,
      testing_group: {
        users: [1],
        start_date: '2024-01-01T00:00:00Z',
        end_date: '2024-12-31T23:59:59Z'
      }
    }
  end

  before(:each) do
    portal.va_testing_config = va_testing_config
    portal.save!
    portal.reload
  end

  describe 'when account has single portal (validation skipped)' do
    before do
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow_any_instance_of(Itil::MultiplePortalsController).to receive(:account_has_single_portal?).and_return(true)
    end

    it 'allows launch without checking workspace mapping' do
      get :launch_to_everyone, params: { id: portal.id }

      expect(response).to have_http_status(:success)
      json_response = JSON.parse(response.body)
      expect(json_response['success']).to be_truthy
    end
  end

  describe 'when multi-portal ITSM account' do
    before do
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow_any_instance_of(Itil::MultiplePortalsController).to receive(:account_has_single_portal?).and_return(false)
    end

    context 'when portal is the main portal' do
      before do
        allow(portal).to receive(:main_portal?).and_return(true)
      end

      it 'returns unprocessable_entity when main portal is not globally workspace mapped' do
        allow(portal).to receive(:global_workspace_mapped?).and_return(false)
        allow(@account).to receive(:portals).and_return(double(find_by: portal, find: portal))
        allow(controller).to receive(:current_account).and_return(@account)
        allow(controller).to receive(:portal).and_return(portal)

        get :launch_to_everyone, params: { id: portal.id }

        expect(response).to have_http_status(:unprocessable_entity)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to eq(I18n.t('errors.messages.portal_not_mapped_to_global_workspace'))
      end

      it 'allows launch when main portal is globally workspace mapped' do
        allow(portal).to receive(:global_workspace_mapped?).and_return(true)
        allow(@account).to receive(:portals).and_return(double(find_by: portal, find: portal))

        get :launch_to_everyone, params: { id: portal.id }

        expect(response).to have_http_status(:success)
        json_response = JSON.parse(response.body)
        expect(json_response['success']).to be_truthy
      end
    end

    context 'when portal is not the main portal' do
      it 'skips validation and allows launch' do
        allow(portal).to receive(:main_portal?).and_return(false)
        allow(@account).to receive(:portals).and_return(double(find_by: portal, find: portal))

        get :launch_to_everyone, params: { id: portal.id }

        expect(response).to have_http_status(:success)
      end
    end

    context 'when portal lookup returns nil' do
      it 'skips validation and allows launch' do
        allow(controller).to receive(:portal).and_return(nil)
        allow(@account).to receive(:portals).and_return(double(find_by: nil, find: portal))

        get :launch_to_everyone, params: { id: portal.id }

        expect(response).to have_http_status(:success)
      end
    end
  end
end
