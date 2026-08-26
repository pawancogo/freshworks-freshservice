# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Itil::ConstructLookupField, type: :helper do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::BoLegoHelper
  include ItilFieldsHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
  end

  after(:each) do
    login_admin
  end

  context 'construct lookup fields' do
    it 'location field ' do
      lookup_field = create_ticket_lookup_field({data_source: 0})
      response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
      response.should_not be_nil
    end

    it 'location field - with field value' do
      lf_field = create_ticket_lookup_field({data_source: 0})
      location = Account.current.cmdb_locations.first
      field_value = {id: location.id, value: location.name}
      response = helper.construct_lookup_field(lf_field, Faker::Lorem.name, lf_field.name, Faker::Lorem.name, field_value, false)
      response.should_not be_nil
      # ensure selected_value is encoded into lookup_value attribute
      doc = Nokogiri::HTML(response)
      el = doc.at_css('select.location_lookup')
      expect(el).not_to be_nil
      expect(el['lookup_value']).to eq("[#{location.id}]")
    end

    it 'Non - location field' do
      lookup_field = create_ticket_lookup_field
      response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
      response.should_not be_nil
    end
  end

  context 'construct custom object lookup fields' do
    before do
      @account.enable_ticket_custom_lookup!
      @test_bo = create_test_bo.first
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
    end

    after do
      @test_bo.destroy
      Account.current.clear_ticket_custom_lookup!
    end

    it 'Custom Object Lookup field' do
      lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
      response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
      response.should_not be_nil
    end
  end

  context 'construct Multi lookup fields' do
    let(:location_multi_lookup_field) { create_multi_lookup_field({data_source: 0}) }
    let(:non_location_multi_lookup_field) { create_multi_lookup_field }

    it 'location field' do
      response = helper.construct_lookup_field(location_multi_lookup_field, Faker::Lorem.name, location_multi_lookup_field.name, Faker::Lorem.name, nil, true)
      response.should_not be_nil
    end

    it 'location field with field value present' do
      multi_lookup_field = create_multi_lookup_field({data_source: 0})
      # Create a field value with multiple items to test the map branch
      field_value = [{id: 1, value: 'Location 1'}, {id: 2, value: 'Location 2'}]
      response = helper.construct_lookup_field(multi_lookup_field, Faker::Lorem.name, multi_lookup_field.name, Faker::Lorem.name, field_value, true)
      response.should_not be_nil
    end

    it 'location field - with field value (multi)' do
      locs = Account.current.cmdb_locations.limit(2)
      field_value = locs.map { |l| { id: l.id, value: l.name } }
      response = helper.construct_lookup_field(location_multi_lookup_field, Faker::Lorem.name, location_multi_lookup_field.name, Faker::Lorem.name, field_value, true)
      doc = Nokogiri::HTML(response)
      el = doc.at_css('select.location_lookup')
      expect(el).not_to be_nil
      expect(el['multiple']).to be_present
      expect(el['lookup_value']).to eq("[#{field_value.map { |h| h[:id] }.join(',')}]")
    end

    it 'Non - location field' do
      response = helper.construct_lookup_field(non_location_multi_lookup_field, Faker::Lorem.name, non_location_multi_lookup_field.name, Faker::Lorem.name, nil, true)
      response.should_not be_nil
    end

    it 'Non - location field with field value present' do
      multi_lookup_field = create_multi_lookup_field
      # Create a field value with multiple items to test the map branch
      field_value = [{id: 1, value: 'Item 1'}, {id: 2, value: 'Item 2'}]
      response = helper.construct_lookup_field(multi_lookup_field, Faker::Lorem.name, multi_lookup_field.name, Faker::Lorem.name, field_value, true)
      response.should_not be_nil
    end
  end

  context 'construct lookup fields in MSP mode', account_mode: :msp do
    let(:lookup_field) { create_ticket_lookup_field({data_source: 0}) }

    it 'falls back to text input for location lookup when hierarchy search disabled' do
      response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
      doc = Nokogiri::HTML(response)
      # should not render select with location_lookup
      expect(doc.at_css('select.location_lookup')).to be_nil
      # should render text field with lookup-autocomplete class
      input = doc.at_css('input.lookup-autocomplete')
      expect(input).not_to be_nil
    end
  end

  context 'construct lookup fields change' do
    before_all do
      @account = @account.make_current
      ActsAsTenant.current_tenant = @account
    end

    it 'location field' do
      lookup_field = create_change_lookup_field({data_source: 0})
      response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
      response.should_not be_nil
    end

    it 'location field - with field value' do
      lf_field = create_change_lookup_field({data_source: 0})
      location = Account.current.cmdb_locations.first
      field_value = {id: location.id, value: location.name}
      response = helper.construct_lookup_field(lf_field, Faker::Lorem.name, lf_field.name, Faker::Lorem.name, field_value, false)
      response.should_not be_nil
    end

    it 'Non - location field' do
      lookup_field = create_change_lookup_field
      response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
      response.should_not be_nil
    end

    context 'Custom object lookup fields - Changes module' do
      before_all do
        @test_bo = create_test_bo.first
      end

      it 'Custom object lookup field with feature' do
        lookup_field = create_change_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
        response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
        response.should_not be_nil
      end

      it 'Custom object lookup field when field conditions are present without module_name' do
        conditions = [{'name': 'department_id', 'operator': 'is', 'value': 5, 'display_name': 'HR' }]
        lookup_field = create_change_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id, condition: conditions })
        response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
        response.should_not be_nil
      end

      it 'bo_id when bo_lookup is true' do
        allow_any_instance_of(Itil::ChangeField).to receive(:bo_lookup?).and_return(true, false)
        lookup_field = create_change_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: 'dummy_id' })
        response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
        response.should_not be_nil
        expect(Nokogiri::HTML(response).at_css('input')['lookup_value']).to eq('null')
      end

      it 'Custom object lookup field when field conditions are present with dummy parent_value' do
        conditions = [{'parent_value': 'dummy', 'name': 'department_id', 'operator': 'is', 'value': 5, 'display_name': 'HR' }]
        lookup_field = create_change_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id, condition: conditions })
        response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
        response.should_not be_nil
      end

      it 'Custom object lookup field when field conditions are present with change_field as parent_value' do
        conditions = [{'parent_value': 'change_fields', 'name': 'identity', 'operator': 'is', 'value': 'subject'}, {'parent_value': :change_fields, 'name': 'priority', 'operator': 'is', 'value': 'priority'}]
        lookup_field = create_change_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id, condition: conditions })
        response = helper.construct_lookup_field(lookup_field, Faker::Lorem.name, lookup_field.name, Faker::Lorem.name, nil, false)
        expect(Nokogiri::HTML(response).at_css('input')['data-condition']).to eq('subject,priority')
      end
    end
  end

  context 'construct Multi lookup fields change' do
    before_all do
      @account = @account.make_current
      ActsAsTenant.current_tenant = @account
    end

    it 'location field' do
      multi_lookup_field = create_change_multi_lookup_field({data_source: 0})
      response = helper.construct_lookup_field(multi_lookup_field, Faker::Lorem.name, multi_lookup_field.name, Faker::Lorem.name, nil, true)
      response.should_not be_nil
    end

    it 'location field with field value present' do
      multi_lookup_field = create_change_multi_lookup_field({data_source: 0})
      # Create a field value with multiple items to test the map branch
      field_value = [{id: 1, value: 'Change Location 1'}, {id: 2, value: 'Change Location 2'}]
      response = helper.construct_lookup_field(multi_lookup_field, Faker::Lorem.name, multi_lookup_field.name, Faker::Lorem.name, field_value, true)
      response.should_not be_nil
    end

    it 'Non - location field' do
      multi_lookup_field = create_change_multi_lookup_field
      response = helper.construct_lookup_field(multi_lookup_field, Faker::Lorem.name, multi_lookup_field.name, Faker::Lorem.name, nil, true)
      response.should_not be_nil
    end

    it 'Non - location field with field value present' do
      multi_lookup_field = create_change_multi_lookup_field
      # Create a field value with multiple items to test the map branch
      field_value = [{id: 1, value: 'Change Item 1'}, {id: 2, value: 'Change Item 2'}]
      response = helper.construct_lookup_field(multi_lookup_field, Faker::Lorem.name, multi_lookup_field.name, Faker::Lorem.name, field_value, true)
      response.should_not be_nil
    end
  end
end
