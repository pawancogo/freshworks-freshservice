# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Itil::MultiselectMethods, type: :helper do
  setup :activate_authlogic
  include TicketHelper
  include Itil::LookupMultiselectCommonMethods
  include WorkspaceHelper

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
  end

  def create_field_mappings
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace_display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.primary_workspace_display_id)
    Workspace.current.clear_ticket_fields_from_cache
  end

  context 'Multi select fields' do
    it 'retrieve multi select field value for tickets' do
      ms_tkt_field = create_multiselect_dropdown_field
      field_choices = ms_tkt_field.picklist_values.pluck(:display_id)
      create_field_mappings
      ticket = create_ticket({custom_field: { "#{ms_tkt_field.name}" => field_choices }})
      multi_select_values = ticket.multi_select_values.multi_dropdown_data
      expect(multi_select_values[ms_tkt_field.prefered_ff_col]).to eql(field_choices)
    end

    it 'retrieve multi lookup field value for tickets' do
      multi_lookup_field = create_multi_lookup_field
      create_field_mappings
      ticket = create_ticket({custom_field: { "#{multi_lookup_field.name}" => @agent.id.to_s }})
      multi_lookup_field_value = ticket.multi_select_values.multi_dropdown_data
      ms_hash = ticket.multi_select_hash
      expect(ms_hash[:values]).to eql([@agent.deactivated_name])
      expect(multi_lookup_field_value[multi_lookup_field.prefered_ff_col]).to eql([@agent.id])
    end

    it 'should return empty multi_select_hash lookup_values for old tickets where additional_data is not present' do
      ticket = create_ticket
      ticket.additional_data.delete
      ticket.reload
      ms_hash = ticket.multi_select_hash
      expect(ms_hash[:lookup_values]).to eq([])
    end

    it 'retrieve multi select field value for ticket template' do
      multi_lookup_field = create_multi_lookup_field
      ticket = create_ticket({custom_field: { "#{multi_lookup_field.name}" => @agent.id.to_s }})
      multi_select_values = ticket.custom_field_via_cache(ms_value: :ember_field, lookup_value: :ember_field)
      expect(multi_select_values[multi_lookup_field.name][0][:id]).to eql(@agent.id)
    end

    it 'create JSON extract query' do
      @module_type = 'ticket'
      result = ms_column_query(%w[mstf01 mstf02])
      expect(result).to eql("JSON_EXTRACT(helpdesk_ticket_ms_values.multi_dropdown_data, '$.mstf01', '$.mstf02' ) IS NOT NULL")
    end

    it 'check if starts with mstf prefix' do
      ms_tkt_field = create_multiselect_dropdown_field
      result = ticket_column_name(ms_tkt_field.prefered_ff_col)
      expect(result).to be(true)
    end

    it 'should return true if starts with mscf prefix' do
      mscf_change_field = "#{Itil::ChangeField::MSCF_COL_PREFIX}#{Faker::Lorem.word}"
      result = change_column_name(mscf_change_field)
      expect(result).to be(true)
    end

    it 'should return true if starts with gf_mscf prefix' do
      gf_mscf_change_field = "#{Itil::ChangeField::GF_MSCF_COL_PREFIX}#{Faker::Lorem.word}"
      result = change_column_name(gf_mscf_change_field)
      expect(result).to be(true)
    end

    it 'should return false if does not starts with mscf prefix' do
      mscf_change_field = "#{Faker::Lorem.word}_#{Itil::ChangeField::MSCF_COL_PREFIX}#{Faker::Lorem.word}"
      result = change_column_name(mscf_change_field)
      expect(result).to be(false)
    end

    it 'should return false if does not starts with gf_mscf prefix' do
      gf_mscf_change_field = "#{Faker::Lorem.word}_#{Itil::ChangeField::GF_MSCF_COL_PREFIX}#{Faker::Lorem.word}"
      result = change_column_name(gf_mscf_change_field)
      expect(result).to be(false)
    end
  end

  describe '#fetch_multiselect_data' do
    let(:subject) { Class.new.include(described_class) }
    let(:field) { double('field', name: 'test_field', prefered_ff_col: 'test_field') }
    let(:msf_value) { [{ id: 1, text: 'Value 1' }, { id: 2, text: 'Value 2' }] }

    context 'when fetch_type is :value_as_str' do
      before do
        allow_any_instance_of(subject).to receive(:module_type).and_return('change')
      end

      it 'should return comma-separated string for multi_select fields' do
        allow(field).to receive(:multi_lookup_field?).and_return(false)
        result = subject.new.fetch_multiselect_data(field, msf_value, :value_as_str)
        expect(result).to eq('Value 1, Value 2')
      end

      it 'should return comma-separated string for multi_lookup fields' do
        allow(field).to receive(:multi_lookup_field?).and_return(true)
        lookup_msf_value = [{ id: 1, value: 'Lookup Value 1' }, { id: 2, value: 'Lookup Value 2' }]
        result = subject.new.fetch_multiselect_data(field, lookup_msf_value, :value_as_str)
        expect(result).to eq('Lookup Value 1, Lookup Value 2')
      end

      it 'should handle empty array' do
        allow(field).to receive(:multi_lookup_field?).and_return(false)
        result = subject.new.fetch_multiselect_data(field, [], :value_as_str)
        expect(result).to eq('')
      end

      it 'should handle empty hash' do
        allow(field).to receive(:multi_lookup_field?).and_return(false)
        result = subject.new.fetch_multiselect_data(field, {}, :value_as_str)
        expect(result).to eq('')
      end
    end
  end

  describe 'multi_select_values pre-build on ticket create' do
    it 'builds an empty row via assign_flexifield and persists it on save' do
      ticket = build_ticket
      ticket.save!
      ticket.reload

      expect(ticket.multi_select_values).to be_present
      expect(ticket.multi_select_values.multi_dropdown_data).to eq({})
      expect(
        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id).count
      ).to eq(1)
    end

    it 'builds an empty row via build_tkt_and_othr_assns' do
      ticket = build_ticket
      ticket.build_tkt_and_othr_assns

      expect(ticket.multi_select_values).to be_present
      expect(ticket.multi_select_values.multi_dropdown_data).to eq({})
    end
  end

  describe '#save_multi_select_fields' do
    describe 'on ticket create (default has_one insert, not after_update)' do
      it 'persists multiselect choices in helpdesk_ticket_ms_values when custom_field is set on create' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        choices = ms_tkt_field.picklist_values.pluck(:display_id).first(2)

        ticket = create_ticket(custom_field: { ms_tkt_field.name => choices })
        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)

        expect(row).to be_present
        expect(row.multi_dropdown_data[ms_tkt_field.prefered_ff_col]).to eq(choices)
      end
    end

    describe 'on ticket update (after_update JSON_MERGE_PATCH / JSON_REMOVE)' do
      it 'merges sequential MSF updates into one helpdesk_ticket_ms_values row (FS-308023)' do
        ms_tkt_field = create_multiselect_dropdown_field
        ms_tkt_field_two = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        expect(
          Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id).count
        ).to eq(1)

        choices_one = ms_tkt_field.picklist_values.pluck(:display_id).first(2)
        choices_two = ms_tkt_field_two.picklist_values.pluck(:display_id).first(2)

        ticket.association(:multi_select_values).reset
        ticket.update_ms_value_data({ ms_tkt_field.prefered_ff_col => choices_one })
        ticket.save!

        ticket.association(:multi_select_values).reset
        ticket.update_ms_value_data({ ms_tkt_field_two.prefered_ff_col => choices_two })
        ticket.save!

        rows = Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(rows.count).to eq(1)
        expect(rows.first.multi_dropdown_data).to include(
          ms_tkt_field.prefered_ff_col => choices_one,
          ms_tkt_field_two.prefered_ff_col => choices_two
        )
      end

      it 'persists both fields when two concurrent stale updates use JSON_MERGE_PATCH (FS-308023)' do
        ms_tkt_field = create_multiselect_dropdown_field
        ms_tkt_field_two = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        choices_one = ms_tkt_field.picklist_values.pluck(:display_id).first(2)
        choices_two = ms_tkt_field_two.picklist_values.pluck(:display_id).first(2)
        col_one = ms_tkt_field.prefered_ff_col
        col_two = ms_tkt_field_two.prefered_ff_col

        # Each "request" loads before either write: empty blob, then updates one field only.
        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)
          .update_all(['multi_dropdown_data = ?', '{}'])

        account = Account.fetch_by_id(@account.id)
        ticket_id = ticket.id
        errors = []
        gate = Mutex.new
        gate_cv = ConditionVariable.new
        ready = 0

        threads = [
          [col_one, choices_one],
          [col_two, choices_two]
        ].map do |col, choices|
          Thread.new do
            ActiveRecord::Base.connection_pool.with_connection do
              account.make_current
              ActsAsTenant.current_tenant = account
              tkt = Helpdesk::Ticket.find(ticket_id)
              tkt.association(:multi_select_values).reset
              tkt.reload
              tkt.update_ms_value_data({ col => choices })

              gate.synchronize do
                ready += 1
                if ready < 2
                  gate_cv.wait(gate, 10)
                else
                  gate_cv.broadcast
                end
              end

              tkt.save_multi_select_fields
            end
          rescue StandardError => e
            gate.synchronize { errors << e }
          end
        end

        threads.each(&:join)
        expect(errors).to be_empty, errors.map(&:message).join('; ')

        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(row.multi_dropdown_data[col_one]).to eq(choices_one)
        expect(row.multi_dropdown_data[col_two]).to eq(choices_two)
      end

      it 'perserves existing keys when adding another field via JSON_MERGE_PATCH' do
        ms_tkt_field = create_multiselect_dropdown_field
        ms_tkt_field_two = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        choices_one = ms_tkt_field.picklist_values.pluck(:display_id).first(2)
        choices_two = ms_tkt_field_two.picklist_values.pluck(:display_id).first(2)
        col_one = ms_tkt_field.prefered_ff_col
        col_two = ms_tkt_field_two.prefered_ff_col

        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)
          .update_all(['multi_dropdown_data = ?', { col_one => choices_one }.to_json])

        ticket.association(:multi_select_values).reset
        ticket.reload
        ticket.update_ms_value_data({ col_two => choices_two })
        ticket.save_multi_select_fields

        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(row.multi_dropdown_data[col_one]).to eq(choices_one)
        expect(row.multi_dropdown_data[col_two]).to eq(choices_two)
      end

      it 'removes a cleared MS field key via JSON_REMOVE when all choices are nullified' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        choices = ms_tkt_field.picklist_values.pluck(:display_id).first(1)
        col = ms_tkt_field.prefered_ff_col
        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)
          .update_all(['multi_dropdown_data = ?', { col => choices }.to_json])

        ticket.association(:multi_select_values).reset
        ticket.reload
        ticket.update_ms_value_data({ col => [] })

        expect(ticket.multi_select_values.changes[:multi_dropdown_data][1]).to eq({})

        ticket.save_multi_select_fields

        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(row.multi_dropdown_data).not_to have_key(col)
      end

      it 'clears one MS field but keeps another via JSON_REMOVE and MERGE_PATCH' do
        ms_tkt_field = create_multiselect_dropdown_field
        ms_tkt_field_two = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        col_one = ms_tkt_field.prefered_ff_col
        col_two = ms_tkt_field_two.prefered_ff_col
        choices_one = ms_tkt_field.picklist_values.pluck(:display_id).first(1)
        choices_two = ms_tkt_field_two.picklist_values.pluck(:display_id).first(2)

        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)
          .update_all(['multi_dropdown_data = ?', { col_one => choices_one, col_two => choices_two }.to_json])

        ticket.association(:multi_select_values).reset
        ticket.reload
        ticket.update_ms_value_data({ col_one => [] })
        ticket.save_multi_select_fields

        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(row.multi_dropdown_data).not_to have_key(col_one)
        expect(row.multi_dropdown_data[col_two]).to eq(choices_two)
      end

      it 'issues JSON_REMOVE without MERGE_PATCH when the in-memory blob is empty after clear' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        col = ms_tkt_field.prefered_ff_col
        choices = ms_tkt_field.picklist_values.pluck(:display_id).first(1)
        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)
          .update_all(['multi_dropdown_data = ?', { col => choices }.to_json])

        ticket.association(:multi_select_values).reset
        ticket.reload
        ticket.update_ms_value_data({ col => [] })

        scope = ticket.send(:ticket_ms_values_scope)
        allow(ticket).to receive(:ticket_ms_values_scope).and_return(scope)
        expect(scope).to receive(:update_all)
          .with(["multi_dropdown_data = JSON_REMOVE(multi_dropdown_data, '$.#{col}')"])
          .and_call_original

        ticket.save_multi_select_fields

        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(row.multi_dropdown_data).not_to have_key(col)
      end

      it 'updates multiselect via custom_field= and ticket.save! (after_update path)' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        new_choices = ms_tkt_field.picklist_values.pluck(:display_id).last(2)
        ticket.custom_field = { ms_tkt_field.name => new_choices }
        ticket.save!

        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(row.multi_dropdown_data[ms_tkt_field.prefered_ff_col]).to eq(new_choices)
      end
    end

    describe 'legacy tickets without a helpdesk_ticket_ms_values row' do
      it 'inserts a row on first update when build_multi_select_values is used' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id).delete_all
        ticket.reload
        ticket.association(:multi_select_values).reset

        choices = ms_tkt_field.picklist_values.pluck(:display_id).first(2)
        ticket.update_ms_value_data({ ms_tkt_field.prefered_ff_col => choices })
        ticket.save!

        rows = Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(rows.count).to eq(1)
        expect(rows.first.multi_dropdown_data[ms_tkt_field.prefered_ff_col]).to eq(choices)
      end

      it 'inserts via save_multi_select_fields when ms row is only built in memory (new_record path)' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id).delete_all
        ticket.reload
        ticket.association(:multi_select_values).reset

        choices = ms_tkt_field.picklist_values.pluck(:display_id).first(2)
        col = ms_tkt_field.prefered_ff_col
        ticket.update_ms_value_data({ col => choices })

        expect(ticket.multi_select_values.new_record?).to be(true)
        expect(Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)).to be_empty

        ticket.save_multi_select_fields

        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(row.ticket_id).to eq(ticket.id)
        expect(row.account_id).to eq(ticket.account_id)
        expect(row.multi_dropdown_data[col]).to eq(choices)
        expect(ticket.multi_select_values.persisted?).to be(true)
      end
    end

    describe 'error handling' do
      it 'notifies NewRelic and raises RecordInvalid when persist fails' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        choices = ms_tkt_field.picklist_values.pluck(:display_id).first(1)
        ticket.association(:multi_select_values).reset
        ticket.update_ms_value_data({ ms_tkt_field.prefered_ff_col => choices })

        allow(ticket).to receive(:persist_ticket_multi_select_dropdown_data!).and_raise(StandardError, 'persist failed')
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))

        expect { ticket.save_multi_select_fields }.to raise_error(ActiveRecord::RecordInvalid) do |error|
          expect(error.record).to eq(ticket)
        end
      end
    end

    describe '#multiselect_dropdown_hash' do
      let(:ticket) { create_ticket }

      it 'parses a JSON string into a hash' do
        payload = { 'mstf01' => [1, 2] }
        expect(ticket.send(:multiselect_dropdown_hash, payload.to_json)).to eq(payload)
      end

      it 'coerces a hash value' do
        payload = { 'mstf01' => [1, 2] }
        expect(ticket.send(:multiselect_dropdown_hash, payload)).to eq(payload)
      end

      it 'returns an empty hash for invalid JSON' do
        expect(ticket.send(:multiselect_dropdown_hash, '{not valid json')).to eq({})
      end

      it 'returns an empty hash for blank values' do
        expect(ticket.send(:multiselect_dropdown_hash, nil)).to eq({})
        expect(ticket.send(:multiselect_dropdown_hash, '')).to eq({})
      end

      it 'uses string parsing when computing change hashes for JSON_MERGE_PATCH' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        col = ms_tkt_field.prefered_ff_col
        old_choices = ms_tkt_field.picklist_values.pluck(:display_id).first(1)
        new_choices = ms_tkt_field.picklist_values.pluck(:display_id).last(2)
        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)
          .update_all(['multi_dropdown_data = ?', { col => old_choices }.to_json])

        ticket.association(:multi_select_values).reset
        ticket.reload
        ticket.update_ms_value_data({ col => new_choices })

        ms_row = ticket.multi_select_values
        old_val, new_val = ms_row.changes[:multi_dropdown_data]
        allow(ms_row).to receive(:changes).and_return(
          multi_dropdown_data: [old_val.is_a?(String) ? old_val : old_val.to_json, new_val]
        )
        allow(ticket).to receive(:multi_select_values).and_return(ms_row)

        ticket.save_multi_select_fields

        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(row.multi_dropdown_data[col]).to eq(new_choices)
      end
    end

    describe '#reset_multi_select_values_memoization' do
      describe 'when association is loaded with a persisted target' do
        it 'refreshes target from ticket_ms_values_scope.first without calling association reset' do
          ms_tkt_field = create_multiselect_dropdown_field
          create_field_mappings
          ticket = create_ticket(custom_field: { ms_tkt_field.name => ms_tkt_field.picklist_values.pluck(:display_id).first(1) })
          ticket.reload
          ticket.multi_select_values

          ms_assoc = ticket.association(:multi_select_values)
          ms_row = ms_assoc.target
          scope = ticket.send(:ticket_ms_values_scope)

          expect(ms_assoc.loaded?).to be(true)
          expect(ms_row.persisted?).to be(true)
          expect(ms_assoc).not_to receive(:reset)
          expect(ms_row).not_to receive(:reload)
          expect(ticket).to receive(:ticket_ms_values_scope).and_return(scope)
          expect(scope).to receive(:first).once.and_call_original

          ticket.send(:reset_multi_select_values_memoization)

          expect(ms_assoc.target).to eq(Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id))
          expect(ms_assoc.loaded?).to be(true)
        end

        it 'removes @multi_select_values hash memo when present' do
          ms_tkt_field = create_multiselect_dropdown_field
          create_field_mappings
          ticket = create_ticket(custom_field: { ms_tkt_field.name => ms_tkt_field.picklist_values.pluck(:display_id).first(1) })
          ticket.reload
          ticket.multi_select_field_values
          expect(ticket.instance_variable_defined?(:@multi_select_values)).to be(true)

          ticket.send(:reset_multi_select_values_memoization)

          expect(ticket.instance_variable_defined?(:@multi_select_values)).to be(false)
        end

        it 'clears hash memoization and association dirty state after JSON update' do
          ms_tkt_field = create_multiselect_dropdown_field
          create_field_mappings
          initial_choices = ms_tkt_field.picklist_values.pluck(:display_id).first(1)
          ticket = create_ticket(custom_field: { ms_tkt_field.name => initial_choices })
          ticket.reload

          ticket.multi_select_field_values
          expect(ticket.instance_variable_defined?(:@multi_select_values)).to be(true)

          new_choices = ms_tkt_field.picklist_values.pluck(:display_id).last(2)
          ticket.association(:multi_select_values).reset
          ticket.update_ms_value_data({ ms_tkt_field.prefered_ff_col => new_choices })
          expect(ticket.multi_select_values.changes).to be_present

          ticket.save_multi_select_fields

          expect(ticket.instance_variable_defined?(:@multi_select_values)).to be(false)
          expect(ticket.multi_select_values.changes).to be_blank
          expect(ticket.multi_select_values.multi_dropdown_data[ms_tkt_field.prefered_ff_col]).to eq(new_choices)
        end
      end

      describe 'when association is not loaded or target is not persisted' do
        it 'resets the association without querying ticket_ms_values_scope when not loaded' do
          ticket = create_ticket
          ticket.reload
          ms_assoc = ticket.association(:multi_select_values)
          ms_assoc.reset

          expect(ms_assoc.loaded?).to be(false)
          expect(ms_assoc).to receive(:reset).and_call_original
          expect(ticket).not_to receive(:ticket_ms_values_scope)

          ticket.send(:reset_multi_select_values_memoization)

          expect(ms_assoc.loaded?).to be(false)
        end

        it 'resets the association without querying ticket_ms_values_scope when target is new_record' do
          ms_tkt_field = create_multiselect_dropdown_field
          create_field_mappings
          ticket = create_ticket
          Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id).delete_all
          ticket.reload
          ticket.association(:multi_select_values).reset

          choices = ms_tkt_field.picklist_values.pluck(:display_id).first(1)
          ticket.build_multi_select_values(multi_dropdown_data: { ms_tkt_field.prefered_ff_col => choices })

          ms_assoc = ticket.association(:multi_select_values)
          expect(ms_assoc.loaded?).to be(true)
          expect(ms_assoc.target.new_record?).to be(true)
          expect(ms_assoc).to receive(:reset).and_call_original
          expect(ticket).not_to receive(:ticket_ms_values_scope)

          ticket.send(:reset_multi_select_values_memoization)

          expect(ms_assoc.loaded?).to be(false)
        end

        it 'does not call remove_instance_variable when @multi_select_values was never set' do
          ticket = create_ticket
          ticket.reload
          ticket.association(:multi_select_values).reset

          expect(ticket.instance_variable_defined?(:@multi_select_values)).to be(false)
          expect(ticket).not_to receive(:remove_instance_variable)

          ticket.send(:reset_multi_select_values_memoization)
        end
      end
    end

    describe 'guards' do
      it 'no-ops when module_type is not ticket' do
        ticket = create_ticket
        allow(ticket).to receive(:module_type).and_return('change')

        expect(ticket).not_to receive(:persist_ticket_multi_select_dropdown_data!)
        ticket.save_multi_select_fields
      end

      it 'no-ops when multi_select_values has no pending changes' do
        ticket = create_ticket
        ticket.reload
        ticket.association(:multi_select_values).reset
        ticket.reload

        scope = ticket.send(:ticket_ms_values_scope)
        expect(scope).not_to receive(:update_all)
        ticket.save_multi_select_fields
      end

      it 'no-ops when multi_dropdown_data was not changed' do
        create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        allow(ticket.multi_select_values).to receive(:changes).and_return('ticket_id' => [nil, ticket.id])
        scope = ticket.send(:ticket_ms_values_scope)
        expect(scope).not_to receive(:update_all)
        ticket.save_multi_select_fields
      end
    end

    describe 'when multi_select_values row is absent (blank guard)' do
      it 'no-ops without calling persist when the ms row was deleted and association reset' do
        ticket = create_ticket
        ticket.reload
        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id).delete_all
        ticket.association(:multi_select_values).reset

        expect(ticket.multi_select_values).to be_nil
        expect(ticket).not_to receive(:persist_ticket_multi_select_dropdown_data!)
        expect { ticket.save_multi_select_fields }.not_to raise_error
      end

      it 'no-ops when dependent destroy removed the child before after_update runs' do
        ticket = create_ticket
        ticket.reload

        expect(ticket.multi_select_values).to be_present
        ticket.multi_select_values.destroy!
        ticket.association(:multi_select_values).reset

        expect(ticket.multi_select_values).to be_nil
        scope = ticket.send(:ticket_ms_values_scope)
        expect(scope).not_to receive(:update_all)
        expect { ticket.save_multi_select_fields }.not_to raise_error
      end
    end

    describe 'resilience and idempotency' do
      it 'is safe to call twice after a successful persist (no duplicate writes)' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        choices = ms_tkt_field.picklist_values.pluck(:display_id).first(2)
        col = ms_tkt_field.prefered_ff_col
        ticket.association(:multi_select_values).reset
        ticket.update_ms_value_data({ col => choices })

        ticket.save_multi_select_fields
        persisted_data = Helpdesk::TicketMsValue.find_by(
          account_id: ticket.account_id, ticket_id: ticket.id
        ).multi_dropdown_data

        expect(ticket).not_to receive(:persist_ticket_multi_select_dropdown_data!)
        expect { ticket.save_multi_select_fields }.not_to raise_error
        expect(ticket.multi_select_values.changes).to be_blank
        expect(
          Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id).multi_dropdown_data
        ).to eq(persisted_data)
      end

      it 'does not raise when the ms row was deleted but a stale association target remains loaded' do
        ms_tkt_field = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        choices = ms_tkt_field.picklist_values.pluck(:display_id).first(1)
        col = ms_tkt_field.prefered_ff_col
        ticket.multi_select_values
        ticket.update_ms_value_data({ col => choices })

        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id).delete_all

        expect(ticket.multi_select_values).to be_present
        expect(ticket.multi_select_values.changes).to be_present

        expect { ticket.save_multi_select_fields }.not_to raise_error
        expect(ticket.multi_select_values).to be_nil
      end

      it 'removes multiple MS field keys in one update via JSON_REMOVE with multiple paths' do
        ms_tkt_field = create_multiselect_dropdown_field
        ms_tkt_field_two = create_multiselect_dropdown_field
        create_field_mappings
        ticket = create_ticket
        ticket.reload

        col_one = ms_tkt_field.prefered_ff_col
        col_two = ms_tkt_field_two.prefered_ff_col
        choices_one = ms_tkt_field.picklist_values.pluck(:display_id).first(1)
        choices_two = ms_tkt_field_two.picklist_values.pluck(:display_id).first(1)

        Helpdesk::TicketMsValue.where(account_id: ticket.account_id, ticket_id: ticket.id)
          .update_all(['multi_dropdown_data = ?', { col_one => choices_one, col_two => choices_two }.to_json])

        ticket.association(:multi_select_values).reset
        ticket.reload
        ticket.update_ms_value_data({ col_one => [], col_two => [] })
        ticket.save_multi_select_fields

        row = Helpdesk::TicketMsValue.find_by(account_id: ticket.account_id, ticket_id: ticket.id)
        expect(row.multi_dropdown_data).to eq({})
      end
    end
  end
end
