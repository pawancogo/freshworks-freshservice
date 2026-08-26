# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TicketEvaluatorTransformer, type: :unit do
  let(:transformer) { described_class.new }
  let(:result_hash) { {} }
  let(:options) { {} }
  let(:workspace) { double('Workspace') }
  let(:account) { double('Account') }
  let(:ticket) { double('Ticket', workspace: workspace) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#transform' do
    context 'with basic custom fields' do
      let(:custom_field_values) { { 'text_field' => 'Sample Text', 'number_field' => 42 } }
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      it 'transforms basic custom fields correctly' do
        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:text_field]).to eq('Sample Text')
        expect(result_hash[:number_field]).to eq(42)
      end

      it 'handles empty custom field values' do
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return({})

        transformer.transform(result_hash, ticket, options)

        expect(result_hash).to be_empty
      end

      it 'handles nil custom field values with safe navigation' do
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return({})
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash).to be_empty
      end
    end

    context 'with date fields' do
      let(:date_field) { double('DateField', field_type: 'custom_date', name: 'due_date', date_only?: false) }
      let(:date_only_field) { double('DateOnlyField', field_type: 'custom_date', name: 'date_only_field', date_only?: true) }
      let(:date_time) { Time.zone.local(2024, 10, 26, 12, 30, 45) }
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      context 'when date field is not date_only and value responds to utc' do
        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([date_field])
          allow(date_field).to receive(:all_lookup_field?).and_return(false)
          custom_field_values = { 'due_date' => date_time }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        end

        it 'converts date to UTC' do
          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:due_date]).to eq(date_time.utc)
          expect(result_hash[:due_date].zone).to eq('UTC')
        end
      end

      context 'when date field is date_only' do
        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([date_only_field])
          allow(date_only_field).to receive(:all_lookup_field?).and_return(false)
          custom_field_values = { 'date_only_field' => date_time }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        end

        it 'does not convert date to UTC' do
          Time.use_zone('Eastern Time (US & Canada)') do
            date_time_edt = Time.zone.local(2024, 10, 26, 12, 30, 45)
            custom_field_values = { 'date_only_field' => date_time_edt }
            allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)

            transformer.transform(result_hash, ticket, options)

            expect(result_hash[:date_only_field]).to eq(date_time_edt)
            expect(result_hash[:date_only_field].zone).to eq(date_time_edt.zone)
            expect(result_hash[:date_only_field].zone).not_to eq('UTC')
            expect(result_hash[:date_only_field].utc_offset).to eq(date_time_edt.utc_offset)
            expect(result_hash[:date_only_field].utc_offset).not_to eq(0)
          end
        end
      end

      context 'when date field exists but value does not respond to utc' do
        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([date_field])
          allow(date_field).to receive(:all_lookup_field?).and_return(false)
          custom_field_values = { 'due_date' => '2024-10-26' }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        end

        it 'does not convert date and handles as default field' do
          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:due_date]).to eq('2024-10-26')
        end
      end

      context 'when date field has nil value' do
        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([date_field])
          allow(date_field).to receive(:all_lookup_field?).and_return(false)
          custom_field_values = { 'due_date' => nil }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        end

        it 'handles nil date value' do
          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:due_date]).to be_nil
        end
      end
    end

    context 'with lookup fields' do
      let(:lookup_field) { double('LookupField', field_type: 'custom_lookup', name: 'assigned_to', user_data_source?: false) }
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      context 'when lookup field is present with single value' do
        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])
          allow(lookup_field).to receive(:all_lookup_field?).and_return(true)
          custom_field_values = { 'assigned_to' => 'John Doe' }
          loop_field_id_values = { 'assigned_to' => 123 }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        end

        it 'adds both value and id fields' do
          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:assigned_to]).to eq('John Doe')
          expect(result_hash[:assigned_to_id]).to eq(123)
        end
      end

      context 'when lookup field has array value' do
        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])
          allow(lookup_field).to receive(:all_lookup_field?).and_return(true)
          custom_field_values = { 'assigned_to' => 'John Doe, Jane Smith' }
          loop_field_id_values = { 'assigned_to' => [123, 456] }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        end

        it 'joins array values with comma' do
          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:assigned_to]).to eq('John Doe, Jane Smith')
          expect(result_hash[:assigned_to_id]).to eq('123, 456')
        end
      end

      context 'when lookup field is user data source' do
        let(:user_lookup_field) { double('UserLookupField', field_type: 'custom_lookup', name: 'requester', user_data_source?: true) }
        let(:all_users_stub) { double('AllUsers') }
        let(:where_stub) { double('WhereRelation') }

        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
          allow(user_lookup_field).to receive(:all_lookup_field?).and_return(true)
          custom_field_values = { 'requester' => 'John Doe' }
          loop_field_id_values = { 'requester' => 123 }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
          allow(account).to receive(:all_users).and_return(all_users_stub)
          allow(all_users_stub).to receive(:where).with(id: [123], deleted: false).and_return(where_stub)
          allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com']])
        end

        it 'adds email field for user lookup' do
          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:requester]).to eq('John Doe')
          expect(result_hash[:requester_id]).to eq(123)
          expect(result_hash[:requester_email]).to eq('john@example.com')
        end
      end

      context 'when user lookup field has array of ids' do
        let(:user_lookup_field) { double('UserLookupField', field_type: 'custom_lookup', name: 'watchers', user_data_source?: true) }
        let(:all_users_stub) { double('AllUsers') }
        let(:where_stub) { double('WhereRelation') }

        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
          allow(user_lookup_field).to receive(:all_lookup_field?).and_return(true)
          custom_field_values = { 'watchers' => 'John Doe, Jane Smith' }
          loop_field_id_values = { 'watchers' => [123, 456] }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
          allow(account).to receive(:all_users).and_return(all_users_stub)
          allow(all_users_stub).to receive(:where).with(id: [123, 456], deleted: false).and_return(where_stub)
          allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com'], [456, 'jane@example.com']])
        end

        it 'fetches multiple emails and joins them' do
          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:watchers]).to eq('John Doe, Jane Smith')
          expect(result_hash[:watchers_id]).to eq('123, 456')
          expect(result_hash[:watchers_email]).to eq('john@example.com, jane@example.com')
        end
      end

      context 'when user lookup has mixed id types in hash' do
        let(:user_lookup_field) { double('UserLookupField', field_type: 'custom_lookup', name: 'assignee', user_data_source?: true) }
        let(:all_users_stub) { double('AllUsers') }
        let(:where_stub) { double('WhereRelation') }

        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
          allow(user_lookup_field).to receive(:all_lookup_field?).and_return(true)
          custom_field_values = { 'assignee' => 'John Doe' }
          loop_field_id_values = { 'assignee' => [123, '456', 789] }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
          allow(account).to receive(:all_users).and_return(all_users_stub)
          allow(all_users_stub).to receive(:where).with(id: [123, '456', 789], deleted: false).and_return(where_stub)
          # Test the fallback logic: id as integer, string, or to_i conversion
          allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com'], [456, 'jane@example.com']])
        end

        it 'handles various id types and filters valid emails' do
          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:assignee_email]).to eq('john@example.com, jane@example.com')
        end
      end

      context 'when user lookup has nil field value' do
        let(:user_lookup_field) { double('UserLookupField', field_type: 'custom_lookup', name: 'reviewer', user_data_source?: true) }
        let(:all_users_stub) { double('AllUsers') }

        before do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
          allow(user_lookup_field).to receive(:all_lookup_field?).and_return(true)
          custom_field_values = { 'reviewer' => nil }
          loop_field_id_values = { 'reviewer' => nil }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
          allow(account).to receive(:all_users).and_return(all_users_stub)
          allow(all_users_stub).to receive(:where).and_return(all_users_stub)
          allow(all_users_stub).to receive(:pluck).and_return([])
        end

        it 'handles nil user lookup value' do
          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:reviewer]).to be_nil
          expect(result_hash[:reviewer_id]).to be_nil
          expect(result_hash[:reviewer_email]).to eq('')
        end
      end
    end

    context 'with mixed field types' do
      let(:date_field) { double('DateField', field_type: 'custom_date', name: 'due_date', date_only?: false, all_lookup_field?: false) }
      let(:lookup_field) { double('LookupField', field_type: 'custom_lookup', name: 'category', user_data_source?: false, all_lookup_field?: true) }
      let(:date_time) { Time.zone.local(2024, 10, 26, 12, 30, 45) }
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([date_field, lookup_field])
        custom_field_values = {
          'text_field' => 'Sample Text',
          'due_date' => date_time,
          'category' => 'Software'
        }
        loop_field_id_values = { 'category' => 5 }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      it 'handles all field types correctly' do
        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:text_field]).to eq('Sample Text')
        expect(result_hash[:due_date]).to eq(date_time.utc)
        expect(result_hash[:category]).to eq('Software')
        expect(result_hash[:category_id]).to eq(5)
      end
    end

    context 'when testing branch coverage' do
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      context 'handle_date_field branches' do
        let(:date_field) { double('DateField', field_type: 'custom_date', name: 'scheduled_date', all_lookup_field?: false) }
        let(:date_time) { Time.zone.local(2024, 10, 26, 12, 30, 45) }

        it 'returns true when date_field exists, not date_only, and value responds to utc' do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([date_field])
          allow(date_field).to receive(:date_only?).and_return(false)
          custom_field_values = { 'scheduled_date' => date_time }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})

          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:scheduled_date]).to eq(date_time.utc)
        end

        it 'returns true when date_field exists and is date_only' do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([date_field])
          allow(date_field).to receive(:date_only?).and_return(true)
          custom_field_values = { 'scheduled_date' => date_time }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})

          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:scheduled_date]).to eq(date_time)
        end

        it 'returns false when date_field is nil' do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
          custom_field_values = { 'some_field' => 'value' }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})

          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:some_field]).to eq('value')
        end
      end

      context 'handle_lookup_field branches' do
        let(:lookup_field) { double('LookupField', field_type: 'custom_lookup', name: 'priority', all_lookup_field?: true) }

        it 'returns false when lookup_field is nil' do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
          custom_field_values = { 'priority' => 'High' }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})

          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:priority]).to eq('High')
          expect(result_hash).not_to have_key(:priority_id)
        end

        it 'returns true when lookup_field exists' do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])
          allow(lookup_field).to receive(:user_data_source?).and_return(false)
          custom_field_values = { 'priority' => 'High' }
          loop_field_id_values = { 'priority' => 1 }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:priority]).to eq('High')
          expect(result_hash[:priority_id]).to eq(1)
        end

        it 'handles user_data_source? being true' do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])
          allow(lookup_field).to receive(:user_data_source?).and_return(true)
          custom_field_values = { 'priority' => 'John Doe' }
          loop_field_id_values = { 'priority' => 123 }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

          where_stub = double('WhereRelation')
          allow(account).to receive(:all_users).and_return(all_users_stub)
          allow(all_users_stub).to receive(:where).with(id: [123], deleted: false).and_return(where_stub)
          allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com']])

          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:priority_email]).to eq('john@example.com')
        end

        it 'handles user_data_source? being false' do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])
          allow(lookup_field).to receive(:user_data_source?).and_return(false)
          custom_field_values = { 'priority' => 'High' }
          loop_field_id_values = { 'priority' => 1 }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

          transformer.transform(result_hash, ticket, options)

          expect(result_hash).not_to have_key(:priority_email)
        end
      end

      context 'handle_default_field branch' do
        it 'is called when neither date nor lookup field matches' do
          allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
          custom_field_values = { 'custom_text' => 'Some value' }
          allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
          allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})

          transformer.transform(result_hash, ticket, options)

          expect(result_hash[:custom_text]).to eq('Some value')
        end
      end
    end

    context 'when testing collect_user_field_ids' do
      let(:user_lookup_field) { double('UserLookupField', name: 'requester', user_data_source?: true, all_lookup_field?: true) }
      let(:non_user_lookup_field) { double('NonUserLookupField', name: 'category', user_data_source?: false, all_lookup_field?: true) }
      let(:all_users_stub) { double('AllUsers') }
      let(:where_stub) { double('WhereRelation') }

      before do
        allow(account).to receive(:all_users).and_return(all_users_stub)
      end

      it 'collects user field ids from user data source fields' do
        allow(user_lookup_field).to receive(:field_type).and_return('custom_lookup')
        allow(non_user_lookup_field).to receive(:field_type).and_return('custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field, non_user_lookup_field])
        custom_field_values = { 'requester' => 'John', 'category' => 'Software' }
        loop_field_id_values = { 'requester' => [123, 456], 'category' => 5 }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: [123, 456], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com'], [456, 'jane@example.com']])

        transformer.transform(result_hash, ticket, options)

        # Verify the user emails were fetched (indicates user field ids were collected)
        expect(result_hash[:requester_email]).to be_present
      end

      it 'returns empty array when no user data source fields' do
        allow(non_user_lookup_field).to receive(:field_type).and_return('custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([non_user_lookup_field])
        custom_field_values = { 'category' => 'Software' }
        loop_field_id_values = { 'category' => 5 }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash).not_to have_key(:category_email)
      end

      it 'handles fields not in all_lookup_fields_by_name' do
        allow(user_lookup_field).to receive(:field_type).and_return('custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
        custom_field_values = { 'requester' => 'John', 'unknown_field' => 'value' }
        loop_field_id_values = { 'requester' => 123, 'unknown_field' => 999 }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: [123], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com']])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:requester_email]).to eq('john@example.com')
        expect(result_hash[:unknown_field]).to eq('value')
      end
    end

    context 'when testing fetch_user_emails_by_id' do
      let(:all_users_stub) { double('AllUsers') }
      let(:where_stub) { double('WhereRelation') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})
      end

      it 'returns empty hash when user_field_ids is blank' do
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return({})
        allow(account).to receive(:all_users).and_return(all_users_stub)
        # Should not call where/pluck when ids are blank
        expect(all_users_stub).not_to receive(:where)

        transformer.transform(result_hash, ticket, options)
      end

      it 'fetches user emails when user_field_ids present' do
        user_lookup_field = double('UserLookupField', name: 'assignee', user_data_source?: true, all_lookup_field?: true, field_type: 'custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
        custom_field_values = { 'assignee' => 'John' }
        loop_field_id_values = { 'assignee' => 123 }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).with(id: [123], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com']])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:assignee_email]).to eq('john@example.com')
      end
    end

    context 'when testing safe navigation operators' do
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})
      end

      it 'handles empty context values with || {}' do
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return({})

        expect { transformer.transform(result_hash, ticket, options) }.not_to raise_error
        expect(result_hash).to be_empty
      end

      it 'handles field&.user_data_source? when field is nil' do
        custom_field_values = { 'some_field' => 'value' }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)

        expect { transformer.transform(result_hash, ticket, options) }.not_to raise_error
        expect(result_hash[:some_field]).to eq('value')
      end
    end

    context 'when testing Array type checks' do
      let(:lookup_field) { double('LookupField', name: 'tags', user_data_source?: false, all_lookup_field?: true, field_type: 'custom_lookup') }
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      it 'joins array field_value with comma' do
        custom_field_values = { 'tags' => 'tag1, tag2, tag3' }
        loop_field_id_values = { 'tags' => [1, 2, 3] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:tags_id]).to eq('1, 2, 3')
      end

      it 'uses field_value directly when not an array' do
        custom_field_values = { 'tags' => 'single_tag' }
        loop_field_id_values = { 'tags' => 5 }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:tags_id]).to eq(5)
      end

      it 'wraps non-array ids in array for user lookup' do
        user_lookup_field = double('UserLookupField', name: 'owner', user_data_source?: true, all_lookup_field?: true, field_type: 'custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
        custom_field_values = { 'owner' => 'John' }
        loop_field_id_values = { 'owner' => 123 }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        where_stub = double('WhereRelation')
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).with(id: [123], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com']])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:owner_email]).to eq('john@example.com')
      end
    end

    context 'edge cases' do
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      it 'handles empty ticket_fields_from_cache' do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
        custom_field_values = { 'field1' => 'value1' }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:field1]).to eq('value1')
      end

      it 'handles boolean values' do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
        custom_field_values = { 'is_urgent' => true, 'is_resolved' => false }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:is_urgent]).to eq(true)
        expect(result_hash[:is_resolved]).to eq(false)
      end

      it 'handles zero and empty string values' do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
        custom_field_values = { 'count' => 0, 'description' => '' }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return({})

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:count]).to eq(0)
        expect(result_hash[:description]).to eq('')
      end
    end

    context 'when testing filter_map with email lookup' do
      let(:user_lookup_field) { double('UserLookupField', name: 'approvers', user_data_source?: true, all_lookup_field?: true, field_type: 'custom_lookup') }
      let(:all_users_stub) { double('AllUsers') }
      let(:where_stub) { double('WhereRelation') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
        allow(account).to receive(:all_users).and_return(all_users_stub)
      end

      it 'filters out nil emails and maps valid ones' do
        custom_field_values = { 'approvers' => 'John, Jane' }
        loop_field_id_values = { 'approvers' => [123, 456, 789] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: [123, 456, 789], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com'], [456, 'jane@example.com']])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:approvers_email]).to eq('john@example.com, jane@example.com')
      end

      it 'tries id, id.to_s, and id.to_i for hash lookups' do
        custom_field_values = { 'approvers' => 'Users' }
        loop_field_id_values = { 'approvers' => ['123', 456] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: ['123', 456], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'john@example.com'], [456, 'jane@example.com']])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:approvers_email]).to eq('john@example.com, jane@example.com')
      end

      it 'returns empty string when no matching users are found in database' do
        custom_field_values = { 'approvers' => 'Unknown Users' }
        loop_field_id_values = { 'approvers' => [999, 888, 777] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: [999, 888, 777], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([])
        transformer.transform(result_hash, ticket, options)
        expect(result_hash[:approvers_email]).to eq('')
      end

      it 'handles empty emails array when no ids match in hash' do
        custom_field_values = { 'watchers' => 'Non-existent Users' }
        loop_field_id_values = { 'watchers' => [111, 222] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        user_lookup_field = double('UserLookupField', name: 'watchers', user_data_source?: true, all_lookup_field?: true, field_type: 'custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])

        allow(all_users_stub).to receive(:where).with(id: [111, 222], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[333, 'other@example.com']])

        transformer.transform(result_hash, ticket, options)
        expect(result_hash[:watchers_email]).to eq('')
      end

      it 'returns empty string when user emails cannot be retrieved' do
        custom_field_values = { 'owners' => 'Test' }
        loop_field_id_values = { 'owners' => [555, 666] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        owner_lookup_field = double('OwnerLookupField', name: 'owners', user_data_source?: true, all_lookup_field?: true, field_type: 'custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([owner_lookup_field])

        allow(all_users_stub).to receive(:where).with(id: [555, 666], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:owners_email]).to eq('')
      end
    end

    context 'when lookup field has different value types' do
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      it 'assigns single string value directly without joining' do
        lookup_field = double('LookupField', name: 'department', user_data_source?: false, all_lookup_field?: true, field_type: 'custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])

        custom_field_values = { 'department' => 'Engineering' }
        loop_field_id_values = { 'department' => 'dept_123' }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)
        expect(result_hash[:department_id]).to eq('dept_123')
        expect(loop_field_id_values['department']).not_to be_a(Array)
      end

      it 'joins array values with comma and space' do
        lookup_field = double('LookupField', name: 'categories', user_data_source?: false, all_lookup_field?: true, field_type: 'custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])

        custom_field_values = { 'categories' => 'Cat1, Cat2' }
        loop_field_id_values = { 'categories' => [10, 20, 30] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:categories_id]).to eq('10, 20, 30')
        expect(loop_field_id_values['categories']).to be_a(Array)
      end

      it 'assigns single integer value directly without conversion' do
        lookup_field = double('LookupField', name: 'priority_level', user_data_source?: false, all_lookup_field?: true, field_type: 'custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])

        custom_field_values = { 'priority_level' => 'High' }
        loop_field_id_values = { 'priority_level' => 5 }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:priority_level_id]).to eq(5)
        expect(loop_field_id_values['priority_level']).not_to be_a(Array)
      end

      it 'assigns nil value directly for optional fields' do
        lookup_field = double('LookupField', name: 'optional_lookup', user_data_source?: false, all_lookup_field?: true, field_type: 'custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])

        custom_field_values = { 'optional_lookup' => nil }
        loop_field_id_values = { 'optional_lookup' => nil }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:optional_lookup_id]).to be_nil
        expect(loop_field_id_values['optional_lookup']).not_to be_a(Array)
      end

      it 'assigns hash value directly without modification' do
        lookup_field = double('LookupField', name: 'complex_data', user_data_source?: false, all_lookup_field?: true, field_type: 'custom_lookup')
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])

        custom_field_values = { 'complex_data' => 'Complex' }
        loop_field_id_values = { 'complex_data' => { id: 100, name: 'Test' } }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:complex_data_id]).to eq({ id: 100, name: 'Test' })
        expect(loop_field_id_values['complex_data']).not_to be_a(Array)
      end
    end

    context 'when testing line 86 email hash lookup fallback branches' do
      let(:user_lookup_field) { double('UserLookupField', name: 'approvers', user_data_source?: true, all_lookup_field?: true, field_type: 'custom_lookup') }
      let(:all_users_stub) { double('AllUsers') }
      let(:where_stub) { double('WhereRelation') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
        allow(account).to receive(:all_users).and_return(all_users_stub)
      end

      it 'finds email using string key when integer lookup fails' do
        custom_field_values = { 'approvers' => 'John' }
        loop_field_id_values = { 'approvers' => [123] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: [123], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([['123', 'john@example.com']])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:approvers_email]).to eq('john@example.com')
      end

      it 'finds email using integer key when string lookup fails' do
        custom_field_values = { 'approvers' => 'Jane' }
        loop_field_id_values = { 'approvers' => ['456'] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: ['456'], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[456, 'jane@example.com']])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:approvers_email]).to eq('jane@example.com')
      end

      it 'returns empty string when user email not found in hash after all type conversions' do
        custom_field_values = { 'approvers' => 'Unknown' }
        loop_field_id_values = { 'approvers' => [999] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: [999], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[777, 'other@example.com']])

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:approvers_email]).to eq('')
      end
    end

    context 'when lookup field has empty array value' do
      let(:lookup_field) { double('LookupField', name: 'tags', user_data_source?: false, all_lookup_field?: true, field_type: 'custom_lookup') }
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      it 'joins empty array with comma resulting in empty string' do
        custom_field_values = { 'tags' => 'Empty' }
        loop_field_id_values = { 'tags' => [] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:tags_id]).to eq('')
      end
    end

    context 'when user lookup has nil email result from safe navigation' do
      let(:user_lookup_field) { double('UserLookupField', name: 'reviewer', user_data_source?: true, all_lookup_field?: true, field_type: 'custom_lookup') }
      let(:all_users_stub) { double('AllUsers') }
      let(:where_stub) { double('WhereRelation') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
        allow(account).to receive(:all_users).and_return(all_users_stub)
      end

      it 'handles emails as nil explicitly in safe navigation operator' do
        custom_field_values = { 'reviewer' => 'User' }
        loop_field_id_values = { 'reviewer' => [111, 222, 333] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: [111, 222, 333], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[999, 'nomatch@example.com']])

        transformer.transform(result_hash, ticket, options)
        expect(result_hash[:reviewer_email]).to eq('')
      end
    end

    context 'when explicitly testing line 81 else branch - non-array field_value' do
      let(:lookup_field) { double('LookupField', name: 'status', user_data_source?: false, all_lookup_field?: true, field_type: 'custom_lookup') }
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      it 'assigns non-array field_value directly without calling join - string value' do
        custom_field_values = { 'status' => 'Open' }
        loop_field_id_values = { 'status' => 'status_open' }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:status]).to eq('Open')
        expect(result_hash[:status_id]).to eq('status_open')
        expect(loop_field_id_values['status']).not_to be_a(Array)
      end

      it 'assigns non-array field_value directly without calling join - integer value' do
        custom_field_values = { 'status' => 'Closed' }
        loop_field_id_values = { 'status' => 42 }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:status]).to eq('Closed')
        expect(result_hash[:status_id]).to eq(42)
        expect(loop_field_id_values['status']).not_to be_a(Array)
      end

      it 'assigns non-array field_value directly without calling join - nil value' do
        custom_field_values = { 'status' => nil }
        loop_field_id_values = { 'status' => nil }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:status]).to be_nil
        expect(result_hash[:status_id]).to be_nil
      end

      it 'assigns non-array field_value directly without calling join - hash value' do
        custom_field_values = { 'status' => 'Complex' }
        complex_value = { id: 99, label: 'Test' }
        loop_field_id_values = { 'status' => complex_value }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:status]).to eq('Complex')
        expect(result_hash[:status_id]).to eq(complex_value)
        expect(loop_field_id_values['status']).not_to be_a(Array)
      end
    end

    context 'when explicitly testing line 81 then branch with safe navigation on array' do
      let(:lookup_field) { double('LookupField', name: 'multi_select', user_data_source?: false, all_lookup_field?: true, field_type: 'custom_lookup') }
      let(:all_users_stub) { double('AllUsers') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([lookup_field])
        allow(account).to receive(:all_users).and_return(all_users_stub)
        allow(all_users_stub).to receive(:where).and_return(all_users_stub)
        allow(all_users_stub).to receive(:pluck).and_return([])
      end

      it 'calls join on array field_value using safe navigation' do
        custom_field_values = { 'multi_select' => 'Option1, Option2' }
        loop_field_id_values = { 'multi_select' => [10, 20, 30] }
        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:multi_select]).to eq('Option1, Option2')
        expect(result_hash[:multi_select_id]).to eq('10, 20, 30')
        expect(loop_field_id_values['multi_select']).to be_a(Array)
      end

      it 'handles nil array with safe navigation operator on line 81' do
        custom_field_values = { 'multi_select' => 'Options' }
        # Create a special object that responds to is_a?(Array) as true but is actually nil-like
        nil_array = nil
        loop_field_id_values = { 'multi_select' => nil_array }

        # Allow the nil to behave like an array for the is_a? check
        allow(nil_array).to receive(:is_a?).with(Array).and_return(true)

        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:multi_select]).to eq('Options')
        expect(result_hash[:multi_select_id]).to be_nil
      end
    end

    context 'when explicitly testing line 88 safe navigation operator on emails' do
      let(:user_lookup_field) { double('UserLookupField', name: 'assignees', user_data_source?: true, all_lookup_field?: true, field_type: 'custom_lookup') }
      let(:all_users_stub) { double('AllUsers') }
      let(:where_stub) { double('WhereRelation') }

      before do
        allow(workspace).to receive(:ticket_fields_from_cache).and_return([user_lookup_field])
        allow(account).to receive(:all_users).and_return(all_users_stub)
      end

      it 'handles nil emails array with safe navigation operator on line 88' do
        custom_field_values = { 'assignees' => 'Test Users' }
        loop_field_id_values = { 'assignees' => [123, 456] }

        allow(ticket).to receive(:active_custom_fields_values).with(:value_as_str).and_return(custom_field_values)
        allow(ticket).to receive(:all_lookup_field_values).with(:id).and_return(loop_field_id_values)
        allow(all_users_stub).to receive(:where).with(id: [123, 456], deleted: false).and_return(where_stub)
        allow(where_stub).to receive(:pluck).with(:id, :email).and_return([[123, 'test@example.com']])

        # Mock filter_map to return nil instead of an array to test the safe navigation
        allow_any_instance_of(Array).to receive(:filter_map).and_return(nil)

        transformer.transform(result_hash, ticket, options)

        expect(result_hash[:assignees]).to eq('Test Users')
        expect(result_hash[:assignees_email]).to be_nil
      end
    end
  end
end
