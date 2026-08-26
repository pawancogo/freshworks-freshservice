# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/routes_helper'

describe Admin::WorkflowsController, type: :controller do
  setup :activate_authlogic
  include RoutesHelper
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include SendEmailTransformerHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Itil::BoLegoHelper
  include ItamSpecHelper

  before(:each) do
    login_admin
  end

  before_all do
    @account.features.workflow.create
  end

  describe '#preview_co_data' do
    let(:user) { create(:user) }
    let(:account) { create(:account) }
    let(:workspace) { create(:workspace) }
    let(:bo_id) { 1 }
    let(:field_hash) do
      {
        'number_field' => 1,
        'date_field' => 2,
        'date_time_field' => 3,
        'string_field' => 4
      }
    end
    let(:lego_entity) { double('LegoEntity') }
    let(:lego_entity_data) { double('LegoEntityData') }
    let(:params_all) do
      {
        '0' => { name: 'number_field', value: '42' },
        '1' => { name: 'string_field', value: 'foo' }
      }
    end

    before do
      allow(controller).to receive(:params).and_return(
        sort_by: 'id',
        order_by: 'asc',
        evaluate_on: bo_id,
        all: params_all
      )
      allow(controller).to receive(:field_hash).with(bo_id)
                                               .and_return([{}, field_hash, lego_entity, lego_entity_data])
      allow(lego_entity).to receive(:present?).and_return(true)
      allow(controller).to receive(:change_reader_query)
      allow(Lego::LegoRecord).to receive(:where).and_return(double(data: [double(data: { number_field: 42, string_field: 'foo' })]))
      allow(controller).to receive(:field_value).and_return({ number_field: 42, string_field: 'foo' })
      allow(controller).to receive(:reader_fields).with(bo_id).and_return([[{ placeholder_value: 'number_field', placeholder_name: 'number_field' }, { placeholder_value: 'string_field', placeholder_name: 'string_field' }]])
    end

    it 'returns a hash with the correct field values' do
      result = controller.send(:preview_co_data)
      expect(result).to eq({ 'number_field' => 42, 'string_field' => 'foo' })
    end

    it 'returns nil for empty category/dependent dropdown field so Reader Preview shows null (FS-231746)' do
      category_placeholder_name = 'dd_ticket_category_value'
      category_label = 'Ticket Category'
      allow(controller).to receive(:field_value).and_return(
        { number_field: 42, string_field: 'foo', category_placeholder_name.to_sym => nil }
      )
      allow(controller).to receive(:reader_fields).with(bo_id).and_return([
        [
          { placeholder_value: 'number_field', placeholder_name: 'number_field' },
          { placeholder_value: 'string_field', placeholder_name: 'string_field' },
          { placeholder_value: category_label, placeholder_name: category_placeholder_name }
        ]
      ])
      result = controller.send(:preview_co_data)
      expect(result[category_label]).to be_nil
      expect(result[category_label]).not_to eq('')
    end
  end
end
