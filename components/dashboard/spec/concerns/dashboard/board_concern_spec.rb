# frozen_string_literal: true

require_relative '../../spec_helper'

# Concern-level unit coverage for FS-337430.
#
# Pins the archived-workspace guard introduced on
# `Dashboard::BoardConcern#category_scoper` (board_concern.rb:227) at the
# pure-Ruby unit level — no controller, no routing, no HTTP stack — so the
# line + branch coverage on the new compound condition cannot silently
# regress, independent of any HTTP-layer changes. Pairs with the request
# spec at
# `spec/integration/dashboard/widget_data_preview_archived_workspace_spec.rb`
# (TC-61828044) which exercises the same guard end-to-end.
#
# Pattern mirrors other concern unit specs in the repo
# (see `spec/api/controllers/concerns/global_workspace_concern_spec.rb`,
# `spec/models/concerns/*_concern_spec.rb`). Deliberately uses NO Rails type
# tag (`type: :controller` / `type: :request`) so it stays a true unit test.

module Dashboard
  RSpec.describe BoardConcern, type: :unit do
    # Minimal host: a bare class that mixes the concern in and exposes just
    # the two pieces of state `category_scoper` reads — `@module_type` and
    # `current_account`. No ActionController, no routing, no params required
    # for this code path.
    #
    # `before_action` is stubbed as a no-op so the transitive
    # `DefaultLocaleConcern.included` hook (which calls
    # `before_action :set_locale`) does not require a full ActionController
    # base class. Must be defined *before* the `include` so the concern's
    # `included` block can find it.
    let(:host_class) do
      Class.new do
        def self.before_action(*_args, **_kwargs); end

        include Dashboard::BoardConcern
        attr_accessor :module_type, :current_account
      end
    end

    let(:account) { instance_double(Account) }

    let(:host) do
      host_class.new.tap do |h|
        h.module_type     = Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket]
        h.current_account = account
      end
    end

    let(:active_ws_field) do
      instance_double(Helpdesk::TicketField,
                       field_type: 'custom_dropdown',
                       dom_type: 'dropdown',
                       name: 'cf_active',
                       translated_label: 'Active Field',
                       workspace_id: 2,
                       all_multi_select_field?: false,
                       is_default_field?: false)
    end

    let(:archived_ws_field) do
      instance_double(Helpdesk::TicketField,
                       field_type: 'custom_dropdown',
                       dom_type: 'dropdown',
                       name: 'cf_archived',
                       translated_label: 'Archived WS Field',
                       workspace_id: 99,
                       all_multi_select_field?: false,
                       is_default_field?: false)
    end

    # workspace_id: nil exercises the `workspace_id.present?` short-circuit
    # on board_concern.rb:227 so the false-branch of the compound `&&` is
    # kept exercised (single-workspace / account-scoped fields must never
    # be filtered out by this guard).
    let(:global_field) do
      instance_double(Helpdesk::TicketField,
                       field_type: 'custom_dropdown',
                       dom_type: 'dropdown',
                       name: 'cf_global',
                       translated_label: 'Global Field',
                       workspace_id: nil,
                       all_multi_select_field?: false,
                       is_default_field?: false)
    end

    before do
      allow(account).to receive(:archived_ws_ids_from_cache).and_return([99])
      allow(account).to receive(:active_ticket_fields_from_cache)
        .and_return([active_ws_field, archived_ws_field, global_field])
    end

    describe '#category_scoper (archived-workspace exclusion guard)' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: After workspace 99 is archived, the categorised_by builder
      #           must drop ticket dropdowns owned only by that workspace
      #           while still emitting active-workspace fields and
      #           account-scoped fields (workspace_id nil).
      # Impact: Locks the board_concern.rb:227 guard at the unit level so
      #         the line + branch coverage on the new compound condition
      #         cannot silently regress, independent of any HTTP-layer
      #         changes.
      it 'excludes archived-workspace fields and keeps active + account-scoped ones' do
        result = host.send(:category_scoper)
        values = result.map { |entry| entry[:value] }
        expect(values).to include('cf_active')
        expect(values).to include('cf_global')
        expect(values).not_to include('cf_archived')
      end
    end
  end
end
