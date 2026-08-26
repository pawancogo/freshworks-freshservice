# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Search::V2::SearchHelper, type: :helper do
  # Anonymous host so we exercise the real module method without a full controller.
  let(:helper_class) do
    Class.new do
      include Search::V2::SearchHelper

      def initialize(current_user:, current_account:, current_portal:)
        @current_user = current_user
        @current_account = current_account
        @current_portal = current_portal
      end

      attr_reader :current_user, :current_account, :current_portal
    end
  end

  describe '#journey_request_fql' do
    let(:user) { instance_double(User, id: 42) }
    let(:inner) { "requester_id:42 AND is_deleted:false" }
    let(:wrapped) { "(#{inner})" }
    let(:es_term) { 'find-me' }
    let(:expected_base) { "~@all:'#{es_term}' AND #{wrapped}" }

    let(:instance) do
      helper_class.new(current_user: user, current_account: account, current_portal: portal).tap do |h|
        h.instance_variable_set(:@es_search_term, es_term)
      end
    end

    before do
      allow(Search::Fql).to receive(:with_non_arch_ws_cond).with(inner).and_return(wrapped)
    end

    context 'when esm_multiple_portals_itsm? is false' do
      let(:account) { instance_double(Account, esm_multiple_portals_itsm?: false) }
      let(:portal) { instance_double(Portal, workspace_display_ids: [1, 2], all_workspaces_mapped?: false) }

      it 'returns only the all-text clause plus Fql-wrapped requester scope' do
        expect(instance.journey_request_fql).to eq(expected_base)
      end
    end

    context 'when esm_multiple_portals_itsm? is true but workspace_display_ids is blank' do
      let(:account) { instance_double(Account, esm_multiple_portals_itsm?: true) }
      let(:portal) { instance_double(Portal, workspace_display_ids: [], all_workspaces_mapped?: false) }

      it 'does not append workspace_id' do
        expect(instance.journey_request_fql).to eq(expected_base)
      end
    end

    context 'when esm_multiple_portals_itsm? is true with ids but all_workspaces_mapped? is true' do
      let(:account) { instance_double(Account, esm_multiple_portals_itsm?: true) }
      let(:portal) { instance_double(Portal, workspace_display_ids: [9], all_workspaces_mapped?: true) }

      it 'does not append workspace_id' do
        expect(instance.journey_request_fql).to eq(expected_base)
      end
    end

    context 'when esm_multiple_portals_itsm? is true, portal has workspace_display_ids, and mapping is partial' do
      let(:account) { instance_double(Account, esm_multiple_portals_itsm?: true) }
      let(:portal) { instance_double(Portal, workspace_display_ids: [100, 200], all_workspaces_mapped?: false) }

      it 'appends workspace_id with comma-separated display ids' do
        expect(instance.journey_request_fql).to eq("#{expected_base} AND workspace_id:100,200")
      end
    end
  end

  # Wiring check: portal suggest search builds journey freshquery through Search::V2::SearchHelper (no HTTP / no ES).
  describe 'Support::SearchV2::SuggestController#get_freshquery for journeyrequest' do
    let(:user) { instance_double(User, id: 55) }
    let(:account) { instance_double(Account, esm_multiple_portals_itsm?: false) }
    let(:portal) { instance_double(Portal) }
    let(:suggest_controller) { Support::SearchV2::SuggestController.new }
    let(:wrapped) { '(requester_scope)' }

    before do
      allow(suggest_controller).to receive(:current_user).and_return(user)
      allow(suggest_controller).to receive(:current_account).and_return(account)
      allow(suggest_controller).to receive(:current_portal).and_return(portal)
      suggest_controller.instance_variable_set(:@es_search_term, 'portal-term')
      allow(Search::Fql).to receive(:with_non_arch_ws_cond)
        .with('requester_id:55 AND is_deleted:false')
        .and_return(wrapped)
    end

    it 'delegates to journey_request_fql' do
      expect(suggest_controller.send(:get_freshquery, 'journeyrequest')).to eq("~@all:'portal-term' AND #{wrapped}")
    end
  end
end
