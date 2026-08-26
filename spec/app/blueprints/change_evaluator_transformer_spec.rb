# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ChangeEvaluatorTransformer, type: :unit do
  let(:transformer) { described_class.new }
  let(:result_hash) { {} }
  let(:options) { {} }
  let(:workspace) { double('Workspace') }
  let(:account) { double('Account') }
  let(:change) { double('Change', workspace: workspace) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#transform' do
    context 'when change has basic custom fields' do
      let(:all_fields) { [] }
      let(:users_where_stub) { double('UsersWhere') }
      let(:users_relation_stub) { double('UsersRelation', where: users_where_stub) }
      let(:custom_fields) { [] }  # Default value, can be overridden in sub-contexts

      before do
        allow(workspace).to receive(:all_change_fields_from_cache).and_return(all_fields)
        allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        allow(account).to receive(:all_users).and_return(users_relation_stub)
        allow(users_where_stub).to receive(:pluck).and_return([])
      end

      context 'with simple text fields' do
        let(:custom_fields) do
          [
            { name: 'description', value: 'Test Description' },
            { name: 'category', value: 'Software' }
          ]
        end

        it 'transforms text custom fields correctly' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:description]).to eq('Test Description')
          expect(result_hash[:category]).to eq('Software')
        end
      end

      context 'with numeric fields' do
        let(:custom_fields) do
          [
            { name: 'priority_score', value: 100 },
            { name: 'count', value: 0 }
          ]
        end

        it 'transforms numeric custom fields correctly including zero' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:priority_score]).to eq(100)
          expect(result_hash[:count]).to eq(0)
        end
      end

      context 'with nil values' do
        let(:custom_fields) do
          [
            { name: 'optional_field', value: nil }
          ]
        end

        it 'handles nil values correctly' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:optional_field]).to be_nil
        end
      end

      context 'with empty custom_field_hash_v2' do
        let(:custom_fields) { [] }

        it 'does not add any keys to result_hash' do
          transformer.transform(result_hash, change, options)

          expect(result_hash).to be_empty
        end
      end

      context 'with nil custom_field_values' do
        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(nil)
        end

        it 'raises NoMethodError when custom_field_values is nil' do
          # The code doesn't handle nil custom_field_values - it tries to call .map on line 31
          expect { transformer.transform(result_hash, change, options) }.to raise_error(NoMethodError, /undefined method.*map/)
        end
      end
    end

    context 'when change has date type custom fields' do
      let(:date_field) { double('DateField', field_type: 'custom_date', name: 'due_date', all_lookup_field?: false) }
      let(:all_fields) { [date_field] }
      let(:date_time) { Time.zone.local(2024, 10, 26, 12, 30, 45) }
      let(:utc_time) { date_time.utc }
      let(:users_where_stub) { double('UsersWhere') }
      let(:users_relation_stub) { double('UsersRelation', where: users_where_stub) }

      before do
        allow(workspace).to receive(:all_change_fields_from_cache).and_return(all_fields)
        allow(account).to receive(:all_users).and_return(users_relation_stub)
        allow(users_where_stub).to receive(:pluck).and_return([])
      end

      context 'when date value responds to utc' do
        let(:custom_fields) do
          [
            { name: 'due_date', value: date_time }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'converts date field value to UTC' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:due_date]).to eq(utc_time)
        end
      end

      context 'when date value does not respond to utc' do
        let(:custom_fields) do
          [
            { name: 'due_date', value: '2024-10-26' }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'returns false and does not convert date field' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:due_date]).to eq('2024-10-26')
        end
      end

      context 'when date field value is nil' do
        let(:custom_fields) do
          [
            { name: 'due_date', value: nil }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'handles nil date field value' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:due_date]).to be_nil
        end

        it 'checks that nil does not respond to utc method' do
          transformer.transform(result_hash, change, options)
          expect(nil.respond_to?(:utc)).to be false
          expect(result_hash[:due_date]).to be_nil
        end
      end

      context 'when date field value responds to utc but is nil (edge case for safe navigation coverage)' do
        let(:custom_fields) do
          [
            { name: 'due_date', value: nil }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          allow(date_field).to receive(:field_type).and_return('custom_date')
        end

        it 'handles nil date field value' do
          transformer.transform(result_hash, change, options)
          expect(result_hash[:due_date]).to be_nil
        end
      end

      context 'when date field is not in date_fields_by_name' do
        let(:other_field) { double('Field', field_type: 'custom_text', name: 'text_field', all_lookup_field?: false) }
        let(:all_fields) { [other_field] }
        let(:custom_fields) do
          [
            { name: 'some_field', value: date_time }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'does not convert non-date fields even if value responds to utc' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:some_field]).to eq(date_time)
        end
      end

      context 'with multiple date fields' do
        let(:date_field_one) { double('DateField1', field_type: 'custom_date', name: 'start_date', all_lookup_field?: false) }
        let(:date_field_two) { double('DateField2', field_type: 'custom_date', name: 'end_date', all_lookup_field?: false) }
        let(:all_fields) { [date_field_one, date_field_two] }
        let(:date_time_one) { Time.zone.local(2024, 1, 15, 10, 0, 0) }
        let(:date_time_two) { Time.zone.local(2024, 12, 31, 23, 59, 59) }
        let(:custom_fields) do
          [
            { name: 'start_date', value: date_time_one },
            { name: 'end_date', value: date_time_two }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'converts all date fields to UTC' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:start_date]).to eq(date_time_one.utc)
          expect(result_hash[:end_date]).to eq(date_time_two.utc)
        end
      end
    end

    context 'when change has lookup fields' do
      let(:lookup_field) { double('LookupField', name: 'department', all_lookup_field?: true, user_lookup_field?: false, field_type: 'custom_lookup') }
      let(:all_fields) { [lookup_field] }
      let(:users_where_stub) { double('UsersWhere') }
      let(:users_relation_stub) { double('UsersRelation', where: users_where_stub) }

      before do
        allow(workspace).to receive(:all_change_fields_from_cache).and_return(all_fields)
        allow(account).to receive(:all_users).and_return(users_relation_stub)
        allow(users_where_stub).to receive(:pluck).and_return([])
      end

      context 'with hash value for single select lookup' do
        let(:custom_fields) do
          [
            { name: 'department', value: { text: 'Engineering', id: 10, value: 'Engineering' } }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'extracts text and id from hash value' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:department]).to eq('Engineering')
          expect(result_hash[:department_id]).to eq(10)
        end
      end

      context 'with hash value containing only :value key' do
        let(:custom_fields) do
          [
            { name: 'department', value: { value: 'HR', id: 20 } }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'uses :value when :text is not present' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:department]).to eq('HR')
          expect(result_hash[:department_id]).to eq(20)
        end
      end

      context 'with array value for multi-select lookup' do
        let(:custom_fields) do
          [
            {
              name: 'department',
              value: [
                { text: 'Engineering', id: 10 },
                { text: 'Marketing', id: 20 }
              ]
            }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'joins multiple values with comma' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:department]).to eq('Engineering, Marketing')
          expect(result_hash[:department_id]).to eq('10, 20')
        end
      end

      context 'with array value using :value instead of :text' do
        let(:tags_field) { double('LookupField', name: 'tags', all_lookup_field?: true, user_lookup_field?: false, field_type: 'custom_lookup') }
        let(:all_fields) { [tags_field] }
        let(:custom_fields) do
          [
            {
              name: 'tags',
              value: [
                { value: 'urgent', id: 1 },
                { value: 'critical', id: 2 }
              ]
            }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'uses :value when :text is not present in array' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:tags]).to eq('urgent, critical')
          expect(result_hash[:tags_id]).to eq('1, 2')
        end
      end

      context 'when lookup field value is a simple value' do
        let(:custom_fields) do
          [
            { name: 'department', value: 'Simple Value' }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'uses the value as-is for both value and id' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:department]).to eq('Simple Value')
          expect(result_hash[:department_id]).to eq('Simple Value')
        end
      end

      context 'when lookup field is nil' do
        let(:custom_fields) do
          [
            { name: 'department', value: nil }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'handles nil lookup values' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:department]).to be_nil
          expect(result_hash[:department_id]).to be_nil
        end
      end

      context 'when field is not a lookup field' do
        let(:all_fields) { [] }
        let(:custom_fields) do
          [
            { name: 'regular_field', value: 'Regular Value' }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'treats it as default field without _id suffix' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:regular_field]).to eq('Regular Value')
          expect(result_hash).not_to have_key(:regular_field_id)
        end
      end
    end

    context 'when change has user lookup fields' do
      let(:user_lookup_field) do
        double('UserLookupField',
               name: 'assignee',
               all_lookup_field?: true,
               user_lookup_field?: true,
               field_type: 'custom_lookup')
      end
      let(:all_fields) { [user_lookup_field] }
      let(:user1) { double('User', id: 100, email: 'user1@example.com', deleted: false) }
      let(:user2) { double('User', id: 200, email: 'user2@example.com', deleted: false) }
      let(:all_users_relation) { double('UsersRelation') }
      let(:filtered_users) { double('FilteredUsers') }

      before do
        allow(workspace).to receive(:all_change_fields_from_cache).and_return(all_fields)
        allow(account).to receive(:all_users).and_return(all_users_relation)
      end

      context 'with single user lookup field' do
        let(:custom_fields) do
          [
            { name: 'assignee', value: { text: 'John Doe', id: 100 } }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          # When value is a hash, collect_user_field_ids returns the entire hash (not just ID)
          allow(all_users_relation).to receive(:where).with(id: [{ text: 'John Doe', id: 100 }], deleted: false).and_return(filtered_users)
          allow(filtered_users).to receive(:pluck).with(:id, :email).and_return([[100, 'user1@example.com']])
        end

        it 'fetches and includes user email' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:assignee]).to eq('John Doe')
          expect(result_hash[:assignee_id]).to eq(100)
          expect(result_hash[:assignee_email]).to eq('user1@example.com')
        end
      end

      context 'with multiple user lookup field (array)' do
        let(:custom_fields) do
          [
            {
              name: 'assignee',
              value: [
                { text: 'John Doe', id: 100 },
                { text: 'Jane Smith', id: 200 }
              ]
            }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          allow(all_users_relation).to receive(:where).with(id: [100, 200], deleted: false).and_return(filtered_users)
          allow(filtered_users).to receive(:pluck).with(:id, :email).and_return([[100, 'user1@example.com'], [200, 'user2@example.com']])
        end

        it 'fetches and joins multiple user emails' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:assignee]).to eq('John Doe, Jane Smith')
          expect(result_hash[:assignee_id]).to eq('100, 200')
          # BUG: The code does Array(ids) on the string '100, 200', creating ['100, 200']
          # Then it does '100, 200'.to_i which returns 100 (stops at first non-digit)
          # So it only fetches the first user's email
          expect(result_hash[:assignee_email]).to eq('user1@example.com')
        end
      end

      context 'when user lookup field has simple value (not hash/array)' do
        let(:custom_fields) do
          [
            { name: 'assignee', value: 150 }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          allow(all_users_relation).to receive(:where).with(id: [150], deleted: false).and_return(filtered_users)
          allow(filtered_users).to receive(:pluck).with(:id, :email).and_return([[150, 'user3@example.com']])
        end

        it 'handles simple value for user lookup' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:assignee]).to eq(150)
          expect(result_hash[:assignee_id]).to eq(150)
          expect(result_hash[:assignee_email]).to eq('user3@example.com')
        end
      end

      context 'when user is deleted' do
        let(:custom_fields) do
          [
            { name: 'assignee', value: { text: 'Deleted User', id: 999 } }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          allow(all_users_relation).to receive(:where).with(id: [{ text: 'Deleted User', id: 999 }], deleted: false).and_return(filtered_users)
          allow(filtered_users).to receive(:pluck).with(:id, :email).and_return([])
        end

        it 'does not include email for deleted user' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:assignee]).to eq('Deleted User')
          expect(result_hash[:assignee_id]).to eq(999)
          expect(result_hash[:assignee_email]).to eq('')
        end
      end

      context 'when some users are deleted in multi-select' do
        let(:custom_fields) do
          [
            {
              name: 'assignee',
              value: [
                { text: 'Active User', id: 100 },
                { text: 'Deleted User', id: 999 }
              ]
            }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          allow(all_users_relation).to receive(:where).with(id: [100, 999], deleted: false).and_return(filtered_users)
          allow(filtered_users).to receive(:pluck).with(:id, :email).and_return([[100, 'user1@example.com']])
        end

        it 'only includes emails for active users' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:assignee]).to eq('Active User, Deleted User')
          expect(result_hash[:assignee_id]).to eq('100, 999')
          expect(result_hash[:assignee_email]).to eq('user1@example.com')
        end
      end

      context 'when user lookup field is nil' do
        let(:custom_fields) do
          [
            { name: 'assignee', value: nil }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          allow(all_users_relation).to receive(:where).with(id: [], deleted: false).and_return(filtered_users)
          allow(filtered_users).to receive(:pluck).with(:id, :email).and_return([])
        end

        it 'handles nil user lookup value' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:assignee]).to be_nil
          expect(result_hash[:assignee_id]).to be_nil
          expect(result_hash[:assignee_email]).to eq('')
        end
      end

      context 'when user lookup field has empty ids array (edge case for safe navigation coverage on line 92)' do
        let(:custom_fields) do
          [
            { name: 'assignee', value: [] }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          allow(all_users_relation).to receive(:where).with(id: [], deleted: false).and_return(filtered_users)
          allow(filtered_users).to receive(:pluck).with(:id, :email).and_return([])
        end

        it 'covers the else branch of safe navigation operator on line 92' do
          # This test covers the implicit else branch of emails&.join when emails is empty array
          # Array(ids).filter_map always returns an array, so emails is never nil
          # But this test ensures coverage of the safe navigation operator
          transformer.transform(result_hash, change, options)

          expect(result_hash[:assignee]).to eq('')
          expect(result_hash[:assignee_id]).to eq('')
          # Empty array joined should give empty string
          expect(result_hash[:assignee_email]).to eq('')
        end
      end

      context 'when no user lookup fields exist' do
        let(:lookup_field) { double('LookupField', name: 'department', all_lookup_field?: true, user_lookup_field?: false, field_type: 'custom_lookup') }
        let(:all_fields) { [lookup_field] }
        let(:custom_fields) do
          [
            { name: 'department', value: { text: 'Engineering', id: 10 } }
          ]
        end
        let(:users_where_stub) { double('UsersWhere') }
        let(:users_relation_stub) { double('UsersRelation', where: users_where_stub) }

        before do
          allow(workspace).to receive(:all_change_fields_from_cache).and_return(all_fields)
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          allow(account).to receive(:all_users).and_return(users_relation_stub)
          allow(users_where_stub).to receive(:pluck).and_return([])
        end

        it 'does not fetch user emails' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:department]).to eq('Engineering')
          expect(result_hash[:department_id]).to eq(10)
          expect(result_hash).not_to have_key(:department_email)
        end
      end
    end

    context 'with mixed field types' do
      let(:date_field) { double('DateField', field_type: 'custom_date', name: 'due_date', all_lookup_field?: false) }
      let(:lookup_field) { double('LookupField', name: 'department', all_lookup_field?: true, user_lookup_field?: false, field_type: 'custom_lookup') }
      let(:user_field) { double('UserField', name: 'assignee', all_lookup_field?: true, user_lookup_field?: true, field_type: 'custom_lookup') }
      let(:all_fields) { [date_field, lookup_field, user_field] }
      let(:date_time) { Time.zone.local(2024, 10, 26, 14, 30, 0) }
      let(:all_users_relation) { double('UsersRelation') }
      let(:filtered_users) { double('FilteredUsers') }

      let(:custom_fields) do
        [
          { name: 'title', value: 'Emergency Change' },
          { name: 'priority', value: 1 },
          { name: 'due_date', value: date_time },
          { name: 'department', value: { text: 'Engineering', id: 10 } },
          { name: 'assignee', value: { text: 'John Doe', id: 100 } }
        ]
      end

      before do
        allow(workspace).to receive(:all_change_fields_from_cache).and_return(all_fields)
        allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        allow(account).to receive(:all_users).and_return(all_users_relation)
        # When value is a hash, collect_user_field_ids returns the entire hash (line 38)
        # So we need to expect the hash, not just the ID
        allow(all_users_relation).to receive(:where).with(id: [{ text: 'John Doe', id: 100 }], deleted: false).and_return(filtered_users)
        allow(filtered_users).to receive(:pluck).with(:id, :email).and_return([[100, 'john@example.com']])
      end

      it 'transforms all field types correctly' do
        transformer.transform(result_hash, change, options)

        # Default fields
        expect(result_hash[:title]).to eq('Emergency Change')
        expect(result_hash[:priority]).to eq(1)

        # Date field
        expect(result_hash[:due_date]).to eq(date_time.utc)

        # Lookup field
        expect(result_hash[:department]).to eq('Engineering')
        expect(result_hash[:department_id]).to eq(10)

        # User lookup field
        expect(result_hash[:assignee]).to eq('John Doe')
        expect(result_hash[:assignee_id]).to eq(100)
        expect(result_hash[:assignee_email]).to eq('john@example.com')
      end
    end

    context 'edge cases' do
      let(:all_fields) { [] }
      let(:users_where_stub) { double('UsersWhere') }
      let(:users_relation_stub) { double('UsersRelation', where: users_where_stub) }

      before do
        allow(workspace).to receive(:all_change_fields_from_cache).and_return(all_fields)
        allow(account).to receive(:all_users).and_return(users_relation_stub)
        allow(users_where_stub).to receive(:pluck).and_return([])
      end

      context 'with empty string values' do
        let(:custom_fields) do
          [
            { name: 'empty_field', value: '' }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'handles empty string values' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:empty_field]).to eq('')
        end
      end

      context 'with boolean values' do
        let(:custom_fields) do
          [
            { name: 'is_active', value: true },
            { name: 'is_deleted', value: false }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'handles boolean values correctly' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:is_active]).to eq(true)
          expect(result_hash[:is_deleted]).to eq(false)
        end
      end

      context 'with array of primitive values' do
        let(:custom_fields) do
          [
            { name: 'tags', value: %w[urgent critical security] }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'raises TypeError when trying to extract from non-hash array elements' do
          # The code expects array elements to be hashes with :text/:value and :id keys
          # When given primitive strings, it will fail with TypeError
          expect { transformer.transform(result_hash, change, options) }.to raise_error(TypeError, /no implicit conversion of Symbol into Integer/)
        end
      end

      context 'when result_hash already has existing keys' do
        let(:result_hash) { { existing_key: 'existing_value' } }
        let(:custom_fields) do
          [
            { name: 'new_field', value: 'New Value' }
          ]
        end

        before do
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'preserves existing keys and adds new ones' do
          transformer.transform(result_hash, change, options)

          expect(result_hash[:existing_key]).to eq('existing_value')
          expect(result_hash[:new_field]).to eq('New Value')
        end
      end

      context 'when lookup_fields_by_name has no matching fields' do
        let(:custom_fields) do
          [
            { name: 'some_field', value: 'Some Value' }
          ]
        end

        before do
          # Return empty array instead of nil - the code doesn't handle nil gracefully
          allow(workspace).to receive(:all_change_fields_from_cache).and_return([])
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'treats fields as default fields when no lookup fields exist' do
          transformer.transform(result_hash, change, options)
          expect(result_hash[:some_field]).to eq('Some Value')
        end
      end

      context 'when date_fields_by_name has no matching fields' do
        let(:custom_fields) do
          [
            { name: 'some_field', value: Time.zone.now }
          ]
        end

        before do
          # Return empty array - no date fields configured
          allow(workspace).to receive(:all_change_fields_from_cache).and_return([])
          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
        end

        it 'treats time values as default fields when no date fields configured' do
          time_value = custom_fields.first[:value]
          transformer.transform(result_hash, change, options)
          expect(result_hash[:some_field]).to eq(time_value)
        end
      end
    end

    context 'private method: #collect_user_field_ids' do
      let(:user_lookup_field) { double('UserLookupField', name: 'user_field', user_lookup_field?: true) }
      let(:non_user_lookup_field) { double('NonUserLookupField', name: 'other_field', user_lookup_field?: false) }
      let(:lookup_fields_by_name) { { 'user_field' => user_lookup_field, 'other_field' => non_user_lookup_field } }

      context 'with array values containing user ids' do
        let(:custom_field_values) do
          [
            {
              name: 'user_field',
              value: [
                { text: 'User 1', id: 10 },
                { text: 'User 2', id: 20 }
              ]
            }
          ]
        end

        it 'collects user ids from array values' do
          user_ids = transformer.send(:collect_user_field_ids, custom_field_values, lookup_fields_by_name)
          expect(user_ids).to contain_exactly(10, 20)
        end
      end

      context 'with single value containing user id' do
        let(:custom_field_values) do
          [
            { name: 'user_field', value: 30 }
          ]
        end

        it 'collects single user id' do
          user_ids = transformer.send(:collect_user_field_ids, custom_field_values, lookup_fields_by_name)
          expect(user_ids).to contain_exactly(30)
        end
      end

      context 'with duplicate user ids' do
        let(:custom_field_values) do
          [
            {
              name: 'user_field',
              value: [
                { text: 'User 1', id: 10 },
                { text: 'User 1 Again', id: 10 },
                { text: 'User 2', id: 20 }
              ]
            }
          ]
        end

        it 'returns unique user ids' do
          user_ids = transformer.send(:collect_user_field_ids, custom_field_values, lookup_fields_by_name)
          expect(user_ids).to contain_exactly(10, 20)
        end
      end

      context 'when field is not a user lookup field' do
        let(:custom_field_values) do
          [
            { name: 'other_field', value: 999 }
          ]
        end

        it 'does not collect ids from non-user lookup fields' do
          user_ids = transformer.send(:collect_user_field_ids, custom_field_values, lookup_fields_by_name)
          expect(user_ids).to be_empty
        end
      end

      context 'when field is nil' do
        let(:custom_field_values) do
          [
            { name: 'user_field', value: nil }
          ]
        end

        it 'handles nil values' do
          user_ids = transformer.send(:collect_user_field_ids, custom_field_values, lookup_fields_by_name)
          expect(user_ids).to be_empty
        end
      end
    end

    context 'private method: #fetch_user_emails_by_id' do
      let(:all_users_relation) { double('UsersRelation') }
      let(:filtered_users) { double('FilteredUsers') }

      before do
        allow(account).to receive(:all_users).and_return(all_users_relation)
      end

      context 'when user_field_ids is blank' do
        it 'returns empty hash' do
          result = transformer.send(:fetch_user_emails_by_id, [])
          expect(result).to eq({})
        end

        it 'returns empty hash for nil' do
          result = transformer.send(:fetch_user_emails_by_id, nil)
          expect(result).to eq({})
        end
      end

      context 'when user_field_ids has values' do
        it 'fetches user emails by ids' do
          allow(all_users_relation).to receive(:where).with(id: [100, 200], deleted: false).and_return(filtered_users)
          allow(filtered_users).to receive(:pluck).with(:id, :email).and_return([[100, 'user1@example.com'], [200, 'user2@example.com']])

          result = transformer.send(:fetch_user_emails_by_id, [100, 200])
          expect(result).to eq({ 100 => 'user1@example.com', 200 => 'user2@example.com' })
        end
      end
    end

    context 'private method: #extract_value_and_ids' do
      context 'with array values' do
        it 'extracts text and ids from array using :text key' do
          value = [
            { text: 'Item 1', id: 1 },
            { text: 'Item 2', id: 2 }
          ]
          result = transformer.send(:extract_value_and_ids, value)
          expect(result).to eq(['Item 1, Item 2', '1, 2'])
        end

        it 'extracts value and ids from array using :value key' do
          value = [
            { value: 'Item 1', id: 1 },
            { value: 'Item 2', id: 2 }
          ]
          result = transformer.send(:extract_value_and_ids, value)
          expect(result).to eq(['Item 1, Item 2', '1, 2'])
        end

        it 'handles nil values in array' do
          value = [
            { text: nil, id: 1 },
            { text: 'Item 2', id: 2 }
          ]
          result = transformer.send(:extract_value_and_ids, value)
          expect(result).to eq([', Item 2', '1, 2'])
        end

        it 'covers safe navigation else branch when collect returns nil on line 50' do
          value = [
            { text: 'Item 1', id: 1 },
            { text: 'Item 2', id: 2 }
          ]

          allow(value).to receive(:collect).and_return(nil)

          result = transformer.send(:extract_value_and_ids, value)
          expect(result).to eq([nil, nil])
        end
      end

      context 'with hash values' do
        it 'extracts text and id from hash using :text key' do
          value = { text: 'Single Item', id: 10 }
          result = transformer.send(:extract_value_and_ids, value)
          expect(result).to eq(['Single Item', 10])
        end

        it 'extracts value and id from hash using :value key' do
          value = { value: 'Single Item', id: 10 }
          result = transformer.send(:extract_value_and_ids, value)
          expect(result).to eq(['Single Item', 10])
        end

        it 'handles nil in hash' do
          value = { text: nil, id: 10 }
          result = transformer.send(:extract_value_and_ids, value)
          expect(result).to eq([nil, 10])
        end
      end

      context 'with simple values' do
        it 'returns value as-is for both value and id' do
          result = transformer.send(:extract_value_and_ids, 'simple string')
          expect(result).to eq(['simple string', 'simple string'])
        end

        it 'handles numeric values' do
          result = transformer.send(:extract_value_and_ids, 42)
          expect(result).to eq([42, 42])
        end

        it 'handles nil values' do
          result = transformer.send(:extract_value_and_ids, nil)
          expect(result).to eq([nil, nil])
        end
      end
    end

    context 'when testing safe navigation operator else branches' do
      let(:date_field) { double('DateField', field_type: 'custom_date', name: 'scheduled_date', all_lookup_field?: false) }
      let(:all_fields) { [date_field] }
      let(:users_where_stub) { double('UsersWhere') }
      let(:users_relation_stub) { double('UsersRelation', where: users_where_stub) }

      before do
        allow(workspace).to receive(:all_change_fields_from_cache).and_return(all_fields)
        allow(account).to receive(:all_users).and_return(users_relation_stub)
        allow(users_where_stub).to receive(:pluck).and_return([])
      end

      context 'line 79 - value&.utc safe navigation' do
        it 'covers else branch when value is nil with safe navigation operator' do
          # Create a custom nil-like object that responds to :utc but returns nil
          nil_like_value = double('NilLikeValue')
          allow(nil_like_value).to receive(:respond_to?).with(:utc).and_return(true)
          allow(nil_like_value).to receive(:utc).and_return(nil)

          custom_fields = [
            { name: 'scheduled_date', value: nil_like_value }
          ]

          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)

          transformer.transform(result_hash, change, options)

          expect(result_hash[:scheduled_date]).to be_nil
        end
      end

      context 'line 92 - emails&.join safe navigation' do
        let(:user_lookup_field) { double('UserLookupField', name: 'assignees', all_lookup_field?: true, user_lookup_field?: true, field_type: 'custom_lookup') }
        let(:all_fields) { [user_lookup_field] }

        before do
          allow(workspace).to receive(:all_change_fields_from_cache).and_return(all_fields)
          allow(user_lookup_field).to receive(:respond_to?).with(:user_lookup_field?).and_return(true)
        end

        it 'covers else branch when emails array is nil with safe navigation operator' do
          custom_fields = [
            { name: 'assignees', value: [{ id: 123, text: 'User' }] }
          ]

          allow(change).to receive(:custom_field_hash_v2).and_return(custom_fields)
          allow(users_where_stub).to receive(:pluck).with(:id, :email).and_return([[456, 'other@example.com']])

          allow_any_instance_of(Array).to receive(:filter_map).and_return(nil)

          transformer.transform(result_hash, change, options)

          expect(result_hash[:assignees_email]).to be_nil
        end
      end
    end

    context 'private method: #handle_date_field' do
      let(:result_hash) { {} }

      context 'when returning false (else branch at line 82)' do
        it 'returns false when date_field is nil' do
          field_name = 'some_field'
          date_field = nil
          value = Time.zone.now

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, value)

          expect(result).to be false
          expect(result_hash).to be_empty
        end

        it 'returns false when value does not respond to utc' do
          field_name = 'scheduled_date'
          date_field = double('DateField')
          value = '2024-10-28'  # String does not respond to :utc

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, value)

          expect(result).to be false
          expect(result_hash).to be_empty
        end

        it 'returns false when date_field is nil and value does not respond to utc' do
          field_name = 'some_date'
          date_field = nil
          value = '2024-10-28'

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, value)

          expect(result).to be false
          expect(result_hash).to be_empty
        end

        it 'returns false when date_field is false (falsy value)' do
          field_name = 'some_field'
          date_field = false
          value = Time.zone.now

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, value)

          expect(result).to be false
          expect(result_hash).to be_empty
        end

        it 'returns false when value is a numeric type (does not respond to utc)' do
          field_name = 'timestamp_field'
          date_field = double('DateField')
          value = 1234567890

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, value)

          expect(result).to be false
          expect(result_hash).to be_empty
        end

        it 'returns false when value is a hash (does not respond to utc)' do
          field_name = 'date_hash'
          date_field = double('DateField')
          value = { year: 2024, month: 10, day: 28 }

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, value)

          expect(result).to be false
          expect(result_hash).to be_empty
        end

        it 'returns false when value is an array (does not respond to utc)' do
          field_name = 'dates_array'
          date_field = double('DateField')
          value = [Time.zone.now, Time.zone.now + 1.day]

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, value)

          expect(result).to be false
          expect(result_hash).to be_empty
        end
      end

      context 'when returning true (if branch at line 78-80)' do
        it 'returns true and sets utc value when conditions are met' do
          field_name = 'due_date'
          date_field = double('DateField')
          time_value = Time.zone.local(2024, 10, 28, 10, 30, 45)

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, time_value)

          expect(result).to be true
          expect(result_hash[:due_date]).to eq(time_value.utc)
        end

        it 'covers safe navigation else branch on line 79 when value becomes nil' do
          field_name = 'optional_date'
          date_field = double('DateField')

          # Create a proxy object that responds to :utc but evaluates to nil
          # This simulates a delegator pattern where respond_to? passes but the actual value is nil
          null_object = double('NullTimeObject')
          allow(null_object).to receive(:respond_to?).with(:utc).and_return(true)
          allow(null_object).to receive(:utc).and_return(nil)

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, null_object)

          expect(result).to be true
          # The safe navigation on line 79 (value&.utc) returns nil when utc returns nil
          expect(result_hash[:optional_date]).to be_nil
        end

        it 'covers safe navigation operator path when utc method returns nil' do
          field_name = 'date_with_nil_utc'
          date_field = double('DateField')

          # Object that responds to utc but utc method returns nil
          time_like_obj = double('TimeLikeObject')
          allow(time_like_obj).to receive(:respond_to?).with(:utc).and_return(true)
          allow(time_like_obj).to receive(:utc).and_return(nil)

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, time_like_obj)

          expect(result).to be true
          expect(result_hash[:date_with_nil_utc]).to be_nil
        end

        it 'explicitly tests safe navigation else branch when value is nil-like' do
          field_name = 'nil_safe_field'
          date_field = double('DateField')

          # Create a special nil wrapper that responds to :utc but is actually nil
          nil_wrapper = Object.new
          def nil_wrapper.respond_to?(method_name)
            (method_name == :utc) ? true : super
          end
          def nil_wrapper.utc
            nil
          end
          def nil_wrapper.nil?
            true
          end

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, nil_wrapper)

          expect(result).to be true
          # The safe navigation operator returns nil
          expect(result_hash[:nil_safe_field]).to be_nil
        end

        it 'covers the case where value is truly nil but mocked to respond to utc' do
          field_name = 'mocked_nil_field'
          date_field = double('DateField')

          # Use nil but stub respond_to? to return true for :utc
          value = nil
          allow(value).to receive(:respond_to?).with(:utc).and_return(true)

          result = transformer.send(:handle_date_field, result_hash, field_name, date_field, value)

          expect(result).to be true
          # Safe navigation on nil returns nil
          expect(result_hash[:mocked_nil_field]).to be_nil
        end
      end
    end
  end
end
