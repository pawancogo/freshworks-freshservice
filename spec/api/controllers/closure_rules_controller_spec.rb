# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ClosureRulesController, type: :controller, v2_controller: true do
  include ClosureRulesHelper

  before do
    setup
    clean_up_config
  end

  describe '#GET index' do
    shared_context 'ticket closure rules index' do
      it 'lists ticket closure rules' do
        if respond_to?(:mock_msp_config_data) && mock_msp_config_data
          allow(Workspace).to receive(:current).and_return(Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
          allow(Config).to receive(:find_by).with(config_type: Config::TYPES[:ws_closure_rules_ticket], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).and_return(@closure_rules)
        end
        get :index, params: controller_params[:params]
        expect(response).to have_http_status(:ok)
        expect(ticket_rules_hash).to eq(parsed_response['closure_rules'])
      end
    end

    shared_context 'problem closure rules index' do
      it 'lists problem closure rules' do
        get :index, params: controller_params(type: 'problem')[:params]
        expect(response).to have_http_status(:ok)
        expect(problem_rules_hash).to eq(parsed_response['closure_rules'])
      end
    end

    context 'when account is in ITSM mode' do
      context 'ticket closure rules' do

        before { create_closure_rules }

        include_context 'ticket closure rules index'
      end

      context 'problem closure rules' do
        before { create_closure_rules(:problem) }

        include_context 'problem closure rules index'
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      let(:mock_msp_config_data) { true }
      context 'ticket closure rules' do
        before { create_ws_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

        include_context 'ticket closure rules index'
      end

      # context 'problem closure rules' do
      #   before { create_ws_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, :problem) }
      #
      #   include_context 'problem closure rules index'
      # end
    end

    context 'when ITIL modules feature is absent' do
      before do
        Account.current.features.itil_modules.destroy
        create_closure_rules(:problem)
      end

      after { Account.current.features.itil_modules.create }

      it 'returns 403' do
        get :index, params: controller_params(type: 'problem')[:params]
        expect(response).to have_http_status(:forbidden)
        expect(parsed_response['code']).to eq('require_feature')
      end
    end
  end

  describe '#PUT update_ticket_rules' do
    shared_context 'update ticket rules' do
      it 'updates ticket closure rules' do
        put :update_ticket_rules, params: { ticket: ticket_rules_hash, format: 'json' }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['success']).to be_truthy
      end
    end

    context 'when account is in ITSM mode' do
      before { create_closure_rules }

      include_context 'update ticket rules'
    end

    context 'when account is in MSP mode', account_mode: :msp do
      before { create_ws_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      include_context 'update ticket rules'
    end
  end

  describe '#PUT update_problem_rules' do
    shared_context 'update problem rules' do
      it 'updates problem closure rules' do
        put :update_problem_rules, params: { problem: problem_rules_hash, format: 'json' }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['success']).to be_truthy
      end
    end

    context 'when account is in ITSM mode' do
      before { create_closure_rules(:problem) }

      include_context 'update problem rules'
    end

    # context 'when account is in MSP mode', account_mode: :msp do
    #   before { create_ws_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, :problem) }
    #
    #   include_context 'update problem rules'
    # end

    context 'when ITIL modules feature is absent' do
      before { Account.current.features.itil_modules.destroy }
      after { Account.current.features.itil_modules.create }

      it 'returns 403' do
        put :update_problem_rules, params: controller_params(problem: problem_rules_hash)[:params]
        expect(response).to have_http_status(:forbidden)
        expect(parsed_response['code']).to eq('require_feature')
      end
    end
  end

  def clean_up_config
    Config.where(config_type: ::Config::TYPES[:closure_rules_problem]).destroy_all
    Config.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
  end
end
