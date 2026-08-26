# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Users::PortalAccessHandler, type: :unit do
  subject(:portal_access) { portal_access_class.new }

  let(:portal_access_class) do
    Class.new do
      include Users::PortalAccessHandler
    end
  end

  let(:user) { FactoryBot.create(:user) }

  before do
    Account.first.make_current
    allow(Sharding).to receive(:run_on_primary).and_yield
  end

  describe '#add_portal_to_user_mapping' do
    context 'when user_portal_mapping is nil (insert case)' do
      it 'creates a new mapping with the given portal' do
        expect do
          portal_access.add_portal_to_user_mapping(
            user: user,
            user_portal_mapping: nil,
            portal_id: '10'
          )
        end.to change(UserPortalMapping, :count).by(1)

        mapping = UserPortalMapping.find_by(user_id: user.id)
        expect(mapping.portal_ids).to eq([10])
        expect(mapping.portal_versions).to eq({ '10' => user.updated_at.to_i })
      end

      it 'refreshes the user association and DB are in sync' do
        user.user_portal_mapping # load association cache

        portal_access.add_portal_to_user_mapping(
          user: user,
          user_portal_mapping: nil,
          portal_id: '10'
        )

        db_mapping = UserPortalMapping.find_by(user_id: user.id)
        cached_mapping = user.user_portal_mapping

        expect(cached_mapping).to be_present
        expect(cached_mapping.portal_ids).to eq(db_mapping.portal_ids)
        expect(cached_mapping.portal_versions).to eq(db_mapping.portal_versions)
      end
    end

    context 'when user_portal_mapping exists (update case)' do
      it 'appends portal id and version to existing mapping' do
        mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10],
          portal_versions: { '10' => 1000 }
        )

        portal_access.add_portal_to_user_mapping(
          user: user,
          user_portal_mapping: mapping,
          portal_id: '30'
        )

        mapping.reload
        expect(mapping.portal_ids).to contain_exactly(10, 30)
        expect(mapping.portal_versions).to include('30' => user.updated_at.to_i)
        expect(mapping.portal_versions['10']).to eq(1000)
      end

      it 'refreshes the user association and DB are in sync after update' do
        mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10],
          portal_versions: { '10' => 1000 }
        )
        user.association(:user_portal_mapping).target = mapping

        portal_access.add_portal_to_user_mapping(
          user: user,
          user_portal_mapping: mapping,
          portal_id: '30'
        )

        db_mapping = UserPortalMapping.find_by(user_id: user.id)
        cached_mapping = user.user_portal_mapping

        expect(cached_mapping.portal_ids).to contain_exactly(10, 30)
        expect(cached_mapping.portal_ids).to eq(db_mapping.portal_ids)
        expect(cached_mapping.portal_versions).to eq(db_mapping.portal_versions)
      end
    end
  end

  describe '#remove_portal_from_user_mapping' do
    context 'when removing the last portal (delete case)' do
      it 'destroys the mapping' do
        mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10],
          portal_versions: { '10' => 11 }
        )

        expect do
          portal_access.remove_portal_from_user_mapping(
            user: user,
            user_portal_mapping: mapping,
            portal_id: 10
          )
        end.to change(UserPortalMapping, :count).by(-1)
      end

      it 'sets user association to nil and DB record is deleted' do
        mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10],
          portal_versions: { '10' => 11 }
        )
        user.association(:user_portal_mapping).target = mapping

        portal_access.remove_portal_from_user_mapping(
          user: user,
          user_portal_mapping: mapping,
          portal_id: 10
        )

        expect(user.user_portal_mapping).to be_nil
        expect(UserPortalMapping.find_by(user_id: user.id)).to be_nil
      end
    end

    context 'when other portals remain (update case)' do
      it 'removes portal id and its version, keeps the rest' do
        mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10, 20, 30],
          portal_versions: { '10' => 11, '20' => 22, '30' => 33 }
        )

        portal_access.remove_portal_from_user_mapping(
          user: user,
          user_portal_mapping: mapping,
          portal_id: 20
        )

        mapping.reload
        expect(mapping.portal_ids).to contain_exactly(10, 30)
        expect(mapping.portal_versions).to eq({ '10' => 11, '30' => 33 })
      end

      it 'refreshes the user association and DB are in sync after update' do
        mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10, 20, 30],
          portal_versions: { '10' => 11, '20' => 22, '30' => 33 }
        )
        user.association(:user_portal_mapping).target = mapping

        portal_access.remove_portal_from_user_mapping(
          user: user,
          user_portal_mapping: mapping,
          portal_id: 20
        )

        db_mapping = UserPortalMapping.find_by(user_id: user.id)
        cached_mapping = user.user_portal_mapping

        expect(cached_mapping.portal_ids).to contain_exactly(10, 30)
        expect(cached_mapping.portal_ids).to eq(db_mapping.portal_ids)
        expect(cached_mapping.portal_versions).to eq(db_mapping.portal_versions)
      end
    end
  end

  describe 'optimistic lock retries' do
    context 'lock fails on insert add (case #5: RecordNotUnique race)' do
      it 'falls back to find_mapping_from_primary and updates the existing mapping' do
        existing_mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10],
          portal_versions: { '10' => 100 }
        )

        allow(UserPortalMapping).to receive(:create!).and_raise(
          ActiveRecord::RecordNotUnique.new('Duplicate entry')
        )

        expect do
          portal_access.add_portal_to_user_mapping(
            user: user,
            user_portal_mapping: nil,
            portal_id: 20
          )
        end.not_to change(UserPortalMapping, :count)

        existing_mapping.reload
        expect(existing_mapping.portal_ids).to contain_exactly(10, 20)
        expect(existing_mapping.portal_versions).to include('20' => user.updated_at.to_i)
      end
    end

    context 'lock fails on update add (case #6: stale updated_at)' do
      it 'retries via find_mapping_from_primary and appends the portal' do
        mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10],
          portal_versions: { '10' => 100 }
        )

        UserPortalMapping.where(id: mapping.id).update_all(updated_at: mapping.updated_at + 60)

        portal_access.add_portal_to_user_mapping(
          user: user,
          user_portal_mapping: mapping,
          portal_id: 30
        )

        mapping.reload
        expect(mapping.portal_ids).to contain_exactly(10, 30)
        expect(mapping.portal_versions).to include('30' => user.updated_at.to_i)
      end
    end

    context 'lock fails on delete remove (case #7: stale updated_at)' do
      it 'retries via find_mapping_from_primary and destroys the mapping' do
        mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10],
          portal_versions: { '10' => 11 }
        )

        UserPortalMapping.where(id: mapping.id).update_all(updated_at: mapping.updated_at + 60)

        expect do
          portal_access.remove_portal_from_user_mapping(
            user: user,
            user_portal_mapping: mapping,
            portal_id: 10
          )
        end.to change(UserPortalMapping, :count).by(-1)
      end
    end

    context 'lock fails on update remove (case #8: stale updated_at)' do
      it 'retries via find_mapping_from_primary and removes the portal' do
        mapping = UserPortalMapping.create!(
          account_id: user.account_id,
          user_id: user.id,
          portal_ids: [10, 20, 30],
          portal_versions: { '10' => 11, '20' => 22, '30' => 33 }
        )

        UserPortalMapping.where(id: mapping.id).update_all(updated_at: mapping.updated_at + 60)

        portal_access.remove_portal_from_user_mapping(
          user: user,
          user_portal_mapping: mapping,
          portal_id: 20
        )

        mapping.reload
        expect(mapping.portal_ids).to contain_exactly(10, 30)
        expect(mapping.portal_versions).to eq({ '10' => 11, '30' => 33 })
      end
    end
  end
end
