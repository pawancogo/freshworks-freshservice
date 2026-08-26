# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FulfillServiceRequestController, 'checklist validation', type: :controller, v2_controller: true do
  include FulfillServiceRequestTestHelper
  include WorkspaceHelper
  include ControllerTestHelper

  before do
    setup
  end
  before(:each) do
    @agent.make_current
    @category = create_service_category
    @service_request = create_service_request
    @service_item = create_service_item(@category.id)
    @requested_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1, quantity: 5)
    @time_format = Account.current.date_type(:short_account_date)
  end

  describe '#validate_checklist_for_fulfillment' do
    let(:fulfilled_stage) { Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:fulfilled] }

    context 'when stage is fulfilled and checklist is NOT completed' do
      it 'returns 400 with checklist_mandatory_items_incomplete error' do
        allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(false)

        consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
        ci = create_config_item(name: "checklist_test_#{Time.now.to_i}", ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
        ci.save
        assets = [ci.display_id].join(',')
        quantity_hash = { ci.display_id.to_s => 1 }

        post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: fulfilled_stage }))[:params])

        assert_response(400)
        actual_response = parse_response(response.body)
        errors = actual_response['errors'].first
        expect(errors['field']).to eql('stage')
      ensure
        ci&.destroy
      end
    end

    context 'when stage is fulfilled and checklist IS completed' do
      it 'passes validation and does not return checklist error' do
        allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(true)

        consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
        ci = create_config_item(name: "checklist_pass_#{Time.now.to_i}", ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
        ci.save
        assets = [ci.display_id].join(',')
        quantity_hash = { ci.display_id.to_s => 1 }

        post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: fulfilled_stage }))[:params])

        assert_response(200)
      ensure
        ci&.destroy
      end
    end

    context 'when stage is NOT fulfilled' do
      it 'skips checklist validation entirely' do
        expect_any_instance_of(Catalog::RequestedItem).not_to receive(:checklist_completed?)

        consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
        ci = create_config_item(name: "checklist_skip_#{Time.now.to_i}", ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
        ci.save
        assets = [ci.display_id].join(',')
        quantity_hash = { ci.display_id.to_s => 1 }
        stage = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested]

        post(:create, params: construct_params(asset_ids: assets, requested_item_id: @requested_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])

        assert_response(200)
      ensure
        ci&.destroy
      end
    end

    context 'when loaner item stage is delivered and checklist is NOT completed' do
      it 'returns 400 with checklist_mandatory_items_incomplete error' do
        loaner_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1, Catalog::ItemConstants::ITEM_TYPE[:loaner])
        allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(false)

        consumable_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
        ci = create_config_item(name: "checklist_loaner_fail_#{Time.now.to_i}", ci_type_id: consumable_type.id, level_field_attributes: ({ "quantity_#{consumable_type.id}" => 10 }))
        ci.save
        assets = [ci.display_id].join(',')
        quantity_hash = { ci.display_id.to_s => 1 }
        stage = Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]

        post(:create, params: construct_params(asset_ids: assets, requested_item_id: loaner_item.id, quantity: quantity_hash, requested_item: ({ stage: stage }))[:params])

        assert_response(400)
        actual_response = parse_response(response.body)
        errors = actual_response['errors'].first
        expect(errors['field']).to eql('stage')
      ensure
        ci&.destroy
        loaner_item&.destroy
      end
    end
  end
end
