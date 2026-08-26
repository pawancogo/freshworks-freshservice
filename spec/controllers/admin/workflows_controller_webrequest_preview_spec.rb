# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/routes_helper'

RSpec.describe Admin::WorkflowsController, type: :controller do
  setup :activate_authlogic
  include RoutesHelper
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include SendEmailTransformerHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Itil::BoLegoHelper
  include ItamSpecHelper

  before(:each) { login_admin }

  before_all { @account.features.workflow.create }

  describe 'webrequest test preview param helpers' do
    let(:controller) { Admin::WorkflowsController.new }
    let(:render_hash_data) { { 'ticket' => { 'subject' => 'Resolved' } } }
    let(:invalid_json_message) { I18n.t('js_translations.execution_logs.invalid_json_format') }

    before do
      allow(controller).to receive(:render_test_app_response)
    end

    describe '#resolve_webrequest_test_param!' do
      it 'calls resolve_test_params with web_request options for :params key' do
        controller.params = ActionController::Parameters.new(params: '{"x":1}')
        expect(controller).to receive(:resolve_test_params).with(
          render_hash_data,
          '{"x":1}',
          false,
          { node_type: :web_request }
        ).and_return('{"x":1}')
        expect(controller.send(:resolve_webrequest_test_param!, render_hash_data, :params)).to be true
      end

      it 'calls resolve_test_params with empty options for :authentication key' do
        controller.params = ActionController::Parameters.new(authentication: { auth_type: 1 })
        expect(controller).to receive(:resolve_test_params).with(
          render_hash_data,
          anything,
          false,
          {}
        ).and_return('ok')
        expect(controller.send(:resolve_webrequest_test_param!, render_hash_data, :authentication)).to be true
      end

      it 'renders 400 when params body was non-blank string and resolves to blank' do
        controller.params = ActionController::Parameters.new(params: '{"bad":')
        allow(controller).to receive(:resolve_test_params).and_return('')
        expect(controller).to receive(:render_test_app_response).with(
          400,
          false,
          invalid_json_message
        )
        expect(controller.send(:resolve_webrequest_test_param!, render_hash_data, :params)).to be false
      end
    end

    describe '#normalize_webrequest_test_params_json!' do
      # Use params= like other examples in this file; stubbing :params on a
      # type: :controller example can be overridden by RSpec/Rails and skip
      # the stub (then params[:params] is nil and normalize returns true).
      let(:stub_reader_params_for_normalize) do
        lambda do |**kwargs|
          p = ActionController::Parameters.new
          kwargs.each { |k, v| p[k] = v }
          controller.params = p
          p
        end
      end

      it 'returns true and leaves value unchanged when params[:params] is not a String' do
        h = { 'a' => 1 }
        stub_reader_params_for_normalize.call(params: h)
        expect(controller.send(:normalize_webrequest_test_params_json!)).to be true
        expect(controller.params[:params]).to eq(h)
      end

      it 'sets empty hash when string body is blank' do
        stub_reader_params_for_normalize.call(params: '   ')
        expect(controller.send(:normalize_webrequest_test_params_json!)).to be true
        expect(controller.params[:params]).to eq({})
      end

      it 'parses valid JSON string into a Hash' do
        stub_reader_params_for_normalize.call(params: '{"k":"v"}')
        expect(controller.send(:normalize_webrequest_test_params_json!)).to be true
        expect(controller.params[:params]).to eq('k' => 'v')
      end

      it 'renders 400 on JSON::ParserError' do
        stub_reader_params_for_normalize.call(params: 'not-valid-json-body')
        expect(controller.send(:normalize_webrequest_test_params_json!)).to be false
        expect(controller).to have_received(:render_test_app_response).with(400, false, invalid_json_message)
      end
    end
  end

  describe '#test_app_action webrequest branch' do
    let(:controller) { Admin::WorkflowsController.new }
    let(:webrequest_preview_params) do
      ActionController::Parameters.new.tap do |pr|
        pr['node_type'] = 'webrequest'
        pr['test_params'] = {}
      end
    end

    before do
      allow(controller).to receive(:construct_render_hash).and_return({})
      allow(controller).to receive(:resolve_params_placeholder)
      allow(controller).to receive(:render_test_app_response)
      allow(controller).to receive(:webrequest_test_prepare_flint_url!).and_return('/wf/test/flint-preview')
    end

    it 'returns early when resolve_webrequest_test_param! fails on a later key' do
      p = webrequest_preview_params
      controller.params = p
      allow(controller).to receive(:resolve_webrequest_test_param!).and_return(true, false)
      expect(controller).not_to receive(:normalize_webrequest_test_params_json!)
      expect(controller).not_to receive(:consumer_request_call)

      controller.send(:test_app_action)
    end

    it 'returns early when normalize_webrequest_test_params_json! is false' do
      p = webrequest_preview_params
      controller.params = p
      allow(controller).to receive(:resolve_webrequest_test_param!).and_return(true)
      allow(controller).to receive(:normalize_webrequest_test_params_json!).and_return(false)
      expect(controller).not_to receive(:consumer_request_call)

      controller.send(:test_app_action)
    end

    it 'stops before flint POST when params JSON is invalid after webrequest resolution' do
      invalid_json = I18n.t('js_translations.execution_logs.invalid_json_format')
      p = webrequest_preview_params
      p[:url] = '/wf/test/webrequest-url'
      controller.params = p
      allow(controller).to receive(:resolve_webrequest_test_param!) do |_render_hash, key|
        p[:params] = 'not-valid-json-body' if key == :params
        true
      end
      allow(controller).to receive(:consumer_request_call)

      controller.send(:test_app_action)

      expect(controller).to have_received(:render_test_app_response).with(400, false, invalid_json)
      expect(controller).not_to have_received(:consumer_request_call)
    end
  end

  describe '#webrequest_test_prepare_flint_url!' do
    let(:controller) { Admin::WorkflowsController.new }
    let(:render_hash_data) { {} }
    let(:account_double) do
      double('Account', id: 1, api_v1_deprecated_wf_feature?: false, api_v1_restricted?: false)
    end

    before do
      allow(controller).to receive(:render_test_app_response)
      allow(controller).to receive(:deleted_osr?).and_return(false)
      allow(controller).to receive(:resolve_test_params).and_return('/wf/test/resolved-liquid')
      allow(Account).to receive(:current).and_return(account_double)
      allow(controller).to receive(:current_account).and_return(account_double)
    end

    it 'returns nil and renders invalid URL when verify_url raises a generic error' do
      proxy = double('HttpRequestProxyForWf')
      allow(HttpRequestProxyForWf).to receive(:new).and_return(proxy)
      allow(proxy).to receive(:verify_url).and_raise(StandardError, 'verify failed')
      invalid_url = I18n.t('js_translations.wf_webrequest.invalid_url')

      controller.params = ActionController::Parameters.new(url: '{{ticket.url}}')

      expect(controller.send(:webrequest_test_prepare_flint_url!, render_hash_data)).to be_nil
      expect(controller).to have_received(:render_test_app_response).with(400, false, invalid_url)
    end

    it 'continues when osr_name is present and verify_url raises ProhibitedDomainError' do
      acct = double('Account', id: 99, api_v1_deprecated_wf_feature?: false, api_v1_restricted?: false)
      allow(Account).to receive(:current).and_return(acct)
      allow(controller).to receive(:current_account).and_return(acct)
      allow(controller).to receive(:render_test_app_response)

      proxy = double('HttpRequestProxyForWf')
      allow(HttpRequestProxyForWf).to receive(:new).and_return(proxy)
      allow(proxy).to receive(:verify_url).and_raise(IntegrationServices::Errors::ProhibitedDomainError.new('blocked'))

      controller.params = ActionController::Parameters.new(
        osr_config: { 'name' => 'test_osr' },
        url: '{{ticket.url}}'
      )

      result = controller.send(:webrequest_test_prepare_flint_url!, render_hash_data)
      expect(result).to be_a(String)
      expect(result).to include('99')
      expect(controller).not_to have_received(:render_test_app_response)
    end
  end

  describe '#orchestration_test_app_action_response' do
    let(:controller) { Admin::WorkflowsController.new }
    let(:render_hash) { { 'ticket' => {} } }

    it 're-resolves orch_configs when orch_config_type is dynamic' do
      http_resp = double(status: 200, body: '{}')
      http_client = double(post: http_resp)
      allow(controller).to receive(:resolve_test_params).and_return('param_val', 'orch_cfg_val')
      allow(controller).to receive(:orch_preview_payload).and_return({})
      allow(controller).to receive(:mkp_preview_payload).and_return({})
      allow(controller).to receive(:request_client).and_return(http_client)

      controller.params = ActionController::Parameters.new(
        'orch_config_type' => '2',
        'name' => 'custom_mkp_preview_only_app',
        :params => '{}',
        :orch_configs => '{"orig":1}'
      )

      controller.send(:orchestration_test_app_action_response, render_hash)

      expect(controller.params[:orch_configs]).to eq('orch_cfg_val')
      expect(http_client).to have_received(:post).once
    end
  end
end
