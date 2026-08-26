# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FreshserviceSdk::Msp::Controller::Callbacks, type: :controller do
  include WorkspacesHelper
  setup :activate_authlogic

  describe "#invalid configuration" do
    context 'for account callbacks' do
      context 'when mode is missing' do
        it 'raises an error' do
          expect do
            Class.new(ActionController::Base) do
              include FreshserviceSdk::Msp::Controller::Callbacks
              before_action_for_account :test_method

              def index
                render json: @response_data
              end

              private

              def test_method
                @response_data = { success: true }
              end
            end
          end.to raise_error(ArgumentError, 'mode is missing')
        end
      end

      context 'when mode is invalid' do
        it 'raises an error' do
          expect do
            Class.new(ActionController::Base) do
              include FreshserviceSdk::Msp::Controller::Callbacks
              before_action_for_account :test_method, mode: :random

              def index
                render json: @response_data
              end

              private

              def test_method
                @response_data = { success: true }
              end
            end
          end.to raise_error(ArgumentError, 'invalid mode - random')
        end
      end
    end

    context 'for workspace callbacks' do
      context 'when strategy is missing' do
        it 'raises an error' do
          expect do
            Class.new(ActionController::Base) do
              include FreshserviceSdk::Msp::Controller::Callbacks
              before_action_for_workspace :test_method

              def index
                render json: @response_data
              end

              private

              def test_method
                @response_data = { success: true }
              end
            end
          end.to raise_error(ArgumentError, 'strategy is missing')
        end
      end

      context 'when strategy is invalid' do
        it 'raises an error' do
          expect do
            Class.new(ActionController::Base) do
              include FreshserviceSdk::Msp::Controller::Callbacks
              before_action_for_workspace :test_method, strategy: :random

              def index
                render json: @response_data
              end

              private

              def test_method
                @response_data = { success: true }
              end
            end
          end.to raise_error(ArgumentError, 'invalid strategy - random')
        end
      end
    end
  end

  describe "#callbacks_for_account" do
    # TODO: Remove Rails/ApplicationController cop configuration when moving to gem
    # Since our ApplicationController has a lot of other things, we are using ActionController::Base here
    controller(ActionController::Base) do
      include FreshserviceSdk::Msp::Controller::Callbacks
      before_action_for_account :itsm_before_callback, mode: :itsm
      after_action_for_account mode: :itsm do
        response.headers['X-Account-Mode'] = 'itsm'
      end
      before_action_for_account :msp_before_callback, mode: :msp
      after_action_for_account mode: :msp do
        response.headers['X-Account-Mode'] = 'msp'
      end

      def index
        render json: @response_data
      end

      private

      def itsm_before_callback
        @response_data = { itsm: true }
      end

      def msp_before_callback
        @response_data = { msp: true }
      end
    end

    context "when the account is ITSM" do
      it "returns from itsm before callback" do
        get :index
        expect(response).to have_http_status(:success)
        expect(parsed_response['itsm']).to be_truthy
        expect(response.headers['X-Account-Mode']).to eq('itsm')
      end
    end

    context "when the account is MSP", account_mode: :msp do
      it "returns from msp before callback" do
        get :index
        expect(response).to have_http_status(:success)
        expect(parsed_response['msp']).to be_truthy
        expect(response.headers['X-Account-Mode']).to eq('msp')
      end
    end
  end

  describe "#callbacks_for_workspace" do
    let(:workspace) do
      create_workspace
    end

    controller(ActionController::Base) do
      include FreshserviceSdk::Msp::Controller::Callbacks
      before_action :set_workspace
      before_action_for_workspace :workspace_before_callback, strategy: :workspace
      after_action_for_workspace strategy: :workspace do
        response.headers['X-Workspace-Strategy'] = 'workspace'
      end
      before_action_for_workspace :client_before_callback, strategy: :client
      after_action_for_workspace strategy: :client do
        response.headers['X-Workspace-Strategy'] = 'client'
      end

      def index
        @response_data ||= { callbacks_executed: false }
        render json: @response_data
      end

      private

      def set_workspace
        Workspace.find_by(display_id: params[:workspace_id]).make_current
      end

      def workspace_before_callback
        @response_data = { workspace: true }
      end

      def client_before_callback
        @response_data = { client: true }
      end
    end

    context "when strategy is not present" do
      it "doesnt execute any callback" do
        get :index, params: { workspace_id: workspace.display_id }
        expect(response).to have_http_status(:success)
        expect(parsed_response['callbacks_executed']).to be_falsey
        expect(response.headers['X-Workspace-Strategy']).to be_nil
      end
    end

    context "when strategy is workspace" do
      before do
        workspace.create_workspace_strategy(strategy_type: :workspace, meta_data: {})
      end

      it "returns from workspace before callback" do
        get :index, params: { workspace_id: workspace.display_id }
        expect(response).to have_http_status(:success)
        expect(parsed_response['workspace']).to be_truthy
        expect(response.headers['X-Workspace-Strategy']).to eq('workspace')
      end
    end

    context "when strategy is client", account_mode: :msp do
      before do
        workspace.create_workspace_strategy(strategy_type: :client, meta_data: {})
      end

      it "returns from client before callback" do
        get :index, params: { workspace_id: workspace.display_id }
        expect(response).to have_http_status(:success)
        expect(parsed_response['client']).to be_truthy
        expect(response.headers['X-Workspace-Strategy']).to eq('client')
      end
    end
  end
end
