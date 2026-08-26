# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::RequesterGroupMapping, type: :model do
  include UsersHelper
  include Itil::RequesterGroupHelper

  describe '#clear_requester_group_members_count_cache' do
    it 'clears current and previous requester group cache when group_id changed' do
      requester_group1 = add_manual_requester_group(@account, name_prefix: 'rg_map1_')
      requester_group2 = add_manual_requester_group(@account, name_prefix: 'rg_map2_')
      requester = add_new_user(@account, deleted: true)
      mapping = Itil::RequesterGroupMapping.create!(
        account_id: @account.id,
        group_id: requester_group1.id,
        requester_id: requester.id
      )
      mapping.update!(group_id: requester_group2.id)

      expect(requester_group2).to receive(:clear_members_count_cache)
      expect(requester_group1).to receive(:clear_members_count_cache)
      allow(mapping).to receive(:requester_group).and_return(requester_group2)
      allow(mapping).to receive(:saved_change_to_group_id?).and_return(true)
      allow(mapping).to receive(:saved_change_to_group_id).and_return([requester_group1.id, requester_group2.id])
      allow(Itil::RequesterGroup).to receive(:find_by).with(id: requester_group1.id, account_id: @account.id).and_return(requester_group1)

      mapping.send(:clear_requester_group_members_count_cache)
    end

    it 'clears only current requester group cache when group_id did not change' do
      requester_group = add_manual_requester_group(@account, name_prefix: 'rg_map3_')
      requester = add_new_user(@account, deleted: true)
      mapping = Itil::RequesterGroupMapping.create!(
        account_id: @account.id,
        group_id: requester_group.id,
        requester_id: requester.id
      )

      expect(requester_group).to receive(:clear_members_count_cache)
      expect(Itil::RequesterGroup).not_to receive(:find_by)
      allow(mapping).to receive(:requester_group).and_return(requester_group)
      allow(mapping).to receive(:saved_change_to_group_id?).and_return(false)

      mapping.send(:clear_requester_group_members_count_cache)
    end

    it 'skips cache clearing on update when group_id did not change' do
      requester_group = add_manual_requester_group(@account, name_prefix: 'rg_map_update_')
      requester = add_new_user(@account, deleted: true)
      mapping = Itil::RequesterGroupMapping.create!(
        account_id: @account.id,
        group_id: requester_group.id,
        requester_id: requester.id
      )

      allow(mapping).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
      allow(mapping).to receive(:saved_change_to_group_id?).and_return(false)
      expect(requester_group).not_to receive(:clear_members_count_cache)
      expect(Itil::RequesterGroup).not_to receive(:find_by)

      mapping.send(:clear_requester_group_members_count_cache)
    end

    it 'skips cache clearing when requester_group is nil' do
      requester_group = add_manual_requester_group(@account, name_prefix: 'rg_nil_')
      requester = add_new_user(@account, deleted: true)
      mapping = Itil::RequesterGroupMapping.create!(
        account_id: @account.id,
        group_id: requester_group.id,
        requester_id: requester.id
      )

      allow(mapping).to receive(:requester_group).and_return(nil)
      allow(mapping).to receive(:saved_change_to_group_id?).and_return(false)

      expect { mapping.send(:clear_requester_group_members_count_cache) }.not_to raise_error
    end

    it 'skips old requester group cache lookup when old_group_id is nil' do
      requester_group = add_manual_requester_group(@account, name_prefix: 'rg_nil2_')
      requester = add_new_user(@account, deleted: true)
      mapping = Itil::RequesterGroupMapping.create!(
        account_id: @account.id,
        group_id: requester_group.id,
        requester_id: requester.id
      )

      allow(mapping).to receive(:requester_group).and_return(requester_group)
      allow(mapping).to receive(:saved_change_to_group_id?).and_return(true)
      allow(mapping).to receive(:saved_change_to_group_id).and_return([nil, requester_group.id])
      expect(requester_group).to receive(:clear_members_count_cache)
      expect(Itil::RequesterGroup).not_to receive(:find_by)

      mapping.send(:clear_requester_group_members_count_cache)
    end

    it 'skips old requester group cache clearing when old group no longer exists' do
      requester_group = add_manual_requester_group(@account, name_prefix: 'rg_del_')
      requester = add_new_user(@account, deleted: true)
      mapping = Itil::RequesterGroupMapping.create!(
        account_id: @account.id,
        group_id: requester_group.id,
        requester_id: requester.id
      )

      allow(mapping).to receive(:requester_group).and_return(requester_group)
      allow(mapping).to receive(:saved_change_to_group_id?).and_return(true)
      allow(mapping).to receive(:saved_change_to_group_id).and_return([999, requester_group.id])
      allow(mapping).to receive(:account_id).and_return(@account.id)
      allow(Itil::RequesterGroup).to receive(:find_by).with(id: 999, account_id: @account.id).and_return(nil)
      expect(requester_group).to receive(:clear_members_count_cache)

      mapping.send(:clear_requester_group_members_count_cache)
    end
  end
end
