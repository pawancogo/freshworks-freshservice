# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DataVersion::Account do

  context '#set' do

    let(:account_id) { rand(10**5) }
    let(:account_key) { DataVersion::Account.key(account_id) }
    let(:entity_key_const) { DataVersion::Account.const_get(:ENTITY_KEY) }

    it 'should update version for valid entity (single module)' do
      entity_key = entity_key_const.values.select { |v| v.is_a?(String) }.sample
      entity = entity_key_const.key(entity_key)
      old_version = $redis_others.hget(account_key, entity_key).to_i
      DataVersion::Account.set(account_id: account_id, entity: entity)
      new_version = $redis_others.hget(account_key, entity_key).to_i
      expect(new_version).to be > old_version
    end

    it 'should update version for valid entity (multi module)' do
      entity_key = entity_key_const.values.select { |v| v.is_a?(Array) }.sample
      entity = entity_key_const.key(entity_key)
      first_module_old_version = $redis_others.hget(account_key, entity_key.first).to_i
      last_module_old_version = $redis_others.hget(account_key, entity_key.last).to_i
      DataVersion::Account.set(account_id: account_id, entity: entity)
      first_module_new_version = $redis_others.hget(account_key, entity_key.first).to_i
      last_module_new_version = $redis_others.hget(account_key, entity_key.last).to_i
      expect(first_module_new_version).to be > first_module_old_version
      expect(last_module_new_version).to be > last_module_old_version
    end

    it 'should not update version for invalid entity' do
      old_version = DataVersion::Account.get(account_id)
      expect { DataVersion::Account.set(account_id: account_id, entity: Faker::Lorem.characters(number: 10)) }.to raise_error
      new_version = DataVersion::Account.get(account_id)
      expect(new_version).to eq(old_version)
    end

    it 'should update version for ticket, problem and change fields when department search feature is enabled' do
      Account.current.features.department_search.create
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      old_ticket_version = redis_hash['TF']
      old_problem_version = redis_hash['PF']
      old_change_version = redis_hash['CF']
      old_release_version = redis_hash['RF']
      Account.current.features.department_search.destroy
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      expect(redis_hash['TF']).to be > old_ticket_version
      expect(redis_hash['PF']).to be > old_problem_version
      expect(redis_hash['CF']).to be > old_change_version
      expect(redis_hash['RF']).to be > old_release_version
    end

    it 'should update version for ticket, problem and change fields when department search feature is disabled' do
      Account.current.features.department_search.destroy
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      old_ticket_version = redis_hash['TF']
      old_problem_version = redis_hash['PF']
      old_change_version = redis_hash['CF']
      old_release_version = redis_hash['RF']
      Account.current.features.department_search.create
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      expect(redis_hash['TF']).to be > old_ticket_version
      expect(redis_hash['PF']).to be > old_problem_version
      expect(redis_hash['CF']).to be > old_change_version
      expect(redis_hash['RF']).to be > old_release_version
    ensure
      Account.current.features.department_search.destroy
    end

    it 'should update version for ticket, problem and change fields when msp plugin feature is enabled' do
      Account.current.features.msp_plugin.create
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      old_ticket_version = redis_hash['TF']
      old_problem_version = redis_hash['PF']
      old_change_version = redis_hash['CF']
      old_release_version = redis_hash['RF']
      Account.current.features.msp_plugin.destroy
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      expect(redis_hash['TF']).to be > old_ticket_version
      expect(redis_hash['PF']).to be > old_problem_version
      expect(redis_hash['CF']).to be > old_change_version
      expect(redis_hash['RF']).to be > old_release_version
    end

    it 'should update version for ticket, problem and change fields when msp plugin feature is disabled' do
      Account.current.features.msp_plugin.destroy
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      old_ticket_version = redis_hash['TF']
      old_problem_version = redis_hash['PF']
      old_change_version = redis_hash['CF']
      old_release_version = redis_hash['RF']
      Account.current.features.msp_plugin.create
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      expect(redis_hash['TF']).to be > old_ticket_version
      expect(redis_hash['PF']).to be > old_problem_version
      expect(redis_hash['CF']).to be > old_change_version
      expect(redis_hash['RF']).to be > old_release_version
    ensure
      Account.current.features.msp_plugin.destroy
    end

    it 'should update version for ticket, problem and change fields when shared_picklist_value is added/updated' do
      Account.current.category_picklist_values.create(value: "Test C1")
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      old_ticket_version = redis_hash['TF']
      old_problem_version = redis_hash['PF']
      old_change_version = redis_hash['CF']
      old_release_version = redis_hash['RF']
      Account.current.category_picklist_values.create(value: "Test C2")
      redis_hash = BaseRedis.get_full_hash(DataVersion::Account.key(Account.current.id))
      expect(redis_hash['TF']).to be > old_ticket_version
      expect(redis_hash['PF']).to be > old_problem_version
      expect(redis_hash['CF']).to be > old_change_version
      expect(redis_hash['RF']).to be > old_release_version
    end
  end

  context '#get' do
    let(:account_id) { rand(10**5) }
    let(:account_key) { DataVersion::Account.key(account_id) }

    it 'should generate digest with all entity versions' do
      DataVersion::Account.const_get(:ENTITY_KEY).keys.each { |entity| DataVersion::Account.set(account_id: account_id, entity: entity) }
      redis_version = BaseRedis.get_full_hash(account_key)

      expected_hash = Base64.strict_encode64("#{DataVersion::Account.const_get(:GLOBAL_VERSION)}/#{redis_version.to_json}")
      expect(DataVersion::Account.get(account_id)).to eq(expected_hash)
    end
  end

  context '#version_for' do
    let(:account_id) { rand(10**5) }
    let(:account_key) { DataVersion::Account.key(account_id) }
    let(:entity) { DataVersion::Account.const_get(:ENTITY_API_KEY).keys.sample }
    let(:entity_key) { DataVersion::Account.const_get(:ENTITY_API_KEY)[entity] }
    let(:global_version) { DataVersion::Account.const_get(:GLOBAL_VERSION) }

    it 'should raise ArgumentError for invalid entity' do
      expect { DataVersion::Account.version_for(account_id: account_id, entity: Faker::Lorem.word) }.to raise_error(ArgumentError, /Invalid ENTITY_API_KEY/)
    end

    it 'should return version for valid entity' do
      version = DataVersion::Account.version_for(account_id: account_id, entity: entity)
      expect(version).to eq(BaseRedis.get_value_from_hash_key(account_key, entity_key))
    end
  end

  context '#etag' do
    let(:account_id) { rand(10**5) }
    let(:account_key) { DataVersion::Account.key(account_id) }
    let(:entity) { DataVersion::Account.const_get(:ENTITY_API_KEY).keys.sample }
    let(:entity_key) { DataVersion::Account.const_get(:ENTITY_API_KEY)[entity] }
    let(:global_version) { DataVersion::Account.const_get(:GLOBAL_VERSION) }

    it 'should raise ArgumentError for invalid entity' do
      expect { DataVersion::Account.etag_for(account_id: account_id, entity: Faker::Lorem.word) }.to raise_error(ArgumentError, /Invalid ENTITY_API_KEY/)
    end

    it 'should return etag for valid entity' do
      etag = DataVersion::Account.etag_for(account_id: account_id, entity: entity)
      expect(etag).to eq("W/#{Digest::SHA2.hexdigest("#{global_version}/#{I18n.locale}/#{BaseRedis.get_value_from_hash_key(account_key, entity_key)}")}")
    end
  end
end
