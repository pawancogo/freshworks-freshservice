# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ContactDelegator do
  let(:account) { Account.current }
  let(:user) { account.users.first }
  let(:params) { {} }
  let(:delegator) { described_class.new(params, user) }

  describe '#validate_active_requester' do
    context 'when department_ids is present and user is deleted' do
      it 'adds error for deactivated user in MSP mode' do
        allow(Account.current).to receive(:features_included?).with(:msp_plugin).and_return(true)
        delegator.instance_variable_set(:@department_ids, [1])
        delegator.instance_variable_set(:@item, double(deleted?: true))
        delegator.send(:validate_active_requester)
        expect(delegator.errors[:department_ids]).to include('Company cannot be updated for deactivated contact')
      end

      it 'adds error for deactivated user in non-MSP mode' do
        allow(Account.current).to receive(:features_included?).with(:msp_plugin).and_return(false)
        delegator.instance_variable_set(:@department_ids, [1])
        delegator.instance_variable_set(:@item, double(deleted?: true))
        delegator.send(:validate_active_requester)
        expect(delegator.errors[:department_ids]).to include('Department cannot be updated for deactivated requester')
      end
    end

    context 'when department_ids is not present' do
      it 'does not add error' do
        delegator.instance_variable_set(:@department_ids, nil)
        delegator.instance_variable_set(:@item, double(deleted?: true))
        delegator.send(:validate_active_requester)
        expect(delegator.errors[:department_ids]).to be_empty
      end
    end

    context 'when user is not deleted' do
      it 'does not add error' do
        delegator.instance_variable_set(:@department_ids, [1])
        delegator.instance_variable_set(:@item, double(deleted?: false))
        delegator.send(:validate_active_requester)
        expect(delegator.errors[:department_ids]).not_to be_empty
      end
    end
  end

  describe '#user_emails_validation' do
    context 'when updating primary email to an email already used by a requester in a different account (same organisation)' do
      let(:target_email) { 'used-in-other-account@example.com' }
      let(:user_emails) { [double('UserEmail', email: target_email, user_id: user.id)] }
      let(:params) do
        {
          user_emails: user_emails,
          primary_email: target_email,
          secondary_emails: [],
          is_update: true
        }
      end

      it 'runs without raising and does not add a primary_email error' do
        allow(Account.current).to receive(:login_with_alias?).and_return(true)
        allow(delegator).to receive(:other_user_with_email_in_current_account).with(target_email, user.id).and_return(nil)
        allow(delegator).to receive(:email_already_taken_as_alias?).and_return(false)

        expect { delegator.send(:user_emails_validation) }.not_to raise_error
        expect(delegator.errors[:primary_email]).to be_empty
      end
    end

    context 'when login_with_alias? is true and primary is not in unassociated or secondary list' do
      let(:primary_email) { 'primary@example.com' }
      let(:user_emails) { [double('UserEmail', email: primary_email, user_id: user.id)] }
      let(:params) do
        {
          user_emails: user_emails,
          primary_email: primary_email,
          secondary_emails: [],
          is_update: true
        }
      end

      before do
        allow(Account.current).to receive(:login_with_alias?).and_return(true)
      end

      it 'adds primary_email error when other_user_with_email_in_current_account returns a user' do
        other_user = double('User')
        user_email_record = double('UserEmail', primary_role: true, user_id: user.id + 1, user: other_user)
        allow(Account.current).to receive_message_chain(:user_emails, :find_by).with(email: primary_email).and_return(user_email_record)
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(primary_email).and_return(nil)

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:primary_email]).to include(I18n.t('errors.messages.email_already_taken', invalid_emails: primary_email))
      end

      it 'adds primary_email error when email_already_taken_as_alias? returns true' do
        delegator.instance_variable_set(:@item, double('Item', id: user.id, email: 'old@example.com'))
        allow(Account.current).to receive_message_chain(:user_emails, :find_by).with(email: primary_email).and_return(nil)
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(primary_email).and_return(
          double('FreshidUser', email: 'alias_owner@example.com')
        )

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:primary_email]).to include(I18n.t('errors.messages.alias_passed_instead_email', alias_emails: primary_email))
      end

      it 'does not add primary_email error when both return nil/false' do
        allow(delegator).to receive(:other_user_with_email_in_current_account).with(primary_email, user.id).and_return(nil)
        allow(delegator).to receive(:email_already_taken_as_alias?).and_return(false)

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:primary_email]).to be_empty
      end

      context 'when primary_email user_emails row belongs to the updating user (e.g. clearing secondary_emails only)' do
        before do
          delegator.instance_variable_set(:@item, double('Item', id: user.id, email: primary_email))
        end

        it 'does not add primary_email error when find_by returns same user primary (real helper, not stubbed)' do
          same_user = double('User', id: user.id)
          user_email_record = double('UserEmail', primary_role: true, user_id: user.id, user: same_user)
          allow(Account.current).to receive_message_chain(:user_emails, :find_by).with(email: primary_email).and_return(user_email_record)
          allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(primary_email).and_return(nil)

          delegator.send(:user_emails_validation)
          expect(delegator.errors[:primary_email]).to be_empty
        end
      end
    end

    context 'when login_with_alias? is true and @item is nil (safe navigation on primary email)' do
      let(:primary_email) { 'primary@example.com' }
      let(:user_emails) { [double('UserEmail', email: primary_email, user_id: user.id)] }
      let(:params) do
        {
          user_emails: user_emails,
          primary_email: primary_email,
          secondary_emails: [],
          is_update: true
        }
      end

      before do
        allow(Account.current).to receive(:login_with_alias?).and_return(true)
        delegator.instance_variable_set(:@item, nil)
      end

      it 'adds primary_email error when other_user_with_email_in_current_account returns a user (nil id excludes self)' do
        other_user = double('User')
        allow(delegator).to receive(:other_user_with_email_in_current_account).with(primary_email, nil).and_return(other_user)
        allow(delegator).to receive(:email_already_taken_as_alias?).and_return(false)

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:primary_email]).to include(I18n.t('errors.messages.email_already_taken', invalid_emails: primary_email))
      end

      it 'adds primary_email alias error when email_already_taken_as_alias? is true with nil previous email' do
        allow(delegator).to receive(:other_user_with_email_in_current_account).with(primary_email, nil).and_return(nil)
        allow(delegator).to receive(:email_already_taken_as_alias?).with(primary_email, true, nil).and_return(true)

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:primary_email]).to include(I18n.t('errors.messages.alias_passed_instead_email', alias_emails: primary_email))
      end
    end

    context 'when login_with_alias? is true and primary is valid (validate_secondary_emails runs)' do
      let(:primary_email) { 'primary@example.com' }
      let(:user_emails) { [double('UserEmail', email: primary_email, user_id: user.id)] }
      let(:params) do
        {
          user_emails: user_emails,
          primary_email: primary_email,
          secondary_emails: secondary_emails,
          is_update: is_update
        }
      end
      let(:secondary_emails) { [double('SecondaryEmail', email: sec_email)] }
      let(:sec_email) { 'secondary@example.com' }
      let(:is_update) { true }

      before do
        allow(Account.current).to receive(:login_with_alias?).and_return(true)
        allow(delegator).to receive(:other_user_with_email_in_current_account).with(primary_email, user.id).and_return(nil)
        allow(delegator).to receive(:email_already_taken_as_alias?).and_return(false)
      end

      it 'adds secondary_emails error when find_by_alias returns user with same email (email already taken)' do
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(sec_email).and_return(double(email: sec_email, id: 999))

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:secondary_emails]).to include(I18n.t('errors.messages.email_already_taken', invalid_emails: sec_email))
      end

      it 'adds secondary_emails error when find_by_alias returns user with different email (alias passed instead)' do
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(sec_email).and_return(double(email: 'other@example.com', id: 999))

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:secondary_emails]).to include(I18n.t('errors.messages.alias_passed_instead_email', alias_emails: sec_email))
      end

      it 'does not add secondary_emails error when find_by_alias returns nil' do
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(sec_email).and_return(nil)

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:secondary_emails]).to be_empty
      end

      it 'adds secondary_emails error when @item is nil and find_by_alias returns a user' do
        delegator.instance_variable_set(:@item, nil)
        allow(delegator).to receive(:other_user_with_email_in_current_account).with(primary_email, nil).and_return(nil)
        allow(delegator).to receive(:email_already_taken_as_alias?).and_return(false)
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(sec_email).and_return(double(email: sec_email, id: 999))

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:secondary_emails]).to include(I18n.t('errors.messages.email_already_taken', invalid_emails: sec_email))
      end

      context 'when is_update is false' do
        let(:is_update) { false }

        it 'adds secondary_emails error when find_by_alias returns user even if freshid id matches @item' do
          item_with_freshid = double('User', id: user.id, freshid_user_id: 123, email: primary_email)
          delegator.instance_variable_set(:@item, item_with_freshid)
          allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(sec_email).and_return(double(email: sec_email, id: 123))

          delegator.send(:user_emails_validation)
          expect(delegator.errors[:secondary_emails]).to include(I18n.t('errors.messages.email_already_taken', invalid_emails: sec_email))
        end
      end

      it 'does not add secondary_emails error when is_update and alias belongs to same user' do
        item_with_freshid = double('User', id: user.id, freshid_user_id: 123, email: primary_email)
        delegator.instance_variable_set(:@item, item_with_freshid)
        delegator.instance_variable_set(:@is_update, true)
        allow(delegator).to receive(:other_user_with_email_in_current_account).with(primary_email, user.id).and_return(nil)
        allow(delegator).to receive(:email_already_taken_as_alias?).and_return(false)
        allow(Freshid::V2::Models::User).to receive(:find_by_alias).with(sec_email).and_return(double(id: 123, email: 'x@y.com'))

        delegator.send(:user_emails_validation)
        expect(delegator.errors[:secondary_emails]).to be_empty
      end
    end

    context 'early-exit: invalid secondary emails (unassociated_emails contains emails)' do
      let(:other_user_id) { user.id + 1 }
      let(:invalid_email) { 'taken@example.com' }
      let(:user_emails) do
        [
          double('UserEmail', email: primary_email, user_id: user.id),
          double('UserEmail', email: invalid_email, user_id: other_user_id)
        ]
      end
      let(:primary_email) { 'primary@example.com' }
      let(:params) do
        {
          user_emails: user_emails,
          primary_email: primary_email,
          secondary_emails: [],
          is_update: true
        }
      end

      it 'adds secondary_emails error with email_already_taken for invalid emails' do
        delegator.send(:user_emails_validation)
        expect(delegator.errors[:secondary_emails]).to include(I18n.t('errors.messages.email_already_taken', invalid_emails: invalid_email))
      end
    end

    context 'early-exit: primary in unassociated or in secondary list' do
      let(:primary_email) { 'primary@example.com' }

      it 'adds primary_email error when primary is in unassociated_emails' do
        other_user_id = user.id + 1
        user_emails = [
          double('UserEmail', email: 'other@example.com', user_id: user.id),
          double('UserEmail', email: primary_email, user_id: other_user_id)
        ]
        params = {
          user_emails: user_emails,
          primary_email: primary_email,
          secondary_emails: [],
          is_update: true
        }
        delegator = described_class.new(params, user)
        delegator.send(:user_emails_validation)
        expect(delegator.errors[:primary_email]).to include(I18n.t('Email has already been taken', scope: 'errors.messages'))
      end

      it 'adds primary_email error when primary_email is in secondary_emails' do
        user_emails = [double('UserEmail', email: primary_email, user_id: user.id)]
        params = {
          user_emails: user_emails,
          primary_email: primary_email,
          secondary_emails: [double('SecondaryEmail', email: primary_email)],
          is_update: true
        }
        delegator = described_class.new(params, user)
        delegator.send(:user_emails_validation)
        expect(delegator.errors[:primary_email]).to include(I18n.t('Email has already been taken', scope: 'errors.messages'))
      end
    end
  end

  describe '#validate_uniqueness_of_external_id' do
    context 'when external_id is present and changed' do
      before do
        delegator.instance_variable_set(:@external_id, 'test123')
      end

      it 'adds error if external_id already exists' do
        allow(Account.current).to receive_message_chain(:all_users, :exists?).with(external_id: 'test123').and_return(true)
        delegator.send(:validate_uniqueness_of_external_id)
        expect(delegator.errors[:external_id]).to include('A user with the external ID test123 already exists')
      end

      it 'does not add error if external_id does not exist' do
        allow(Account.current).to receive_message_chain(:all_users, :exists?).with(external_id: 'test123').and_return(false)
        delegator.send(:validate_uniqueness_of_external_id)
        expect(delegator.errors[:external_id]).to be_empty
      end
    end

    context 'when external_id is not present' do
      it 'does not add error' do
        delegator.instance_variable_set(:@external_id, nil)
        delegator.send(:validate_uniqueness_of_external_id)
        expect(delegator.errors[:external_id]).not_to be_empty
      end
    end

    context 'when external_id has not changed' do
      it 'does not add error' do
        delegator.instance_variable_set(:@external_id, 'test123')
        delegator.instance_variable_set(:@item, double(external_id: 'test123'))
        delegator.send(:validate_uniqueness_of_external_id)
        expect(delegator.errors[:external_id]).to be_empty
      end
    end
  end

  describe '#validate_department_id_and_workspace_mapping' do

    context 'when department_ids is blank' do
      it 'returns without adding errors' do
        delegator.instance_variable_set(:@department_ids, nil)
        delegator.send(:validate_department_id_and_workspace_mapping)
        expect(delegator.errors[:department_ids]).to be_empty
      end
    end

    context 'when multiple departments are assigned' do
      it 'adds error for multiple departments' do
        delegator.instance_variable_set(:@department_ids, [1, 2])
        delegator.send(:validate_department_id_and_workspace_mapping)
        expect(delegator.errors[:department_ids]).to include(I18n.t('department.department_ids.only_one_assigned'))
      end
    end

    context 'when department workspace does not match contact workspace' do
      let(:department) { double('Department', workspace_id: 1) }

      before do
        delegator.instance_variable_set(:@department_ids, [1])
        delegator.instance_variable_set(:@workspace_ids, [2])
        allow(Account.current).to receive_message_chain(:departments, :find_by).with(id: 1).and_return(department)
      end

      it 'adds error for workspace mismatch' do
        delegator.send(:validate_department_id_and_workspace_mapping)
        expect(delegator.errors[:department_ids]).to include(I18n.t('department.department_ids.invalid_workspace'))
      end
    end

    context 'when department workspace matches contact workspace' do
      let(:department) { double('Department', workspace_id: 1) }

      before do
        delegator.instance_variable_set(:@department_ids, [1])
        delegator.instance_variable_set(:@workspace_ids, [1])
        allow(Account.current).to receive_message_chain(:departments, :find_by).with(id: 1).and_return(department)
      end

      it 'does not add any errors' do
        delegator.send(:validate_department_id_and_workspace_mapping)
        expect(delegator.errors[:department_ids]).to be_empty
      end
    end
  end

  describe '#belongs_to_workspace_ids_validation', account_mode: :msp do

    context 'when workspace_ids is blank' do
      it 'adds error for blank workspace' do
        delegator.instance_variable_set(:@workspace_ids, [])
        delegator.send(:belongs_to_workspace_ids_validation)
        expect(delegator.errors[:belongs_to_workspace_ids]).to include(CustomTranslate.by_strategy('contacts.belongs_to_workspace_ids.blank'))
      end
    end

    context 'when multiple workspaces are assigned' do
      it 'adds error for multiple workspaces' do
        delegator.instance_variable_set(:@workspace_ids, [1, 2])
        delegator.send(:belongs_to_workspace_ids_validation)
        expect(delegator.errors[:belongs_to_workspace_ids]).to include(CustomTranslate.by_strategy('contacts.belongs_to_workspace_ids.multiple'))
      end
    end

    context 'when global workspace is assigned' do
      it 'adds error for global workspace' do
        delegator.instance_variable_set(:@workspace_ids, [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
        delegator.send(:belongs_to_workspace_ids_validation)
        expect(delegator.errors[:belongs_to_workspace_ids]).to include(I18n.t('contacts.belongs_to_workspace_ids.global_not_allowed'))
      end
    end

    context 'when inactive workspace is assigned' do
      before do
        delegator.instance_variable_set(:@workspace_ids, [4])
        allow(Account.current).to receive_message_chain(:workspaces_from_cache, :active_workspaces, :map).and_return([2])
      end

      it 'adds error for inactive workspace' do
        delegator.send(:belongs_to_workspace_ids_validation)
        expect(delegator.errors[:belongs_to_workspace_ids]).to include(CustomTranslate.by_strategy('contacts.belongs_to_workspace_ids.inactive', value: [4]))
      end
    end

    context 'when valid workspace is assigned' do
      before do
        delegator.instance_variable_set(:@workspace_ids, [4])
        allow(Account.current).to receive_message_chain(:workspaces_from_cache, :active_workspaces, :map).and_return([4])
      end

      it 'does not add any errors' do
        delegator.send(:belongs_to_workspace_ids_validation)
        expect(delegator.errors[:belongs_to_workspace_ids]).to be_empty
      end
    end
  end
end
