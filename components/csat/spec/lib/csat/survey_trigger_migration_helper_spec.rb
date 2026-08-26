# frozen_string_literal: true
require 'rails_helper'

module Csat
  RSpec.describe SurveyTriggerMigrationHelper do
    include SurveysTestHelper
    include Itil::BoLegoHelper
    include TicketHelper
    include Ticket::TicketFieldsTestHelper
    let(:subject) { Class.new.include(described_class) }
    let(:survey) { create_v4_survey }
    let(:migrated_survey) { { 'id' => Time.now.to_i, 'api_name' => Faker::Name.name } }
    let(:survey_payload) { { state: 'ACTIVE' } }

    it 'should verify - survey trigger is created successfully for an survey' do
      survey_id = Time.now.to_i
      migrated_survey['id'] = survey_id
      subject.new.send(:migrate_csat_survey_trigger, survey, migrated_survey, survey_payload)
      survey_trigger = Workspace.current.survey_triggers.find_by(survey_id: survey_id)
      expect(survey.config[:survey_migrated_info][:survey_trigger_id]).to eq(survey_trigger.id)
      expect(survey_trigger.channels.length).to eq(1)
    end

    it 'should verify - survey trigger is created successfully for an survey - specific email response' do
      survey_id = Time.now.to_i
      migrated_survey['id'] = survey_id
      survey.send_while = Survey::SPECIFIC_EMAIL_RESPONSE
      survey.save(validate: false)
      subject.new.send(:migrate_csat_survey_trigger, survey, migrated_survey, survey_payload)
      survey_trigger = Workspace.current.survey_triggers.find_by(survey_id: survey_id)
      expect(survey.config[:survey_migrated_info][:survey_trigger_id]).to eq(survey_trigger.id)
      expect(survey_trigger.channels.length).to eq(1)
    end

    it 'should verify - survey trigger is created successfully for an survey with regulated info - survey closed notification' do
      survey_id = Time.now.to_i
      migrated_survey['id'] = survey_id
      regulate = { count: 5, expiry: 30 }
      survey.config[:regulate] = regulate
      survey.config[:csat_link_text] = Faker::Name.name
      survey.send_while = Survey::CLOSED_NOTIFICATION
      survey.save(validate: false)
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: { 'id' => Time.now.to_i }))
      subject.new.send(:migrate_csat_survey_trigger, survey, migrated_survey, survey_payload)
      survey_trigger = Workspace.current.survey_triggers.find_by(survey_id: survey_id)
      expect(survey.config[:survey_migrated_info][:survey_trigger_id]).to eq(survey_trigger.id)
      expect(survey_trigger.channels.length).to eq(3)
      expect(survey_trigger.config['regulate'].symbolize_keys).to eq(regulate)
    end

    it 'should verify - survey trigger is created successfully for an survey with regulated info - survey resolved notification' do
      survey_id = Time.now.to_i
      migrated_survey['id'] = survey_id
      survey.send_while = Survey::RESOLVED_NOTIFICATION
      regulate = { count: 5, expiry: nil }
      survey.config[:regulate] = regulate
      survey.save(validate: false)
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: { 'id' => Time.now.to_i }))
      subject.new.send(:migrate_csat_survey_trigger, survey, migrated_survey, survey_payload)
      survey_trigger = Workspace.current.survey_triggers.find_by(survey_id: survey_id)
      expect(survey.config[:survey_migrated_info][:survey_trigger_id]).to eq(survey_trigger.id)
      expect(survey_trigger.channels.length).to eq(3)
      expect(survey_trigger.config['regulate'].symbolize_keys).to eq({ count: 5 })
    end

    it 'should verify - create email trigger fail scenario' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: {}))
      expect(subject.new.send(:create_email_trigger_collector, survey, Time.now.to_i)).to be_nil
    end

    it 'should verify - ticket field mapping' do
      allow_any_instance_of(Account).to(receive(:ticket_custom_lookup?).and_return(true))
      test_bo, _lego_entitiy = create_test_bo
      custom_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      allow_any_instance_of(Helpdesk::TicketField).to receive(:default).and_return(false)
      allow_any_instance_of(Helpdesk::TicketField).to receive(:default?).and_return(false)
      field_mapping = subject.new.send(:ticket_field_mapping)
      expect(field_mapping).to include(custom_lookup_field.prefered_ff_col)
    ensure
      custom_lookup_field.destroy
    end

    context 'trigger condition' do
      it 'should verify - ticket field mapping - when condition data is empty' do
        survey.config.delete(:condition_data)
        survey.save(validate: false)
        expect(subject.new.send(:transform_trigger_condition, survey, nil)).to eq({})
      end

      it 'should verify - ticket field mapping - when condition data' do
        custom_checkbox = create_custom_field(Faker::Lorem.word, 'checkbox')
        condition_data = survey.config[:condition_data].values.first
        condition_data.pop
        condition_data << { 'name' => 'group_id', 'operator' => 'includes', 'value' => ['12'] }
        condition_data << { 'name' => 'group_id', 'operator' => 'is_empty' }
        condition_data << { 'name' => custom_checkbox.name, 'operator' => 'is', 'value' => 'selected' }
        survey.save(validate: false)
        expected_value = {
          'all' => [
            { name: 'group', operator: 'includes', value: [ '12' ] },
            { name: 'group', operator: 'is_empty' },
            { name: "cf_#{custom_checkbox.field_display_name}", operator: 'is', value: 'selected' }
          ]
        }
        expect(subject.new.send(:transform_trigger_condition, survey, subject.new.send(:ticket_field_mapping))).to eq(expected_value)
      ensure
        custom_checkbox.destroy
      end
    end

    context 'transform condition value' do
      it 'should verify when condition is boolean' do
        expect(subject.new.send(:transform_cond_value, 'selected', 'custom_checkbox', { operator: 'is_empty' }, true)).to eq('selected')
      end

      it 'should verify when condition is ticket type' do
        ticket_type = Workspace.current.ticket_types_from_cache.first
        expect(subject.new.send(:transform_cond_value, ticket_type.value, 'default_ticket_type', { operator: 'is' }, true)).to eq(ticket_type.id)
      end

      it 'should verify when condition is ticket type - value is not present' do
        ticket_type = Workspace.current.ticket_types_from_cache.first
        expect(subject.new.send(:transform_cond_value, "#{ticket_type.value}_1", 'default_ticket_type', { operator: 'is' }, true)).to be_nil
      end

      it 'should verify when condition is default_agent' do
        expect(subject.new.send(:transform_cond_value, '1', 'default_agent', { operator: 'is' }, true)).to eq(1)
      end

      it 'should verify when condition is custom_checkbox' do
        expect(subject.new.send(:transform_cond_value, 'selected', 'custom_checkbox', { operator: 'is' }, true)).to eq('is')
      end

      it 'should verify when condition is custom_multi_select_dropdown' do
        multi_select_data = Helpdesk::PicklistValue.first
        expect(subject.new.send(:transform_cond_value, multi_select_data.id, 'custom_multi_select_dropdown', { operator: 'is' }, true)).to eq(multi_select_data.value)
      end

      it 'should verify when condition is custom_multi_select_dropdown' do
        expect(subject.new.send(:transform_cond_value, Time.now.to_i, 'custom_multi_select_dropdown', { operator: 'is' }, true)).to be_nil
      end

      it 'should verify when condition is data_source - assets' do
        cmdb_config = Cmdb::ConfigItem.first
        expect(subject.new.send(:transform_cond_value, cmdb_config.id, 'custom_lookup', { operator: 'is', data_source: 'assets' }, true)).to eq({ value: cmdb_config.name, id: cmdb_config.id, asset_tag: cmdb_config.asset_tag })
      end

      it 'should verify when condition is data_source - assets - item is not present' do
        id = Time.now.to_i
        expect(subject.new.send(:transform_cond_value, id, 'custom_lookup', { operator: 'is', data_source: 'assets' }, true)).to eq({ value: nil, id: id, asset_tag: nil })
      end

      it 'should verify when condition is data_source - default_group' do
        expect(subject.new.send(:transform_cond_value, '1', 'default_group', { operator: 'is' }, true)).to eq('1')
      end

      it 'should verify when condition is data_source - locations' do
        expect(subject.new.send(:transform_cond_value, '1', 'custom_lookup', { operator: 'is', data_source: 'locations' }, true)).to eq('1')
      end
    end

    context 'data source' do
      it 'should verify - when data source is location' do
        expect(subject.new.send(:value_from_data_source, 'locations', 'test')).to eq('test')
      end

      it 'should verify - when data source is requesters' do
        user = current_account.contacts.first
        expect(subject.new.send(:value_from_data_source, 'requesters', user.id)).to eq({ value: user.name, email: user.email })
      end

      it 'should verify - when data source is requesters - invalid' do
        expect(subject.new.send(:value_from_data_source, 'requesters', Time.now.to_i)).to eq({ value: nil, email: nil })
      end

      it 'should verify - when data source is departments' do
        department = Itil::Department.first
        expect(subject.new.send(:value_from_data_source, 'departments', department.id)).to eq({ value: department.name  })
      end

      it 'should verify - when data source is departments - invalid' do
        expect(subject.new.send(:value_from_data_source, 'departments', Time.now.to_i)).to eq({ value: nil  })
      end

      it 'should verify - when data source is vendors - invalid' do
        expect(subject.new.send(:value_from_data_source, 'vendors', Time.now.to_i)).to eq({ value: nil  })
      end

      it 'should verify - when data source is vendors' do
        vendor = Itil::Vendor.first
        expect(subject.new.send(:value_from_data_source, 'vendors', vendor.id )).to eq({ value: vendor.name })
      end

      it 'should verify - when data source is invalid' do
        id = Time.now.to_i
        expect(subject.new.send(:value_from_data_source, 'invalid_data_source', id)).to eq({ value: id })
      end

      it 'should verify - when data source is valid' do
        allow_any_instance_of(Account).to(receive(:ticket_custom_lookup?).and_return(true))
        test_bo, lego_entitiy = create_test_bo
        custom_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
        allow(Lego::LegoEntity).to receive(:find).and_return(lego_entitiy)
        allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
        expect(subject.new.send(:value_from_data_source, "bo_#{test_bo.id}", Time.now.to_i)).to eq({ value: nil })
      ensure
        custom_lookup_field.destroy
      end
    end
  end
end
