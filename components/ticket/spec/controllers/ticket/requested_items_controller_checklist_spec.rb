# frozen_string_literal: true
require 'spec_helper'
require_relative '../../spec_helper'

module Ticket
  RSpec.describe RequestedItemsController, 'checklist validation', type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::RequestedItemsTestHelper)
    include(::Cmdb::CmdbTestHelper)
    include ::Catalog::ItemHelper

    before do
      setup
      @account.ticket_fields.all_custom_fields.destroy_all
      @category = create_service_category
      @item = create_service_item(@category.id)
      @ticket_id = create_service_request(item_id: @item.id)
      @ticket = get_ticket(@ticket_id)
      @req_item = @ticket.requested_catalog_items.first
      stub_public_api
    end

    def wrap_cname(params = {})
      { requested_item: params }
    end

    it('update_stage to fulfilled returns 400 when checklist is incomplete') do
      stub_private_api
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.first
      allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(false)
      params = { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:fulfilled] }
      patch(:update_stage, construct_params({ ticket_id: @ticket_id, id: requested_item.id }, params))
      assert_response(400)
      errors = JSON.parse(response.body)['errors'].first
      expect(errors['field']).to eql('stage')
      stub_public_api
    end

    it('update_stage to fulfilled succeeds when checklist is completed') do
      stub_private_api
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.first
      allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(true)
      params = { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:fulfilled] }
      patch(:update_stage, construct_params({ ticket_id: @ticket_id, id: requested_item.id }, params))
      assert_response(200)
      stub_public_api
    end

    it('update_stage to non-fulfilled stage skips checklist validation') do
      stub_private_api
      sr = get_ticket(@ticket_id)
      requested_item = sr.requested_catalog_items.first
      expect_any_instance_of(Catalog::RequestedItem).not_to receive(:checklist_completed?)
      params = { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered] }
      patch(:update_stage, construct_params({ ticket_id: @ticket_id, id: requested_item.id }, params))
      assert_response(200)
      stub_public_api
    end

    it('update_stage to delivered returns 400 for loaner item when checklist is incomplete') do
      stub_private_api
      sr = get_ticket(@ticket_id)
      sr.requested_catalog_items.destroy_all
      catalog_item = @account.catalog_items.last
      catalog_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:loaner]
      catalog_item.save!
      add_service_request(@ticket_id, item_id: catalog_item.id)
      sr.reload
      requested_item = sr.requested_catalog_items.first
      requested_item.from_date = (Time.zone.today - 1)
      requested_item.to_date = (Time.zone.today + 1)
      requested_item.save!
      allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(false)
      params = { stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered] }
      patch(:update_stage, construct_params({ ticket_id: @ticket_id, id: requested_item.id }, params))
      assert_response(400)
      errors = JSON.parse(response.body)['errors'].first
      expect(errors['field']).to eql('stage')
      stub_public_api
    end

    it('update_stage to delivered succeeds for loaner item when checklist is completed') do
      stub_private_api
      sr = get_ticket(@ticket_id)
      sr.requested_catalog_items.destroy_all
      catalog_item = @account.catalog_items.last
      catalog_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:loaner]
      catalog_item.save!
      add_service_request(@ticket_id, item_id: catalog_item.id)
      sr.reload
      requested_item = sr.requested_catalog_items.first
      requested_item.from_date = (Time.zone.today - 1)
      requested_item.to_date = (Time.zone.today + 1)
      requested_item.save!
      allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(true)
      params = { stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered] }
      patch(:update_stage, construct_params({ ticket_id: @ticket_id, id: requested_item.id }, params))
      assert_response(200)
      stub_public_api
    end
  end
end
