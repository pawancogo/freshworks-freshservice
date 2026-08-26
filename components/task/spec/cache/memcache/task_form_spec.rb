# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Cache::Memcache::TaskForm do
  let(:dummy_class) { Class.new { include Cache::Memcache::TaskForm } }
  let(:instance) { dummy_class.new }
  let(:task_id) { 123 }
  let(:key) { 'v1/TASK_FORM_FIELDS:123' }
  before_all do
    current_account.agents.first.user.make_current
  end

  before do
    allow(instance).to receive(:task_id).and_return(task_id)
    allow(instance).to receive(:task).and_return(double(display_id: 123))
    allow(instance).to receive(:service_form_id).and_return(456)
    allow(current_account).to receive(:organisation).and_return(double(id: 1, domain: 'test.com'))
  end

  describe '#fetch_task_form_fields' do
    # it 'fetches the task form fields from cache' do
    #   expect(::Journeys::ApiHelper).to receive(:fetch_data).with(:task_form_fields, { task_id: 123 }).and_return({ field1: 'value1' })
    #   expect(MemcacheKeys).to receive(:cache)
    #   allow(MemcacheKeys).to receive(:fetch).and_call_original
    #   instance.fetch_task_form_fields
    # end

    it 'logs an error and returns nil if an exception occurs' do
      # allow(MemcacheKeys).to receive(:fetch).and_yield
      expect(::Journeys::ApiHelper).to receive(:fetch_data).and_raise(StandardError, 'test error')
      expect(Rails.logger).to receive(:error).with(/Error while fetching task form fields/)
      instance.fetch_task_form_fields
    end

    it 'returns an empty hash if no service form ID is not present' do
      allow(instance).to receive(:service_form_id).and_return(nil)
      expect(instance.fetch_task_form_fields).to eq({})
    end

    it 'returns an empty hash if no form is found in cache' do
      # allow(MemcacheKeys).to receive(:get_from_cache).and_return(nil)
      expect(::Journeys::ApiHelper).to receive(:fetch_data).and_return(nil)
      expect(instance.fetch_task_form_fields).to eq({})
    end

    it 'if fetch_data returns nil, it should not cache the result' do
      allow(::Journeys::ApiHelper).to receive(:fetch_data).and_return(nil)
      expect(MemcacheKeys).not_to receive(:cache)
      expect(instance.fetch_task_form_fields).to eq({})
    end
    # it 'returns the cached form if it is already present' do
    #   cached_form = { field1: 'cached_value' }
    #   allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(cached_form)
    #   expect(::Journeys::ApiHelper).not_to receive(:fetch_data)
    #   expect(instance.fetch_task_form_fields).to eq(cached_form)
    # end
    it 'returns an empty hash if the form is not present in cache' do
      # allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(nil)
      expect(::Journeys::ApiHelper).to receive(:fetch_data).and_return(nil)
      expect(instance.fetch_task_form_fields).to eq({})
    end
  end

  describe '#clear_task_form_fields' do
    it 'deletes the task form fields from cache' do
      expect(MemcacheKeys).to receive(:delete_from_cache).with(key)
      instance.clear_task_form_fields
    end
  end

  describe '#key' do
    it 'generates the correct cache key' do
      expect(instance.send(:key)).to eq(key)
    end
  end
end
