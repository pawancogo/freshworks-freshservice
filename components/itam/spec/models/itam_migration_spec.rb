# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe ItamMigration, type: :model do
  include ActiveSupport::Testing::TimeHelpers
  let(:batch_id) { SecureRandom.uuid }
  let(:base_attrs) do
    {
      batch_id:       batch_id,
      account_id:     @account.id,
      migration_type: :migrate,
      status:         :pending,
      created_at:     Time.current,
      updated_at:     Time.current
    }
  end

  def insert_migration(extra = {})
    ItamMigration.create!(base_attrs.merge(extra))
  end

  describe 'constants' do
    it 'maps statuses to distinct integers' do
      expect(described_class::MIGRATION_STATUSES.keys).to contain_exactly(
        :pending, :queued, :running, :success, :failed, :skipped
      )
    end

    it 'inverts statuses for lookup by id' do
      expect(described_class::MIGRATION_STATUSES_BY_ID[0]).to eq(:pending)
    end

    it 'maps migration types' do
      expect(described_class::MIGRATION_TYPES).to eq(migrate: 0, rollback: 1)
    end
  end

  describe 'validations' do
    it 'requires account_id' do
      record = described_class.new(base_attrs.merge(account_id: nil))
      expect(record).not_to be_valid
      expect(record.errors[:account_id]).to be_present
    end

    it 'requires migration_type' do
      record = described_class.new(base_attrs.except(:migration_type))
      record.migration_type = nil
      expect(record).not_to be_valid
    end
  end

  describe 'scopes' do
    before do
      insert_migration(batch_id: batch_id)
      insert_migration(batch_id: SecureRandom.uuid, account_id: @account.id)
    end

    it 'filters by batch_id' do
      expect(described_class.for_batch(batch_id).count).to eq(1)
    end

    it 'filters by account_id' do
      expect(described_class.by_account(@account.id).count).to be >= 2
    end
  end

  describe '#mark_running!' do
    it 'sets running and started_at' do
      travel_to(Time.zone.parse('2026-05-10 12:00:00')) do
        m = insert_migration
        m.mark_running!
        m.reload
        expect(m.status).to eq('running')
        expect(m.started_at).to eq(Time.zone.parse('2026-05-10 12:00:00'))
        expect(m.snapshot_before).to be_nil
      end
    end

    it 'persists snapshot_before from pre_state' do
      m = insert_migration
      m.mark_running!('plan_id' => 12)
      m.reload
      expect(m.snapshot_before).to eq('plan_id' => 12)
    end
  end

  describe '#mark_success!' do
    it 'sets success, completed_at, and snapshot_after' do
      travel_to(Time.zone.parse('2026-05-10 12:00:00')) do
        m = insert_migration
        m.mark_success!(foo: 'bar')
        m.reload
        expect(m.status).to eq('success')
        expect(m.completed_at).to eq(Time.zone.parse('2026-05-10 12:00:00'))
        expect(m.snapshot_after).to eq('foo' => 'bar')
      end
    end

    it 'leaves snapshot_after nil when post_state is omitted' do
      m = insert_migration
      m.mark_success!
      m.reload
      expect(m.status).to eq('success')
      expect(m.snapshot_after).to be_nil
    end
  end

  describe '#mark_failed!' do
    it 'stores error_class, message, and truncated backtrace' do
      travel_to(Time.zone.parse('2026-05-10 12:00:00')) do
        m = insert_migration
        err = RuntimeError.new('boom')
        err.set_backtrace((1..10).map { |i| "line#{i}" })
        m.mark_failed!(err)
        m.reload
        expect(m.status).to eq('failed')
        expect(m.started_at).to eq(Time.zone.parse('2026-05-10 12:00:00'))
        expect(m.completed_at).to eq(Time.zone.parse('2026-05-10 12:00:00'))
        expect(m.error_info['error_class']).to eq('RuntimeError')
        expect(m.error_info['message']).to eq('boom')
        expect(m.error_info['backtrace'].size).to eq(5)
        expect(m.snapshot_after).to be_nil
      end
    end

    it 'persists snapshot_after when post_state is given' do
      m = insert_migration
      m.mark_failed!(StandardError.new('x'), 'itam_enabled' => false)
      m.reload
      expect(m.snapshot_after).to eq('itam_enabled' => false)
    end

    it 'does not overwrite started_at when already set by mark_running!' do
      m = insert_migration
      travel_to(Time.zone.parse('2026-05-10 11:00:00')) do
        m.mark_running!
      end
      travel_to(Time.zone.parse('2026-05-10 12:00:00')) do
        m.mark_failed!(StandardError.new('late failure'))
        m.reload
        expect(m.started_at).to eq(Time.zone.parse('2026-05-10 11:00:00'))
        expect(m.completed_at).to eq(Time.zone.parse('2026-05-10 12:00:00'))
      end
    end
  end

  describe '#mark_skipped!' do
    it 'wraps a string reason in an array in error_info' do
      m = insert_migration
      m.mark_skipped!('not eligible')
      m.reload
      expect(m.status).to eq('skipped')
      expect(m.error_info['reasons']).to eq(['not eligible'])
    end

    it 'preserves array reasons' do
      m = insert_migration
      m.mark_skipped!(%w[a b])
      m.reload
      expect(m.error_info['reasons']).to eq(%w[a b])
    end
  end
end
