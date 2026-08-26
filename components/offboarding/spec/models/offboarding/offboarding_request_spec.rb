# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../offboarding_helper'

RSpec.describe Offboarding::OffboardingRequest, type: :model do
  include OffboardingHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    offboarding_form = @account.employee_offboarding_form
    create_v2_fields_and_actors if offboarding_form.fields.blank?
    eof_actor_form = offboarding_form.actor_form(Offboarding::Constants::INITIATOR)
    @software_form = build_software_form
    form_data = construct_form_data(eof_actor_form.fields, nil,  @software_form.fields)
    @user = User.first
    @offboarding_req = create_offboarding_request(form_data.to_json, {create_ticket: false})
    @offboarding_req2 = create_offboarding_request(form_data.to_json, {create_ticket: true})
  end

  describe 'date field placeholders' do
    before do
      @offboarding_request = described_class.new
      @offboarding_data = instance_double('Offboarding::OffboardingData')
      allow(@offboarding_request.actor_data).to receive(:find_by).with(actor_id: 1).and_return(@offboarding_data)
    end

    context 'when offboarding data does not have any field data values' do
      it 'should handle date fields without any error and return empty placeholders hash' do
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return({})
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return({})
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return({})
        allow(@offboarding_data).to receive(:field_data).and_return({})
        allow(@offboarding_data).to receive(:asset_data).and_return({})
        allow(@offboarding_data).to receive(:software_data).and_return({})

        placeholders_hash = @offboarding_request.placeholders_hash

        expect(placeholders_hash['initiator_fields'].length).to be 0
        expect(placeholders_hash['asset_fields'].length).to be 0
        expect(placeholders_hash['software_fields'].length).to be 0
      end
    end

    context 'when offboarding data with url field' do
      it 'should sanitize url field value' do
        field_data = [{ name: 'url_field', value: '<a href="https://fsl2warriors.freshservice.com/support/employee_offboarding/new" target="_blank" rel="noreferrer">https://fsl2warriors.freshservice.com/support/employee_offboarding/new</a>', type: 1009 }]
        asset_data = [ { name: 'asset_url_field', value: '<a href="https://fsl2warriors.freshservice.com/support/employee_offboarding/new" target="_blank" rel="noreferrer">https://fsl2warriors.freshservice.com/support/employee_offboarding/new</a>', type: 1009 }]
        software_data = [{ name: 'software_url_field', value: '<a href="https://fsl2warriors.freshservice.com/support/employee_offboarding/new" target="_blank" rel="noreferrer">https://fsl2warriors.freshservice.com/support/employee_offboarding/new</a>', type: 1009 }]
        field_hash = [{ name: 'url_field', value: '<a href="https://fsl2warriors.freshservice.com/support/employee_offboarding/new" target="_blank" rel="noreferrer">https://fsl2warriors.freshservice.com/support/employee_offboarding/new</a>', type: 1009 }]
        asset_hash = [{ name: 'asset_url_field', value: '<a href="https://fsl2warriors.freshservice.com/support/employee_offboarding/new" target="_blank" rel="noreferrer">https://fsl2warriors.freshservice.com/support/employee_offboarding/new</a>', type: 1009 }]
        software_hash = [{ name: 'software_url_field', value: '<a href="https://fsl2warriors.freshservice.com/support/employee_offboarding/new" target="_blank" rel="noreferrer">https://fsl2warriors.freshservice.com/support/employee_offboarding/new</a>', type: 1009 }]
        field_hash.each { |field| field[:value] = field[:value].dup if field[:value].is_a?(String) }
        asset_hash.each { |field| field[:value] = field[:value].dup if field[:value].is_a?(String) }
        software_hash.each { |field| field[:value] = field[:value].dup if field[:value].is_a?(String) }
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return(field_hash)
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return(asset_hash)
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return(software_hash)
        allow(@offboarding_data).to receive(:field_data).and_return(field_data)
        allow(@offboarding_data).to receive(:asset_data).and_return({ '2': asset_data })
        allow(@offboarding_data).to receive(:software_data).and_return({ '2': software_data })
        placeholders_hash = @offboarding_request.placeholders_hash
        expect(placeholders_hash.key?('url_field')).to be true
        expect(placeholders_hash['url_field']).to be_eql('https://fsl2warriors.freshservice.com/support/employee_offboarding/new')
        expect(placeholders_hash['asset_fields'].key?('asset_url_field')).to be true
        expect(placeholders_hash['asset_fields']['asset_url_field']).to be_eql('https://fsl2warriors.freshservice.com/support/employee_offboarding/new')
        expect(placeholders_hash['software_fields'].key?('software_url_field')).to be true
        expect(placeholders_hash['software_fields']['software_url_field']).to be_eql('https://fsl2warriors.freshservice.com/support/employee_offboarding/new')
      end

      it 'should handle date fields with array value in placeholders hash' do
        field_data = [{ name: 'test_date_1', value: '05-04-2024  9:00 PM', type: 1007 }]
        asset_data = [{ name: 'asset_doj', value: '05-04-2024  9:00 PM', type: 1007}]
        software_data = [{ name: 'software_doj', value: '05-04-2024  9:00 PM', type: 1007}]
        field_hash = [{ name: 'test_date_1', value: '05-04-2024  9:00 PM', type: 1007 }]
        asset_hash = [{ name: 'asset_doj', value: '05-04-2024  9:00 PM', type: 1007 }]
        software_hash = [{ name: 'software_doj', value: '05-04-2024  9:00 PM', type: 1007 }]
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return(field_hash)
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return(asset_hash)
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return(software_hash)
        allow(@offboarding_data).to receive(:field_data).and_return(field_data)
        allow(@offboarding_data).to receive(:asset_data).and_return({ '2': asset_data })
        allow(@offboarding_data).to receive(:software_data).and_return({ '2': software_data })
        placeholders_hash = @offboarding_request.placeholders_hash
        expect(placeholders_hash.key?('test_date_1_iso')).to be true
        expect(placeholders_hash['asset_fields'].key?('asset_doj')).to be true
        expect(placeholders_hash['software_fields'].key?('software_doj')).to be true
      end

      it 'should handle date fields in placeholders hash' do
        field_data = [{ name: 'test_date_1', value: '05-04-2024  9:00 PM', type: 1007 }]
        asset_data = [{ name: 'asset_doj', value: '05-04-2024  9:00 PM', type: 1007}]
        software_data = [{ name: 'software_doj', value: '05-04-2024  9:00 PM', type: 1007}]
        field_hash = [{ name: 'test_date_1', value: '05-04-2024  9:00 PM', type: 1007 }]
        asset_hash = [{ name: 'asset_doj', value: '05-04-2024  9:00 PM', type: 1007 }]
        software_hash = [{ name: 'software_doj', value: '05-04-2024  9:00 PM', type: 1007 }]
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return(field_hash)
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return(asset_hash)
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return(software_hash)
        allow(@offboarding_data).to receive(:field_data).and_return(field_data)
        allow(@offboarding_data).to receive(:asset_data).and_return({ '2': asset_data })
        allow(@offboarding_data).to receive(:software_data).and_return({ '2': software_data })
        placeholders_hash = @offboarding_request.placeholders_hash
        expect(placeholders_hash.key?('test_date_1_iso')).to be true
        expect(placeholders_hash['asset_fields'].key?('asset_doj')).to be true
        expect(placeholders_hash['software_fields'].key?('software_doj')).to be true
      end

      it 'should return empty placeholders_hash' do
        field_data = [{ name: 'test_date_1', value: '05-04-2024  9:00 PM', type: 1008 }]
        asset_data = [{ name: 'asset_doj', value: '05-04-2024  9:00 PM', type: 1008}]
        software_data = [{ name: 'software_doj', value: '05-04-2024  9:00 PM', type: 1008}]
        field_hash = [{ name: 'test_date_1', value: '05-04-2024  9:00 PM', type: 1008 }]
        asset_hash = [{ name: 'asset_doj', value: '05-04-2024  9:00 PM', type: 1008 }]
        software_hash = [{ name: 'software_doj', value: '05-04-2024  9:00 PM', type: 1008 }]
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return(field_hash)
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return(asset_hash)
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return(software_hash)
        allow(@offboarding_data).to receive(:field_data).and_return(field_data)
        allow(@offboarding_data).to receive(:asset_data).and_return({ '2': asset_data })
        allow(@offboarding_data).to receive(:software_data).and_return({ '2': software_data })
        placeholders_hash = @offboarding_request.placeholders_hash
        expect(placeholders_hash['initiator_fields'].length).to be 0
        expect(placeholders_hash['asset_fields']).to eql({})
        expect(placeholders_hash['software_fields']).to eql({})
      end

      it 'should return empty placeholders_hash with nil value' do
        field_data = [{ name: 'test_date_1', value: nil, type: 1007 }]
        asset_data = [{ name: 'asset_doj', value: nil, type: 1007}]
        software_data = [{ name: 'software_doj', value: nil, type: 1007}]
        field_hash = [{ name: 'test_date_1', value: nil, type: 1007 }]
        asset_hash = [{ name: 'asset_doj', value: nil, type: 1007 }]
        software_hash = [{ name: 'software_doj', value: nil, type: 1007 }]
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return(field_hash)
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return(asset_hash)
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return(software_hash)
        allow(@offboarding_data).to receive(:field_data).and_return(field_data)
        allow(@offboarding_data).to receive(:asset_data).and_return({ '2': asset_data })
        allow(@offboarding_data).to receive(:software_data).and_return({ '2': software_data })
        placeholders_hash = @offboarding_request.placeholders_hash
        expect(placeholders_hash['test_date_1']).to be(nil)
        expect(placeholders_hash['asset_fields']['asset_doj']).to be(nil)
        expect(placeholders_hash['software_fields']['software_doj']).to be(nil)
      end

      it 'should return empty placeholders_hash for lookup fields with nil value' do
        field_data = [{ name: 'cf_employee_name', value: nil, type: 501 }]
        asset_data = [{ name: 'asset_doj', value: nil, type: 1007}]
        software_data = [{ name: 'software_doj', value: nil, type: 1007}]
        field_hash = [{ name: 'cf_employee_name', value: nil, type: 501 }]
        asset_hash = [{ name: 'asset_doj', value: nil, type: 1007 }]
        software_hash = [{ name: 'software_doj', value: nil, type: 1007 }]
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return(field_hash)
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return(asset_hash)
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return(software_hash)
        allow(@offboarding_data).to receive(:field_data).and_return(field_data)
        allow(@offboarding_data).to receive(:asset_data).and_return({ '2': asset_data })
        allow(@offboarding_data).to receive(:software_data).and_return({ '2': software_data })
        placeholders_hash = @offboarding_request.placeholders_hash
        expect(placeholders_hash['cf_employee_name']).to be(nil)
        expect(placeholders_hash['asset_fields']['asset_doj']).to be(nil)
        expect(placeholders_hash['software_fields']['software_doj']).to be(nil)
      end

      it 'should return empty placeholders_hash for lookup fields with array value' do
        field_data = [{ name: 'cf_employee_name', value: ['IT'], type: 501 }]
        asset_data = [{ name: 'asset_doj', value: nil, type: 1007}]
        software_data = [{ name: 'software_doj', value: nil, type: 1007}]
        field_hash = [{ name: 'cf_employee_name', value: ['IT'], type: 501 }]
        asset_hash = [{ name: 'asset_doj', value: nil, type: 1007 }]
        software_hash = [{ name: 'software_doj', value: nil, type: 1007 }]
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return(field_hash)
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return(asset_hash)
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return(software_hash)
        allow(@offboarding_data).to receive(:field_data).and_return(field_data)
        allow(@offboarding_data).to receive(:asset_data).and_return({ '2': asset_data })
        allow(@offboarding_data).to receive(:software_data).and_return({ '2': software_data })
        placeholders_hash = @offboarding_request.placeholders_hash
        expect(placeholders_hash['cf_employee_name']).to be_eql('IT')
        expect(placeholders_hash['asset_fields']['asset_doj']).to be(nil)
        expect(placeholders_hash['software_fields']['software_doj']).to be(nil)
      end

      it 'should return nil placeholders_hash' do
        field = {name: 'cf_employee_name', value: ['IT'], type: 501}
        f_hash = {'cf_employee_name' => 'IT'}
        placeholders_hash = @offboarding_request.process_fields(field, f_hash)
        expect(placeholders_hash).to be(nil)
      end

      it 'should return empty placeholders_hash for datasource with array value' do
        field = {name: 'cf_employee_name', value: ['IT'], type: 501, datasource: 2}
        f_hash = {'cf_employee_name' => 'IT'}
        placeholders_hash = @offboarding_request.process_fields(field, f_hash)
        expect(placeholders_hash).to be_eql('')
      end

      it 'should return empty placeholders_hash with email value' do
        field = {name: 'cf_employee_name', value: 'Test <test@gmail.com>', type: 501, datasource: 2}
        f_hash = {'cf_employee_name' => 'Test <test@gmail.com>'}
        placeholders_hash = @offboarding_request.process_fields(field, f_hash)
        expect(placeholders_hash).to be_eql('test@gmail.com')
      end

      it 'should return empty placeholders_hash with empty email value' do
        field = {name: 'cf_employee_name', value: 'Test <>', type: 501, datasource: 2}
        f_hash = {'cf_employee_name' => 'Test <>'}
        placeholders_hash = @offboarding_request.process_fields(field, f_hash)
        expect(placeholders_hash).to be_eql('')
      end

      it 'extracts the email from a user lookup field placed inside a dynamic section' do
        dynamic_field = {
          name: 'cf_dynamic_section', value: 'Option 1', type: 1006, options: 'dynamic',
          options_meta: [
            { name: 'cf_reporting_manager', value: 'Test Manager <manager@test.com>', type: 501, datasource: 2 }
          ]
        }
        field_data = [dynamic_field]
        field_hash = [
          { name: 'cf_dynamic_section', value: 'Option 1', type: 1006 },
          { name: 'cf_reporting_manager', value: 'Test Manager <manager@test.com>', type: 501 }
        ]
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return(field_hash)
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return([])
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return([])
        allow(@offboarding_data).to receive(:field_data).and_return(field_data)
        allow(@offboarding_data).to receive(:asset_data).and_return({})
        allow(@offboarding_data).to receive(:software_data).and_return({})

        placeholders_hash = @offboarding_request.placeholders_hash

        expect(placeholders_hash['cf_reporting_manager']).to eq('manager@test.com')
      end

      it 'extracts the email from a user lookup field inside a dynamic section in asset/software data' do
        dynamic_asset_field = {
          'name' => 'cf_asset_dynamic_section', 'value' => 'Option 1', 'type' => 1006, 'options' => 'dynamic',
          'options_meta' => [
            { 'name' => 'cf_asset_owner', 'value' => 'Asset Owner <owner@test.com>', 'type' => 501, 'datasource' => 3 }
          ]
        }
        asset_data = { 'common_fields' => [dynamic_asset_field] }
        asset_hash = [
          { name: 'cf_asset_dynamic_section', value: 'Option 1', type: 1006 },
          { name: 'cf_asset_owner', value: 'Asset Owner <owner@test.com>', type: 501 }
        ]
        allow(@offboarding_data).to receive(:field_info).with(lookup_usr_resp_with_email: true).and_return([])
        allow(@offboarding_data).to receive(:asset_field_info).with(lookup_usr_resp_with_email: true).and_return(asset_hash)
        allow(@offboarding_data).to receive(:software_field_info).with(lookup_usr_resp_with_email: true).and_return([])
        allow(@offboarding_data).to receive(:field_data).and_return([])
        allow(@offboarding_data).to receive(:asset_data).and_return(asset_data)
        allow(@offboarding_data).to receive(:software_data).and_return({})

        placeholders_hash = @offboarding_request.placeholders_hash

        expect(placeholders_hash['asset_fields']['cf_asset_owner']).to eq('owner@test.com')
      end

      it 'flattens dynamic section fields including non-hash field entries' do
        non_hash_field = OpenStruct.new(name: 'cf_plain_field')
        fields = [
          {
            name: 'cf_dynamic_section', type: 1006, options: 'dynamic',
            options_meta: [{ name: 'cf_reporting_manager', type: 501 }]
          },
          non_hash_field
        ]

        flattened = @offboarding_request.send(:flatten_fields_with_dynamic_sections, fields)
        flattened_names = flattened.map { |field| field.is_a?(Hash) ? (field[:name] || field['name']) : field.name }

        expect(flattened_names).to eq(%w[cf_dynamic_section cf_reporting_manager cf_plain_field])
      end
    end
  end

  describe 'Offboarding Request title placeholder Parse' do
    before_all do
      @parent_template = off_parent_template || create_offboarding_template({}, true)
    end

    it 'should parse incorrect placeholder text' do
      expect(@offboarding_req.request_title).to be_present
      expect(@offboarding_req.request_title(@parent_template.name)).to be_present
      @parent_template.update(name: "#{@parent_template.name} {{placeholder}")
      expect(@offboarding_req.request_title).to be_present
    end

    it 'should parse incorrect placeholder text while creating ticket', :sidekiq_testing_inline do
      @account.employee_offboarding_form.update(active: true)
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:offboarding_user_id).and_return(@account.users.last.id)
      @parent_template.name = "#{@parent_template.name} {{placeholder}"
      @parent_template.template_data[:custom_data].merge!(subject: @parent_template.name)
      @parent_template.save!
      @offboarding_req.update(status: 3)
      expect(@offboarding_req.request_title).to be_present
    end

    it 'when ticket has a subject it returns the ticket subject' , :sidekiq_testing_inline do
      expect(@offboarding_req2.request_title).to be_present
    end

    it 'when ticket is not present returns parent template subject' do
      expect(@offboarding_req.request_title).to be_present
      expect(@offboarding_req.request_title(@parent_template.name)).to be_present
    end

    it 'When account date_format is US it should resolve placeholders and return subject' do
      account_additional_settings = @account.account_additional_settings
      account_additional_settings.date_format = 2
      account_additional_settings.save

      offboarding_form = @account.employee_offboarding_form
      create_v2_fields_and_actors if offboarding_form.fields.blank?
      eof_actor_form = offboarding_form.actor_form(Offboarding::Constants::INITIATOR)

      @parent_template.name = "#{@parent_template.name} {{doj}}"
      @parent_template.template_data[:custom_data].merge!(subject: @parent_template.name)
      @parent_template.save!

      date_val = Time.zone.parse('2024-09-20')
      date_time_val = { value_date: date_val.strftime('%F') , value_time: date_val.strftime('%T'), value: date_val.strftime('%F')}
      form_data = construct_form_data(eof_actor_form.fields, nil,  @software_form.fields, { custom_date_time: date_time_val })
      offboarding_req = create_offboarding_request(form_data.to_json, {create_ticket: false})
      expect(offboarding_req.request_title).to be_present
      expect(offboarding_req.request_title.include?('09-20-2024')).to be(true)
    end
  end

  describe 'Offboarding Ticket Creation' do
    before_all do
      offboarding_form = @account.employee_offboarding_form
      offboarding_form.form_data[:software_ticket_creation] = true
      offboarding_form.active = true
      offboarding_form.save!
    end

    it 'should create ticket with software statuses when status key  present', :sidekiq_testing_inline do
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:offboarding_user_id).and_return(@account.users.last.id)
      @offboarding_req.update(status: 3)
    end

    it 'should create ticket with default software statuses when status key not present', :sidekiq_testing_inline do
      @software_form.actors.each { |actor| actor.delete(:software_statuses) if actor[:software_statuses].present? }
      @software_form.save
      allow_any_instance_of(Offboarding::OffboardingRequest).to receive(:offboarding_user_id).and_return(@account.users.last.id)
      @offboarding_req.update(status: 3)
    end

  end

end
