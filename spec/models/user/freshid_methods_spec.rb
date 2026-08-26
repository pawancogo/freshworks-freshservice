# frozen_string_literal: true

require 'spec_helper'

describe User, type: :model do
  describe '#create_freshid_v2_user' do
    let(:account) do
      double(
        'Account',
        id: 1,
        freshid_org_v2_enabled?: true,
        freshid_v2_silent_migration_in_progress?: false,
        organisation_domain: 'org.example.com',
        full_domain: 'example.freshservice.com',
        freshid_account_id: 99,
        freshid_phase3_enabled?: false,
        login_with_alias?: false,
        er_rbac_platform_integration?: true,
        mode: :itsm
      )
    end

    let(:user) do
      User.new(email: 'agent@example.com', name: 'Agent User').tap do |u|
        allow(u).to receive(:account).and_return(account)
        allow(u).to receive(:account_id).and_return(1)
        allow(u).to receive(:id).and_return(42)
        allow(u).to receive(:agent?).and_return(true)
        allow(u).to receive(:helpdesk_agent?).and_return(true)
        allow(u).to receive(:user_already_mapped_in_org?).and_return(false)
        allow(u).to receive(:freshid_attributes).and_return({})
        allow(u).to receive(:sync_profile_from_freshid).and_return(nil)
        allow(u).to receive(:freshid_org_v2_enabled_account?).and_return(true)
        allow(u).to receive(:freshid_v2_silent_migration_in_progress?).and_return(false)
        allow(u).to receive(:avatar_data).and_return(nil)
      end
    end

    let(:freshid_user) { double('Freshid::V2::Models::User') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(freshid_user).to receive(:id).and_return('fid-user-uuid')
      allow(freshid_user).to receive(:present?).and_return(true)
      allow(User).to receive(:freshid_v2_silent_migration_in_progress?).and_return(false)
      allow(::Freshid::V2::Models::User).to receive(:create).and_return(freshid_user)
    end

    it 'calls VersionManager.increment_if_successful when FreshID user is present' do
      expect(Users::Permissions::VersionManager).to receive(:increment_if_successful).with(freshid_user)
      user.create_freshid_v2_user('org.example.com', 'agent@example.com')
    end

    it 'does not call VersionManager.increment_if_successful when FreshID user is not present' do
      blank_fid = double('blank_freshid_user')
      allow(blank_fid).to receive(:present?).and_return(false)
      allow(blank_fid).to receive(:id).and_return(nil)
      allow(::Freshid::V2::Models::User).to receive(:create).and_return(blank_fid)

      expect(Users::Permissions::VersionManager).not_to receive(:increment_if_successful)
      user.create_freshid_v2_user('org.example.com', 'agent@example.com')
    end
  end

  describe '#freshid_attributes' do
    let(:account) do
      double(
        'Account',
        id: 1,
        login_with_alias?: true,
        freshid_org_v2_enabled?: false,
        freshid_v2_sso_migration?: false,
        full_domain: 'example.freshservice.com',
        mode: :itsm,
        account_additional_settings: double(
          'AccountAdditionalSettings',
          additional_settings: { alias_label: { 'Email_1' => '642610248254678774', 'Email_2' => '642610248395138285' } }
        )
      )
    end

    let(:user) do
      User.new(email: 'user@example.com', name: 'Test User').tap do |u|
        allow(u).to receive(:account).and_return(account)
        allow(u).to receive(:agent?).and_return(false)
        allow(u).to receive(:customer?).and_return(false)
        allow(u).to receive(:phone).and_return(nil)
        allow(u).to receive(:mobile).and_return(nil)
        allow(u).to receive(:job_title).and_return(nil)
        allow(u).to receive(:freshid_split_names).and_return(['Test', nil, 'User'])
        allow(u).to receive(:privilege?).and_return(false)
        allow(u).to receive(:freshid_v2_silent_migration_in_progress?).and_return(false)
        allow(u).to receive(:user_emails).and_return([])
        allow(u).to receive(:user_email_aliases).and_return([])
      end
    end

    it 'excludes alias entries with blank alias_value' do
      user.instance_variable_set(
        :@alias_payload,
        {
          alias: [
            { label_id: '642610248254678774', label_name: 'Email_1', alias_value: '' },
            { label_id: '642610248395138285', label_name: 'Email_2', alias_value: '' }
          ]
        }
      )

      expect(user.freshid_attributes).not_to have_key(:alias)
    end

    it 'includes only alias entries with present alias_value' do
      user.instance_variable_set(
        :@alias_payload,
        {
          alias: [
            { label_id: '642610248254678774', label_name: 'Email_1', alias_value: 'alias1@example.com' },
            { label_id: '642610248395138285', label_name: 'Email_2', alias_value: '' }
          ]
        }
      )

      expect(user.freshid_attributes[:alias]).to eq(
        [{ label_id: '642610248254678774', label_name: 'Email_1', alias_value: 'alias1@example.com' }]
      )
    end

    it 'builds alias params from user_email_aliases when alias payload is blank' do
      alias_entries = [
        { label_id: '642610248254678774', label_name: 'Email_1', alias_value: 'alias1@example.com' }
      ]

      expect(user).to receive(:user_email_aliases).and_return(alias_entries)

      expect(user.freshid_attributes[:alias]).to eq(alias_entries)
    end
  end

  describe '#sync_secondary_emails_from_freshid' do
    let(:account) { double('Account', id: 1, login_with_alias?: true) }
    let(:primary_email) { double('UserEmail', id: 1, primary_role?: true) }
    let(:user) do
      User.new(email: 'user@example.com', account_id: 1).tap do |u|
        allow(u).to receive(:account).and_return(account)
        allow(u).to receive(:agent?).and_return(false)
        allow(u).to receive(:primary_email).and_return(primary_email)
        allow(u).to receive(:user_emails).and_return([primary_email])
        allow(u).to receive(:assign_or_update_alias_emails)
      end
    end

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    it 'returns early when FreshID user alias is an empty array' do
      freshid_user = double('Freshid::V2::Models::User', alias: [])

      expect(user).not_to receive(:assign_or_update_alias_emails)
      user.sync_secondary_emails_from_freshid('user@example.com', false, freshid_user)
    end

    it 'returns early when FreshID user alias is nil' do
      freshid_user = double('Freshid::V2::Models::User', alias: nil)

      expect(user).not_to receive(:assign_or_update_alias_emails)
      user.sync_secondary_emails_from_freshid('user@example.com', false, freshid_user)
    end

    it 'does not raise when FreshID user alias contains only the primary email label' do
      freshid_user = double(
        'Freshid::V2::Models::User',
        alias: [{ label_name: 'email', label_id: '123', alias_value: 'user@example.com' }]
      )

      expect(user).not_to receive(:assign_or_update_alias_emails)
      expect do
        user.sync_secondary_emails_from_freshid('user@example.com', false, freshid_user)
      end.not_to raise_error
    end

    it 'syncs secondary emails from freshid alias response' do
      allow(user).to receive(:email).and_return('user@example.com')

      freshid_user = double(
        'Freshid::V2::Models::User',
        alias: [
          { label_name: 'email', label_id: '123', alias_value: 'user@example.com' },
          { label_name: 'Email_1', label_id: '456', alias_value: 'alias1@example.com' }
        ]
      )

      expect(user).to receive(:assign_or_update_alias_emails).with(
        [
          { 'email' => 'user@example.com', 'id' => 1, 'primary_role' => true, '_destroy' => false },
          { 'email' => 'alias1@example.com', 'primary_role' => false }
        ],
        true
      )

      user.sync_secondary_emails_from_freshid('user@example.com', true, freshid_user)
    end
  end
end
