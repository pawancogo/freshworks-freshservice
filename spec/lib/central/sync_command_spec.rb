# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Central::SyncCommand do

  context 'common properties' do

    it 'should expect account_id model and meta keys' do
      obj = Central::SyncCommand.new({})
      expect(obj.valid?).to be_falsey
      expect(obj.errors).to be_of_kind(:account_id, :blank)
      expect(obj.errors).to be_of_kind(:model, :blank)
      expect(obj.errors).to be_of_kind(:model, :inclusion)
      expect(obj.errors).to be_of_kind(:meta, :blank)
    end
  end

  context 'ticket_sync' do
    it 'should not execute validate_status' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'ticket', id: [1] })
      expect(obj.valid?).to be_truthy
      expect(obj).not_to receive(:validate_status)
    end
  end

  context 'article_sync' do

    it 'should expect atleast once filter keys' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'article' })
      expect(obj.valid?).to be_falsey
      expect(obj.errors.messages[:base].first).to eq("one of [created_at, updated_at, id, status] should be present")
    end

    it 'should expect valid status' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'article', status: Faker::Lorem.word })
      expect(obj.valid?).to be_falsey
      expect(obj.errors.messages[:status].first).to eq("should be a valid status")
    end

    it 'should expect valid status type' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'article', status: [Faker::Lorem.word] })
      expect(obj.valid?).to be_falsey
      expect(obj.errors.messages[:status].first).to eq("should be a string")
    end

    it 'should accept valid status' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'article', status: 'published' })
      expect(obj.valid?).to be_truthy

      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'article', status: 'draft' })
      expect(obj.valid?).to be_truthy
    end

    it 'should accept id' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'article', id: [1, 2, 3] })
      expect(obj.valid?).to be_truthy
    end

    it 'should accept created_at' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'article', created_at: { start: (Time.now.utc - 23.hours).to_s, end: Time.now.utc.to_s } })
      expect(obj.valid?).to be_truthy
    end

    it 'should accept updated_at' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'article', updated_at: { start: (Time.now.utc - 23.hours).to_s, end: Time.now.utc.to_s } })
      expect(obj.valid?).to be_truthy
    end
  end

  context 'catalog_item_sync' do

    it 'should expect atleast once filter keys' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item' })
      expect(obj.valid?).to be_falsey
      expect(obj.errors.messages[:base].first).to eq("one of [created_at, updated_at, display_id, id, status] should be present")
    end

    it 'should expect valid status' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item', status: Faker::Lorem.word })
      expect(obj.valid?).to be_falsey
      expect(obj.errors.messages[:status].first).to eq("should be a valid status")
    end

    it 'should expect valid status type' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item', status: [Faker::Lorem.word] })
      expect(obj.valid?).to be_falsey
      expect(obj.errors.messages[:status].first).to eq("should be a string")
    end

    it 'should accept valid status' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item', status: 'published' })
      expect(obj.valid?).to be_truthy

      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item', status: 'draft' })
      expect(obj.valid?).to be_truthy
    end

    it 'should accept id' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item', id: [1, 2, 3] })
      expect(obj.valid?).to be_truthy
    end

    it 'should accept display_id' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item', display_id: [1, 2, 3] })
      expect(obj.valid?).to be_truthy
    end

    it 'should accept created_at' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item', created_at: { start: (Time.now.utc - 23.hours).to_s, end: Time.now.utc.to_s } })
      expect(obj.valid?).to be_truthy
    end

    it 'should accept updated_at' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item', updated_at: { start: (Time.now.utc - 23.hours).to_s, end: Time.now.utc.to_s } })
      expect(obj.valid?).to be_truthy
    end
  end

  context 'catalog_item_form_field_sync' do
    it 'should accept valid catalog_item_id' do
      obj = Central::SyncCommand.new({ meta: 'analytics', account_id: 1, model: 'catalog_item_form_field', catalog_item_id: [1, 2, 3] })
      expect(obj.valid?).to be_truthy
    end
  end
end
