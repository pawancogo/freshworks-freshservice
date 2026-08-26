# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Catalog::ItemsBulkUpdateWorker do
  include Catalog::ItemHelper
  include GroupHelper

  let(:category) { create_service_category }
  let(:published_item1) { create_service_item(category.id).tap { |item| item.update!(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) } }

  describe '#perform' do
    it 'update service items to draft status' do
      category = create_service_category
      item = create_service_item(category.id)
      item.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
      item.save!
      params = {params: {catalog_item: {visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]}}}
      Catalog::ItemsBulkUpdateWorker.new.perform(params)
      assert_equal @account.catalog_items.find_by(id: item.id).visibility, Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
      item.destroy
    end

    it 'handles safe navigation operator when group_visibilities is nil' do
      item = create_service_item(category.id)
      item.update!(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      params = { params: { catalog_item: {}, user_type: 'agent', append: 'true' } }
      expect do
        service = Catalog::ItemsBulkUpdateService.new(params: params[:params], items: [item])
        service.perform
      end.not_to raise_error
    end

    it 'appends errors when item update fails during bulk update' do
      item = create_service_item(category.id)
      item.update!(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      allow_any_instance_of(Catalog::Item).to receive(:update).and_return(false)
      allow_any_instance_of(Catalog::Item).to receive(:errors).and_return(double('errors', as_json: { 'name' => ['cannot be blank'] }, blank?: false))
      params = { params: { catalog_item: { visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft] } } }
      service = Catalog::ItemsBulkUpdateService.new(params: params[:params], items: [item])
      result = service.perform
      expect(result).to be_falsey
      expect(service.errors).not_to be_empty
      expect(service.errors[item.id]).to include(name: item.name, errors: { 'name' => ['cannot be blank'] })
    end

    it 'appends errors when append user update fails' do
      item = create_service_item(category.id)
      item.update!(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      allow_any_instance_of(Catalog::Item).to receive(:update).and_return(false)
      allow_any_instance_of(Catalog::Item).to receive(:errors).and_return(double('errors', as_json: { 'name' => ['cannot be blank'] }, blank?: false))
      params = { params: { catalog_item: { agent_group_visibilities: { group_id: [1] } }, user_type: 'agent', append: 'true' } }
      service = Catalog::ItemsBulkUpdateService.new(params: params[:params], items: [item])
      result = service.perform
      expect(result).to be_falsey
      expect(service.errors[item.id]).to include(name: item.name, errors: { 'name' => ['cannot be blank'] })
    end
  end
end
