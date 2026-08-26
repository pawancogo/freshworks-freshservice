# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe MajorIncident::MiDefaultClosureRuleFixtureService do
  include TicketHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerHelper
  include Import::CustomField

  describe '#call' do

    let!(:it_like_workspaces) { Account.current.workspaces_from_cache.select { |ws| ws.it_like_template? && ws.visible? } }

    before do
      allow(::Config).to receive(:clear_cache_for)
      allow(Workspace).to receive(:make_current).and_call_original
      allow(Workspace).to receive(:reset_current).and_call_original
      subject.call
    end

    describe '#seed_major_incident_closure_rule' do
      it 'should seed major incident closure rule for tickets' do
        it_like_workspaces.each do |workspace|
          existing_config = ::Config.ws_closure_rules_ticket_config(workspace)
          expect(existing_config[:ticket][:major_incident]).to_not be_nil
          expect(existing_config[:ticket][:major_incident]).to eql(Admin::ClosureRulesHelper.mi_closure_rule_config)
        end
      end
    end
  end
end
