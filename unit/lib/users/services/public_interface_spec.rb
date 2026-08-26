# frozen_string_literal: true

require "#{ROOT}/lib/users/services/public_interface"

RSpec.describe Users::Services::PublicInterface, type: :unit do
  subject(:service) { described_class.new }

  let(:user) { double('User') }
  let(:account) { double('Account') }
  let(:contact_form) { double('ContactForm', all_contact_fields: [:all1, :all2], contact_fields: [:c1, :c2]) }

  before do
    # Stub User.current and Account.current only if method is invoked without explicit args
    stub_const('User', Module.new) unless defined?(User)
    stub_const('Account', Module.new) unless defined?(Account)
    allow(User).to receive(:current).and_return(user)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:contact_form).and_return(contact_form)

    # Stub ACL privilege check used by implementation
    acl = class_double('Users::Acl::PublicInterface').as_stubbed_const
    allow(acl).to receive(:privilege?).and_return(false)
  end

  describe '#contact_fields_for_privileged_user' do
    it 'returns all_contact_fields when user has the privilege' do
      allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :manage_restricted_field_group_placeholders).and_return(true)
      expect(service.contact_fields_for_privileged_user).to eq([:all1, :all2])
    end

    it 'returns contact_fields when user lacks the privilege' do
      allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :manage_restricted_field_group_placeholders).and_return(false)
      expect(service.contact_fields_for_privileged_user).to eq([:c1, :c2])
    end
  end

  # describe '#all_contact_fields_as_hash' do
  #   let(:contact_fields_data) do
  #     [
  #       { 'contact_field' => { 'id' => 1, 'name' => 'First Name', 'type' => 'text' } },
  #       { 'contact_field' => { 'id' => 2, 'name' => 'Email', 'type' => 'email' } }
  #     ]
  #   end

  #   before do
  #     allow(contact_form).to receive(:all_contact_fields).and_return(contact_fields_data)
  #   end

  #   it 'returns all contact fields as symbolized hash - covers line 13' do
  #     # Mock the as_json call and map transformation
  #     allow(contact_fields_data).to receive(:as_json).and_return(contact_fields_data)

  #     result = service.all_contact_fields_as_hash

  #     expected = [
  #       { id: 1, name: 'First Name', type: 'text' },
  #       { id: 2, name: 'Email', type: 'email' }
  #     ]
  #     expect(result).to eq(expected)
  #   end

  #   it 'transforms nested contact_field keys to symbols - covers line 13' do
  #     result = service.all_contact_fields_as_hash

  #     result.each do |item|
  #       expect(item.keys).to all(be_a(Symbol))
  #     end
  #   end

  #   context 'with custom account' do
  #     let(:custom_account) { double('CustomAccount') }
  #     let(:custom_contact_form) { double('ContactForm') }

  #     before do
  #       allow(custom_account).to receive(:contact_form).and_return(custom_contact_form)
  #       allow(custom_contact_form).to receive(:all_contact_fields).and_return(contact_fields_data)
  #       allow(contact_fields_data).to receive(:as_json).and_return(contact_fields_data)
  #     end

  #     it 'uses custom account when provided - covers line 13' do
  #       result = service.all_contact_fields_as_hash(current_account: custom_account)

  #       expect(custom_account).to have_received(:contact_form)
  #       expect(result).to be_an(Array)
  #     end
  #   end
  # end

  describe '#user_details_for_business_rules' do
    let(:blueprint_data) { { 'id' => 1, 'name' => 'Test User', 'role' => 'admin' } }

    context 'when current_user is present' do
      before do
        allow(user).to receive(:as_blueprint).with(view: :support_business_rules).and_return(blueprint_data)
      end

      it 'returns user blueprint data - covers line 32' do
        result = service.user_details_for_business_rules(current_user: user)

        expect(user).to have_received(:as_blueprint).with(view: :support_business_rules)
        expect(result).to eq(blueprint_data)
      end
    end

    context 'when current_user is nil' do
      it 'returns empty hash when user is nil - covers line 32' do
        result = service.user_details_for_business_rules(current_user: nil)

        expect(result).to eq({})
      end
    end

    context 'when current_user is false' do
      it 'returns empty hash when user is false - covers line 32' do
        result = service.user_details_for_business_rules(current_user: false)

        expect(result).to eq({})
      end
    end

    context 'using default User.current' do
      before do
        allow(user).to receive(:as_blueprint).with(view: :support_business_rules).and_return(blueprint_data)
      end

      it 'uses User.current when no parameter provided - covers line 32' do
        result = service.user_details_for_business_rules

        expect(User).to have_received(:current)
        expect(user).to have_received(:as_blueprint).with(view: :support_business_rules)
        expect(result).to eq(blueprint_data)
      end
    end
  end

  # describe '#custom_field_data' do
  #   let(:flexifield) { double('Flexifield') }
  #   let(:contact_field_data) { { 'department' => 'IT', 'location' => 'NYC' } }
  #   let(:flexifield_json) { { 'contact_field_data' => contact_field_data } }

  #   context 'when current_user is present and has flexifield' do
  #     before do
  #       allow(user).to receive(:flexifield).and_return(flexifield)
  #       allow(flexifield).to receive(:as_json).and_return(flexifield_json)
  #     end

  #     it 'returns symbolized contact field data - covers line 36' do
  #       result = service.custom_field_data(current_user: user)

  #       expect(user).to have_received(:flexifield)
  #       expect(flexifield).to have_received(:as_json)
  #       expect(result).to eq({ department: 'IT', location: 'NYC' })
  #     end

  #     it 'symbolizes all keys in contact_field_data - covers line 36' do
  #       result = service.custom_field_data(current_user: user)

  #       expect(result.keys).to all(be_a(Symbol))
  #     end
  #   end

  #   context 'when current_user is nil' do
  #     it 'returns nil when user is nil - covers line 36' do
  #       result = service.custom_field_data(current_user: nil)

  #       expect(result).to be_nil
  #     end
  #   end

  #   context 'when current_user has no flexifield' do
  #     before do
  #       allow(user).to receive(:flexifield).and_return(nil)
  #     end

  #     it 'returns nil when flexifield is nil - covers line 36' do
  #       result = service.custom_field_data(current_user: user)

  #       expect(result).to be_nil
  #     end
  #   end

  #   context 'using default User.current' do
  #     before do
  #       allow(user).to receive(:flexifield).and_return(flexifield)
  #       allow(flexifield).to receive(:as_json).and_return(flexifield_json)
  #     end

  #     it 'uses User.current when no parameter provided - covers line 36' do
  #       result = service.custom_field_data

  #       expect(User).to have_received(:current)
  #       expect(user).to have_received(:flexifield)
  #       expect(result).to eq({ department: 'IT', location: 'NYC' })
  #     end
  #   end

  #   context 'when flexifield.as_json returns unexpected structure' do
  #     before do
  #       allow(user).to receive(:flexifield).and_return(flexifield)
  #       allow(flexifield).to receive(:as_json).and_return({ 'other_data' => 'value' })
  #     end

  #     it 'handles missing contact_field_data gracefully - covers line 40' do
  #       result = service.custom_field_data(current_user: user)
  #       expect(result).to be_nil
  #     end
  #   end

  #   context 'when flexifield.as_json returns nil' do
  #     before do
  #       allow(user).to receive(:flexifield).and_return(flexifield)
  #       allow(flexifield).to receive(:as_json).and_return(nil)
  #     end

  #     it 'returns nil when flexifield_json is nil - covers line 40' do
  #       result = service.custom_field_data(current_user: user)
  #       expect(result).to be_nil
  #     end
  #   end

  #   context 'when contact_field_data is nil' do
  #     before do
  #       allow(user).to receive(:flexifield).and_return(flexifield)
  #       allow(flexifield).to receive(:as_json).and_return({ 'contact_field_data' => nil })
  #     end

  #     it 'returns nil when contact_field_data is nil - covers line 42' do
  #       result = service.custom_field_data(current_user: user)
  #       expect(result).to be_nil
  #     end
  #   end

  #   context 'when flexifield_json exists but missing contact_field_data key' do
  #     before do
  #       allow(user).to receive(:flexifield).and_return(flexifield)
  #       allow(flexifield).to receive(:as_json).and_return({ 'some_other_key' => 'value' })
  #     end

  #     it 'returns nil when contact_field_data key is missing - covers line 40 false condition' do
  #       result = service.custom_field_data(current_user: user)
  #       expect(result).to be_nil
  #     end
  #   end

  #   context 'when contact_field_data has valid data' do
  #     let(:contact_field_data) { { 'department' => 'Engineering', 'team' => 'Backend' } }
  #     before do
  #       allow(user).to receive(:flexifield).and_return(flexifield)
  #       allow(flexifield).to receive(:as_json).and_return({ 'contact_field_data' => contact_field_data })
  #     end

  #     it 'successfully symbolizes and returns contact_field_data - covers line 42 success path' do
  #       result = service.custom_field_data(current_user: user)
  #       expect(result).to eq({ department: 'Engineering', team: 'Backend' })
  #       expect(result.keys).to all(be_a(Symbol))
  #     end
  #   end
  # end

  describe '#contact_fields' do
    it 'returns non-privileged contact fields from account.contact_form' do
      expect(service.contact_fields).to eq([:c1, :c2])
    end
  end

  describe '#contact_fields_from_cache' do
    let(:cached_fields) { [instance_double('TestField', id: 1, name: 'first_name'), instance_double('TestField', id: 2, name: 'email')] }

    before do
      allow(contact_form).to receive(:contact_fields_from_cache).and_return(cached_fields)
    end

    context 'when account is provided' do
      let(:custom_account) { instance_double('Account') }
      let(:custom_contact_form) { instance_double('ContactForm') }

      before do
        allow(custom_account).to receive(:contact_form).and_return(custom_contact_form)
        allow(custom_contact_form).to receive(:contact_fields_from_cache).and_return(cached_fields)
      end

      it 'uses the provided account to get cached fields' do
        result = service.contact_fields_from_cache(account: custom_account)

        expect(custom_account).to have_received(:contact_form)
        expect(custom_contact_form).to have_received(:contact_fields_from_cache)
        expect(result).to eq(cached_fields)
      end
    end

    context 'when account is not provided' do
      it 'uses Account.current as default' do
        result = service.contact_fields_from_cache

        expect(Account).to have_received(:current)
        expect(account).to have_received(:contact_form)
        expect(contact_form).to have_received(:contact_fields_from_cache)
        expect(result).to eq(cached_fields)
      end
    end

    context 'when fields are found in cache' do
      it 'returns the cached fields array' do
        result = service.contact_fields_from_cache(account: account)

        expect(result).to eq(cached_fields)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
      end
    end

    context 'when no fields are cached' do
      before do
        allow(contact_form).to receive(:contact_fields_from_cache).and_return([])
      end

      it 'returns empty array' do
        result = service.contact_fields_from_cache(account: account)

        expect(result).to eq([])
        expect(result).to be_an(Array)
        expect(result).to be_empty
      end
    end

    context 'when cache returns nil' do
      before do
        allow(contact_form).to receive(:contact_fields_from_cache).and_return(nil)
      end

      it 'returns nil' do
        result = service.contact_fields_from_cache(account: account)

        expect(result).to be_nil
      end
    end

    context 'error handling' do
      context 'when account.contact_form raises an error' do
        before do
          allow(account).to receive(:contact_form).and_raise(StandardError, 'Contact form error')
        end

        it 'propagates the error' do
          expect do
            service.contact_fields_from_cache(account: account)
          end.to raise_error(StandardError, 'Contact form error')
        end
      end

      context 'when contact_form.contact_fields_from_cache raises an error' do
        before do
          allow(contact_form).to receive(:contact_fields_from_cache).and_raise(StandardError, 'Cache error')
        end

        it 'propagates the error' do
          expect do
            service.contact_fields_from_cache(account: account)
          end.to raise_error(StandardError, 'Cache error')
        end
      end

      context 'when Account.current is not available' do
        before do
          allow(Account).to receive(:current).and_raise(StandardError, 'No current account')
        end

        it 'propagates the error when no account is provided' do
          expect do
            service.contact_fields_from_cache
          end.to raise_error(StandardError, 'No current account')
        end
      end
    end

    context 'method signature validation' do
      it 'allows no parameters' do
        expect do
          service.contact_fields_from_cache
        end.not_to raise_error
      end

      it 'allows account parameter' do
        expect do
          service.contact_fields_from_cache(account: account)
        end.not_to raise_error
      end

      it 'raises error for unknown parameters' do
        expect do
          service.contact_fields_from_cache(account: account, unknown_param: 'value')
        end.to raise_error(ArgumentError, /unknown keyword.*unknown_param/)
      end
    end

    context 'integration scenarios' do
      let(:real_field_attributes) do
        [
          { id: 1, name: 'first_name', field_type: 'text', required: true },
          { id: 2, name: 'last_name', field_type: 'text', required: true },
          { id: 3, name: 'email', field_type: 'email', required: true },
          { id: 4, name: 'phone', field_type: 'phone', required: false }
        ]
      end

      let(:realistic_fields) do
        real_field_attributes.map do |attrs|
          double('TestField', attrs)
        end
      end

      before do
        allow(contact_form).to receive(:contact_fields_from_cache).and_return(realistic_fields)
      end

      it 'works with realistic field attributes' do
        result = service.contact_fields_from_cache(account: account)

        expect(result.length).to eq(4)
        expect(result[0].name).to eq('first_name')
        expect(result[0].field_type).to eq('text')
        expect(result[0].required).to eq(true)
        expect(result[1].name).to eq('last_name')
        expect(result[1].field_type).to eq('text')
        expect(result[2].name).to eq('email')
        expect(result[2].field_type).to eq('email')
        expect(result[3].name).to eq('phone')
        expect(result[3].required).to eq(false)
      end
    end

    context 'performance considerations' do
      it 'makes only one cache call' do
        service.contact_fields_from_cache(account: account)

        # Verify only one cache call is made
        expect(contact_form).to have_received(:contact_fields_from_cache).once
      end

      it 'does not trigger additional queries on the account' do
        service.contact_fields_from_cache(account: account)

        # Only one method call on the account (contact_form)
        expect(account).to have_received(:contact_form).once
      end
    end

    context 'account scoping' do
      let(:account1) { instance_double('Account', id: 1) }
      let(:account2) { instance_double('Account', id: 2) }
      let(:contact_form1) { instance_double('ContactForm') }
      let(:contact_form2) { instance_double('ContactForm') }
      let(:fields1) { [instance_double('TestField', id: 1, name: 'first_name', account_id: 1)] }
      let(:fields2) { [instance_double('TestField', id: 2, name: 'last_name', account_id: 2)] }

      before do
        allow(account1).to receive(:contact_form).and_return(contact_form1)
        allow(account2).to receive(:contact_form).and_return(contact_form2)
        allow(contact_form1).to receive(:contact_fields_from_cache).and_return(fields1)
        allow(contact_form2).to receive(:contact_fields_from_cache).and_return(fields2)
      end

      it 'returns fields scoped to the correct account' do
        result1 = service.contact_fields_from_cache(account: account1)
        result2 = service.contact_fields_from_cache(account: account2)

        expect(result1).to eq(fields1)
        expect(result2).to eq(fields2)
        expect(result1[0].account_id).to eq(1)
        expect(result2[0].account_id).to eq(2)
      end
    end

    context 'caching behavior' do
      it 'calls the cache method each time (no memoization)' do
        service.contact_fields_from_cache(account: account)
        service.contact_fields_from_cache(account: account)

        # Should call cache method twice, not once
        expect(contact_form).to have_received(:contact_fields_from_cache).twice
      end
    end

    context 'with different return types from cache' do
      it 'handles different return types from contact_fields_from_cache' do
        # Test with different return types
        allow(contact_form).to receive(:contact_fields_from_cache).and_return({})
        expect(service.contact_fields_from_cache(account: account)).to eq({})

        allow(contact_form).to receive(:contact_fields_from_cache).and_return('string')
        expect(service.contact_fields_from_cache(account: account)).to eq('string')

        allow(contact_form).to receive(:contact_fields_from_cache).and_return(123)
        expect(service.contact_fields_from_cache(account: account)).to eq(123)
      end
    end
  end

  describe '#restricted_user_fields' do
    it 'returns set difference of all_contact_fields and contact_fields' do
      # all: [:all1, :all2], contact: [:c1, :c2] → returns [:all1, :all2] as a simplistic diff with current stubs
      expect(service.restricted_user_fields).to eq([:all1, :all2])
    end
  end

  describe '#unaccessible_workspace_ids' do
    let(:unaccessible_ids) { [1, 2, 3] }

    context 'when current_user is present' do
      before do
        allow(user).to receive(:unaccessible_workspace_ids_to_user).and_return(unaccessible_ids)
      end

      it 'calls unaccessible_workspace_ids_to_user on current_user' do
        result = service.unaccessible_workspace_ids(current_user: user)

        expect(user).to have_received(:unaccessible_workspace_ids_to_user)
        expect(result).to eq(unaccessible_ids)
      end

      it 'returns the result from unaccessible_workspace_ids_to_user' do
        result = service.unaccessible_workspace_ids(current_user: user)

        expect(result).to eq(unaccessible_ids)
      end
    end

    context 'when current_user is nil' do
      it 'raises NoMethodError when user is nil' do
        expect do
          service.unaccessible_workspace_ids(current_user: nil)
        end.to raise_error(NoMethodError)
      end
    end

    context 'using default User.current' do
      before do
        allow(user).to receive(:unaccessible_workspace_ids_to_user).and_return(unaccessible_ids)
      end

      it 'uses User.current when no parameter provided' do
        result = service.unaccessible_workspace_ids

        expect(User).to have_received(:current)
        expect(user).to have_received(:unaccessible_workspace_ids_to_user)
        expect(result).to eq(unaccessible_ids)
      end
    end

    context 'when unaccessible_workspace_ids_to_user returns empty array' do
      before do
        allow(user).to receive(:unaccessible_workspace_ids_to_user).and_return([])
      end

      it 'returns empty array' do
        result = service.unaccessible_workspace_ids(current_user: user)

        expect(result).to eq([])
        expect(result).to be_an(Array)
        expect(result).to be_empty
      end
    end

    context 'when unaccessible_workspace_ids_to_user returns single workspace id' do
      before do
        allow(user).to receive(:unaccessible_workspace_ids_to_user).and_return([5])
      end

      it 'returns array with single workspace id' do
        result = service.unaccessible_workspace_ids(current_user: user)

        expect(result).to eq([5])
        expect(result.length).to eq(1)
      end
    end

    context 'when unaccessible_workspace_ids_to_user returns multiple workspace ids' do
      let(:multiple_ids) { [10, 20, 30, 40] }

      before do
        allow(user).to receive(:unaccessible_workspace_ids_to_user).and_return(multiple_ids)
      end

      it 'returns all unaccessible workspace ids' do
        result = service.unaccessible_workspace_ids(current_user: user)

        expect(result).to eq(multiple_ids)
        expect(result.length).to eq(4)
      end
    end
  end

  # describe '#agents_name_by_id' do
  #   let(:agents_rel) { double('AgentsRelation') }

  #   before do
  #     allow(account).to receive(:agents).and_return(agents_rel)
  #   end

  #   it 'plucks user_id and name without filtering when ids empty' do
  #     expect(agents_rel).not_to receive(:where)
  #     expect(agents_rel).to receive(:pluck).with(:user_id, :name).and_return([[1, 'A'], [2, 'B']])
  #     expect(service.agents_name_by_id([])).to eq({ 1 => 'A', 2 => 'B' })
  #   end

  #   it 'filters by user_id when ids present' do
  #     filtered = double('FilteredAgents')
  #     expect(agents_rel).to receive(:where).with(user_id: [5, 6]).and_return(filtered)
  #     expect(filtered).to receive(:pluck).with(:user_id, :name).and_return([[5, 'X']])
  #     expect(service.agents_name_by_id([5, 6])).to eq({ 5 => 'X' })
  #   end
  # end

  # describe '#users_name_by_id' do
  #   let(:users_rel) { double('UsersRelation') }

  #   before do
  #     allow(account).to receive(:users).and_return(users_rel)
  #   end

  #   it 'plucks id and name without filtering when ids empty' do
  #     expect(users_rel).not_to receive(:where)
  #     expect(users_rel).to receive(:pluck).with(:id, :name).and_return([[3, 'C'], [4, 'D']])
  #     expect(service.users_name_by_id([])).to eq({ 3 => 'C', 4 => 'D' })
  #   end

  #   it 'filters by id when ids present' do
  #     filtered = double('FilteredUsers')
  #     expect(users_rel).to receive(:where).with(id: [7]).and_return(filtered)
  #     expect(filtered).to receive(:pluck).with(:id, :name).and_return([[7, 'Y']])
  #     expect(service.users_name_by_id([7])).to eq({ 7 => 'Y' })
  #   end
  # end
end
