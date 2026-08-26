# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Account, type: :model do
  # Build without :account factory — it sets shared_secret, which belongs to Portal, not Account.
  let(:account) do
    Account.new(name: 'Spec Account', full_domain: 'spec-freshid.freshdesk.com', time_zone: 'Chennai').tap do |a|
      a.plan = 4
      # domain= mutates the argument with downcase! — literal strings are frozen in this file.
      a.domain = +'spec'
    end
  end
  let(:organisation_arg) { double('FreshidOrg', id: 'fid-org-1', name: 'From FID', domain: 'fid.example.com') }
  let(:org_accounts_assoc) { double('OrgAccountsAssociation') }
  let(:org) do
    instance_double(
      Organisation,
      org_accounts: org_accounts_assoc,
      new_record?: false
    )
  end

  before do
    allow(Organisation).to receive(:find_or_create_from_freshid_org).and_return(org)
    allow(org_accounts_assoc).to receive(:<<)
    allow(org).to receive(:update)
    allow(org).to receive(:save).and_return(true)
  end

  describe '#set_freshid_v2_aloha_signup_params' do
    context 'when called with organisation id, name, domain, and Freshid account id' do
      it 'assigns Aloha signup instance variables on the account' do
        account.set_freshid_v2_aloha_signup_params('org-uid', 'Aloha Org', 'aloha.example.com', 'fid-acc-99')

        expect(account.instance_variable_get(:@signup_organisation_id)).to eq('org-uid')
        expect(account.instance_variable_get(:@signup_org_name)).to eq('Aloha Org')
        expect(account.instance_variable_get(:@signup_org_domain)).to eq('aloha.example.com')
        expect(account.instance_variable_get(:@signup_freshid_accountid)).to eq('fid-acc-99')
      end
    end
  end

  describe '#create_org_mapping_and_enable_freshid_v2' do
    subject(:map_and_enable) { account.create_org_mapping_and_enable_freshid_v2 }

    context 'when @account_creator has organisation and account' do
      let(:fid_account) { double('FreshidAccount', id: 'fid-from-creator') }
      let(:account_creator) do
        double('FreshidV2AccountCreator', organisation: organisation_arg, account: fid_account)
      end

      before do
        account.instance_variable_set(:@account_creator, account_creator)
      end

      context 'when create_freshid_v2_org_and_org_account_mapping returns a truthy value' do
        before do
          allow(account).to receive(:create_freshid_v2_org_and_org_account_mapping)
            .with(organisation_arg, 'fid-from-creator')
            .and_return(true)
        end

        it 'does not raise (unless condition is satisfied)' do
          expect { map_and_enable }.not_to raise_error
        end
      end

      context 'when create_freshid_v2_org_and_org_account_mapping returns false' do
        before do
          allow(account).to receive(:create_freshid_v2_org_and_org_account_mapping)
            .with(organisation_arg, 'fid-from-creator')
            .and_return(false)
        end

        it 'raises OrgCreateError (unless branch: mapping failed)' do
          expect { map_and_enable }.to raise_error(OrgCreateError)
        end
      end

      context 'when create_freshid_v2_org_and_org_account_mapping returns nil' do
        before do
          allow(account).to receive(:create_freshid_v2_org_and_org_account_mapping)
            .with(organisation_arg, 'fid-from-creator')
            .and_return(nil)
        end

        it 'raises OrgCreateError (unless branch: mapping returned nil)' do
          expect { map_and_enable }.to raise_error(OrgCreateError)
        end
      end
    end

    context 'when @account_creator is nil (safe navigation passes nil, nil)' do
      before do
        account.instance_variable_set(:@account_creator, nil)
      end

      context 'when create_freshid_v2_org_and_org_account_mapping returns a truthy value' do
        before do
          allow(account).to receive(:create_freshid_v2_org_and_org_account_mapping)
            .with(nil, nil)
            .and_return(true)
        end

        it 'does not raise OrgCreateError' do
          expect { map_and_enable }.not_to raise_error
        end
      end

      context 'when create_freshid_v2_org_and_org_account_mapping returns false' do
        before do
          allow(account).to receive(:create_freshid_v2_org_and_org_account_mapping)
            .with(nil, nil)
            .and_return(false)
        end

        it 'raises OrgCreateError' do
          expect { map_and_enable }.to raise_error(OrgCreateError)
        end
      end

      context 'when create_freshid_v2_org_and_org_account_mapping returns nil' do
        before do
          allow(account).to receive(:create_freshid_v2_org_and_org_account_mapping)
            .with(nil, nil)
            .and_return(nil)
        end

        it 'raises OrgCreateError' do
          expect { map_and_enable }.to raise_error(OrgCreateError)
        end
      end
    end

    context 'when account_creator has no account (safe navigation yields nil freshid_account_id)' do
      let(:account_creator) do
        double('FreshidV2AccountCreator', organisation: organisation_arg, account: nil)
      end

      before do
        account.instance_variable_set(:@account_creator, account_creator)
      end

      context 'when create_freshid_v2_org_and_org_account_mapping returns a truthy value' do
        before do
          allow(account).to receive(:create_freshid_v2_org_and_org_account_mapping)
            .with(organisation_arg, nil)
            .and_return(true)
        end

        it 'does not raise OrgCreateError' do
          expect { map_and_enable }.not_to raise_error
        end
      end

      context 'when create_freshid_v2_org_and_org_account_mapping returns false' do
        before do
          allow(account).to receive(:create_freshid_v2_org_and_org_account_mapping)
            .with(organisation_arg, nil)
            .and_return(false)
        end

        it 'raises OrgCreateError' do
          expect { map_and_enable }.to raise_error(OrgCreateError)
        end
      end

      context 'when create_freshid_v2_org_and_org_account_mapping returns nil' do
        before do
          allow(account).to receive(:create_freshid_v2_org_and_org_account_mapping)
            .with(organisation_arg, nil)
            .and_return(nil)
        end

        it 'raises OrgCreateError' do
          expect { map_and_enable }.to raise_error(OrgCreateError)
        end
      end
    end
  end

  describe '#create_freshid_v2_org_and_org_account_mapping' do
    subject(:map_org) { account.create_freshid_v2_org_and_org_account_mapping(organisation_arg, freshid_account_id) }

    let(:freshid_account_id) { 'param-fid-1' }

    it 'finds or creates org from the given Freshid organisation and appends org account mapping' do
      expect(Organisation).to receive(:find_or_create_from_freshid_org).with(organisation_arg)
      expect(org_accounts_assoc).to receive(:<<) do |org_account|
        expect(org_account).to be_a(OrgAccount)
        expect(org_account.account_id).to eq(account.id)
        expect(org_account.freshid_account_id).to eq(freshid_account_id)
      end

      expect(map_org).to be true
    end

    context 'when Aloha signup params are present on the account' do
      before do
        account.set_freshid_v2_aloha_signup_params('aloha-org-id', 'Aloha Name', 'aloha.domain.com', 'aloha-fid-acc')
      end

      let(:freshid_account_id) { nil }

      it 'uses OpenStruct org built from signup params instead of the passed organisation' do
        expect(Organisation).to receive(:find_or_create_from_freshid_org) do |passed|
          expect(passed).to be_a(OpenStruct)
          expect(passed.id).to eq('aloha-org-id')
          expect(passed.name).to eq('Aloha Name')
          expect(passed.domain).to eq('aloha.domain.com')
          org
        end

        expect(org_accounts_assoc).to receive(:<<) do |org_account|
          expect(org_account.freshid_account_id).to eq('aloha-fid-acc')
        end

        account.create_freshid_v2_org_and_org_account_mapping(organisation_arg, freshid_account_id)
      end

      context 'when multi_account_msp_signup is enabled and the Freshid v2 multi-acc MSP signup redis key exists' do
        before do
          allow(account).to receive(:multi_account_msp_signup?).and_return(true)
          allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::MULTI_ACC_MSP_FRESHID_V2_SIGNUP_ENABLED).and_return(true)
        end

        it 'marks the resolved organisation as MSP org after Aloha OpenStruct mapping' do
          expect(org).to receive(:update).with(msp_org: true)

          account.create_freshid_v2_org_and_org_account_mapping(organisation_arg, freshid_account_id)
        end
      end

      context 'when the organisation returned from mapping is new' do
        let(:org) do
          instance_double(
            Organisation,
            org_accounts: org_accounts_assoc,
            new_record?: true
          )
        end

        it 'persists the organisation via save' do
          expect(org).to receive(:save)

          expect(account.create_freshid_v2_org_and_org_account_mapping(organisation_arg, freshid_account_id)).to be true
        end
      end
    end

    context 'when multi_account_msp_signup is enabled and the Freshid v2 multi-acc MSP signup redis key exists' do
      before do
        allow(account).to receive(:multi_account_msp_signup?).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::MULTI_ACC_MSP_FRESHID_V2_SIGNUP_ENABLED).and_return(true)
      end

      it 'marks the organisation as MSP org' do
        expect(org).to receive(:update).with(msp_org: true)

        map_org
      end
    end

    context 'when multi_account_msp_signup is enabled but the redis key is absent' do
      before do
        allow(account).to receive(:multi_account_msp_signup?).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::MULTI_ACC_MSP_FRESHID_V2_SIGNUP_ENABLED).and_return(false)
      end

      it 'does not update msp_org on the organisation' do
        expect(org).not_to receive(:update)

        map_org
      end
    end

    context 'when the organisation is new' do
      let(:org) do
        instance_double(
          Organisation,
          org_accounts: org_accounts_assoc,
          new_record?: true
        )
      end

      it 'persists the organisation' do
        expect(org).to receive(:save)

        expect(map_org).to be true
      end
    end

    context 'when freshid_account_id argument is nil and signup freshid account id is unset' do
      let(:freshid_account_id) { nil }

      it 'creates org account mapping with nil freshid_account_id' do
        expect(org_accounts_assoc).to receive(:<<) do |org_account|
          expect(org_account.freshid_account_id).to be_nil
        end

        map_org
      end
    end
  end

  describe 'Freshid.methods_configured_for_grpc_retry' do
    let(:portal_mapping_methods) do
      %i[update_user_portals create_user_portal_mapping_batch update_user_portal_mapping_batch]
    end

    subject(:grpc_retry_methods) { Freshid.methods_configured_for_grpc_retry }

    it 'includes all portal-mapping methods required for multi-portal user sync' do
      expect(grpc_retry_methods).to include(*portal_mapping_methods)
    end

    %i[update_user_portals create_user_portal_mapping_batch update_user_portal_mapping_batch].each do |method_name|
      it "includes :#{method_name}" do
        expect(grpc_retry_methods).to include(method_name)
      end
    end
  end
end
