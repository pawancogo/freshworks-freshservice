# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Scoper::ClosureRules do
  include WorkspaceTestHelper
  include ClosureRulesHelper

  let(:test_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false) }

  subject { described_class.new(mod: :closure_rules, workspace: test_workspace, config_type: config_type).call }

  describe '#call' do
    context 'for ITSM mode' do
      context 'when workspace is present' do
        context 'when config_type is ticket' do
          let(:config_type) { :ticket }

          it 'fetches ticket closure rules specific to the workspace' do
            expect(subject).to eql(Config.ws_closure_rules_ticket_config(test_workspace))
          end
        end

        context 'when config_type is problem' do
          let(:config_type) { :problem }

          it 'fetches problem closure rules specific to the workspace' do
            expect(subject).to eql(Config.ws_closure_rules_problem_config(test_workspace))
          end
        end
      end
    end

    context 'for MSP mode', account_mode: :msp do
      context 'when config_type is ticket' do
        let(:config_type) { :ticket }

        before do
          create_ws_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        end

        # it 'fetches ticket closure rules based on account scope' do
        #   expect(subject).to eql(Config.ws_closure_rules_ticket_config(@account.global_workspace_from_cache))
        # end
      end

      context 'when config_type is problem' do
        let(:config_type) { :problem }

        before do
          create_ws_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, :problem)
        end

        it 'fetches problem closure rules based on account scope' do
          expect(subject).to eql(Config.ws_closure_rules_problem_config(@account.global_workspace_from_cache))
        end
      end
    end
  end
end
