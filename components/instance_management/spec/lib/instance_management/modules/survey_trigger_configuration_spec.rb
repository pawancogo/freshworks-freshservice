# frozen_string_literal: true
require 'helpers/payloads/csat/payload_helper'
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::SurveyTriggerConfiguration, instance_management: true do
  include ::Payloads::Csat::PayloadHelper

  let(:survey_trigger_configuration) { InstanceManagement::Modules::SurveyTriggerConfiguration.new }
  let(:survey) do
    config = survey_created['data']['payload']['survey']
    config['updated_by'] = @source_account.users.first.id
    config['workspace_id'] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    survey = Dynamic::Csat::Survey.new(id: config['id'], config: config.with_indifferent_access)
    survey.send(:find_instance_configuration)

    survey
  end

  let(:channels) { [{ 'id' => 'SC_-1', 'type' => 'EMAIL' }, { 'id' => 'SC_-2', 'type' => 'EMAIL_EMBED', 'hidden' => true }, { 'id' => 'SC_-4', 'type' => 'PORTAL' }] }
  let(:collectors) { [{ 'id' => 'SC_-1', 'channel' => 'EMAIL', 'language' => 'en', 'builder_languages' => ['en'] }, { 'id' => 'SC_-2', 'channel' => 'EMAIL_EMBED', 'hidden' => true }, { 'id' => 'SC_-4', 'channel' => 'PORTAL', portal_content: 'a', button_placeholder_content: 'b' }] }
  let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger, name: 'Survey Trigger 1', survey_id: survey.id, survey_info: survey.config, channels: channels) }
  let(:scheduled_trigger) do
    FactoryBot.create(
      :csat_survey_trigger,
      name: 'Survey Trigger 1',
      survey_id: survey.id,
      survey_info: survey.config,
      channels: [{ 'id' => 'SC_-1', 'type' => 'EMAIL' }],
      trigger_type: Csat::SurveyTrigger.trigger_types['scheduled'],
      event: 'custom',
      config: {
        condition_data: {
          all: [
            { name: 'location_id', operator: 'is', value: @source_account.cmdb_locations.first.id }
          ]
        },
        schedule: {
          interval: '12',
          frequency: 'months',
          start_date: Time.zone.now,
          schedule_time: '04:21',
          week_occurrence: 'last',
          day_list: 'WEDNESDAY',
          ends_after: 10,
          end_date: Time.zone.now + 2.years
        },
        survey_link_expiry_in_days: Faker::Number.between(from: 1, to: 30),
        reminder_days: [1, 10]
      },
      audience: 'users'
    )
  end

  before(:each) do
    @account = Account.current
    Workspace.primary_workspace.make_current
    @account.users.first.make_current
    @agent.make_current
    allow_any_instance_of(Dynamic::Csat::Survey).to receive(:reload).and_return(survey)
    allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
    allow_any_instance_of(Account).to receive(:itsm_csat_survey_sandbox?).and_return(true)
    allow_any_instance_of(Dynamic::Csat::Survey).to receive(:destroy).and_return(nil)
    allow_any_instance_of(Csat::SurveyService).to receive(:list).and_return({ 'surveys' => [survey.config] })
    allow_any_instance_of(Csat::SurveyCollectorService).to receive(:bulk_fetch_collectors).and_return(collectors)
    allow_any_instance_of(Csat::SurveyCollectorService).to receive(:remove_collector).and_return({})
    allow_any_instance_of(Csat::SurveyCollectorService).to receive(:update_collector).and_return(collectors[0])
    allow_any_instance_of(Csat::SurveyCollectorService).to receive(:add_collector).and_return(collectors[0])
    allow_any_instance_of(described_class).to receive(:resolve).and_call_original
    allow_any_instance_of(described_class).to receive(:resolve).with(:SurveyConfiguration, anything).and_return(Faker::Lorem.word)
  end

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'SurveyTriggerConfiguration', _partial_status: false, _dependencies: false, global: false }

  it 'should successfully sync scheduled trigger' do
    model_hash = survey_trigger_configuration.export(scheduled_trigger)
    status, _, _ = survey_trigger_configuration.import(scheduled_trigger, scheduled_trigger.api_name, model_hash)
    expect(status).not_to eql(InstanceManagement::ConfigSetItem.statuses[:system_failed])
    expect(status).not_to eql(InstanceManagement::ConfigSetItem.statuses[:validation_failed])
    expect(status).not_to eql(InstanceManagement::ConfigSetItem.statuses[:permission_failed])
  end

  it 'should throw error if collector update fails' do
    allow_any_instance_of(Csat::SurveyCollectorService).to receive(:update_collector).and_return({ success: false })

    model_hash = survey_trigger_configuration.export(scheduled_trigger)
    collector_list = model_hash[:collectors].deep_dup
    collector_list[0] = collector_list[0].merge({ 'edit' => survey_trigger_configuration.add_cf_prefix('custom_data') })
    model_hash[:collectors] = collector_list
    expect { survey_trigger_configuration.import(scheduled_trigger, scheduled_trigger.api_name, model_hash) }.to raise_error(InstanceManagement::Exceptions::CustomRetryException)
  end

  it 'should sync successfully if collector update succeeds' do
    model_hash = survey_trigger_configuration.export(scheduled_trigger)
    collector_list = model_hash[:collectors].deep_dup
    collector_list[0] = collector_list[0].merge({ 'edit' => survey_trigger_configuration.add_cf_prefix('custom_data') })
    model_hash[:collectors] = collector_list
    status, _, _ = survey_trigger_configuration.import(scheduled_trigger, scheduled_trigger.api_name, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
  end

  it 'should import successfully for portal collector' do
    allow_any_instance_of(Csat::SurveyCollectorService).to receive(:update_collector).and_return(collectors[2])
    Csat::SurveyTriggerSandboxHelper.web_app_to_portal(survey_trigger_configuration.portal_to_web_app(collectors[2].deep_dup))
    model_hash = survey_trigger_configuration.export(survey_trigger)
    status, _, _ = survey_trigger_configuration.import(survey_trigger, survey_trigger.api_name, model_hash)
    expect(status).not_to eql(InstanceManagement::ConfigSetItem.statuses[:system_failed])
    expect(status).not_to eql(InstanceManagement::ConfigSetItem.statuses[:validation_failed])
    expect(status).not_to eql(InstanceManagement::ConfigSetItem.statuses[:permission_failed])
  end

  it 'should import successfully when source trigger is disabled' do
    model_hash = survey_trigger_configuration.export(survey_trigger)
    model_hash[:active] = false
    _, _, created_trigger = survey_trigger_configuration.import(survey_trigger, survey_trigger.api_name, model_hash)
    expect(model_hash[:active]).to eql(created_trigger.active)
  end

  it 'should throw error if channels has more fields than what sandbox has considered' do
    channel_fields = Csat::Constants::CREATE_FIELDS.find { |field| field.is_a?(Hash) && field[:channels].present? }[:channels]
    expect(channel_fields - [:id, :type, :deleted, :portal_content, :button_placeholder_content]).to eql([])
  end

  it 'should fetch fields based on trigger type' do
    fields = survey_trigger_configuration.fields_based_on_type(Csat::SurveyTrigger.trigger_types[:transactional])
    expect(fields[0].is_a?(Helpdesk::TicketField)).to be_truthy

    fields = survey_trigger_configuration.fields_based_on_type(Csat::SurveyTrigger.trigger_types[:scheduled])
    expect(fields[0].is_a?(ContactField)).to be_truthy
  end

  it 'should fetch picklist configuration based on trigger type' do
    configuration = survey_trigger_configuration.picklist_configuration_based_on_type(Csat::SurveyTrigger.trigger_types[:transactional])
    expect(configuration).to be(:TicketPicklistConfiguration)

    configuration = survey_trigger_configuration.picklist_configuration_based_on_type(Csat::SurveyTrigger.trigger_types[:scheduled])
    expect(configuration).to be(:ContactFieldChoiceConfiguration)
  end

  it 'should not throw error while fetching picklist based on trigger type' do
    picklist = survey_trigger_configuration.picklist_based_on_type(Csat::SurveyTrigger.trigger_types[:transactional], @account.ticket_fields.where(field_type: 'default_status').first)
    expect(picklist.nil?).to_not be_truthy

    picklist = survey_trigger_configuration.picklist_based_on_type(Csat::SurveyTrigger.trigger_types[:scheduled], @account.contact_fields.where(field_type: 11).first)
    expect(picklist.nil?).to_not be_truthy
  end

  it 'should successfully add languages to collector of SS requests succeed' do
    result = survey_trigger_configuration.add_language_templates('test_survey', Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, {'id' => 'SC_-1', 'channel' => 'EMAIL', 'language' => 'en', 'channel_info' => { 'email_channel_info' => { 'subject' => 'abc'}}}, {'fr' => {'subject': 'new'}})
    expect(result[:success]).to be_truthy

    result = survey_trigger_configuration.add_language_templates('test_survey', Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, {'id' => 'SC_-1', 'channel' => 'SLACK', 'language' => 'en' }, nil)
    expect(result[:success]).to be_truthy
  end

  it 'should return non-success result when SS requests fail' do
    allow_any_instance_of(Csat::SurveyCollectorService).to receive(:update_collector).and_return({ success: false })
    result = survey_trigger_configuration.add_language_templates('test_survey', Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, {'id' => 'SC_-1', 'channel' => 'EMAIL', 'language' => 'en', 'channel_info' => { 'email_channel_info' => { 'subject' => 'abc'}}}, {'fr' => {'subject': 'new'}})
    expect(result[:success]).to be_falsey
  end

  it 'should add language templates' do
    allow_any_instance_of(Csat::SurveyCollectorService).to receive(:fetch_email_template).and_return({ 'subject' => 'random_string' })
    collector = collectors[0].deep_dup
    collector['builder_languages'] = %w[en ar]
    Csat::SurveyTriggerSandboxHelper.add_language_templates(survey_trigger, collector)
    expect(collector['language_templates'].present?).to be_truthy
  end

  it 'should return internal_url of survey trigger' do
    config = survey_trigger.send(:find_instance_configuration)
    expect(survey_trigger_configuration.internal_url(config)).to eql("/ws/#{survey_trigger.workspace_id}/a/admin/surveys/#{survey_trigger.survey_id}/edit")
  end

  it 'should return model' do
    expect(survey_trigger_configuration.send(:find_config_by_api_name, survey_trigger.api_name)).to be_present
  end

  it 'should return internal_url when trigger does not exist' do
    config = survey_trigger.send(:find_instance_configuration)
    config.entity_api_name = 'non_existent'
    expect(survey_trigger_configuration.internal_url(config)).to eql("/ws/#{survey_trigger.workspace_id}/a/admin/surveys")
  end

  it 'should throw error when non-existent survey is being resolved' do
    allow_any_instance_of(Csat::SurveyService).to receive(:list).and_return({ 'surveys' => [] })
    model_hash = survey_trigger_configuration.export(scheduled_trigger)
    model_hash[:survey_workspace_api_name] = @account.global_workspace_from_cache.entity_api_name
    expect { survey_trigger_configuration.import(scheduled_trigger, scheduled_trigger.api_name, model_hash) }.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)
  end

  describe '#resolve_field_value' do
    let(:config) { described_class.new }
    let(:field) { double('Field', name: 'field_name', api_name: 'api_name', field_type: 'custom_dropdown', data_source: 'ds', default?: false) }
    let(:trigger_type) { 'transactional' }
    let(:event) { nil }

    before do
      allow(config).to receive(:fields_based_on_type).with(trigger_type).and_return([field])
    end

    it 'calls resolve_event_dependent_field_value for major_incident_type' do
      allow(field).to receive(:api_name).and_return('major_incident_type')
      expect(config).to receive(:resolve_event_dependent_field_value).with(field, 'val', trigger_type, event).and_return('resolved')
      expect(config.send("resolve_field_value", 'field_name', 'val', trigger_type, event)).to eq('resolved')
    end

    it 'calls resolve_picklist_value for custom_dropdown' do
      allow(field).to receive(:field_type).and_return('custom_dropdown')
      expect(config).to receive(:resolve_picklist_value).with(field, 'val', trigger_type).and_return('picklist')
      expect(config.send("resolve_field_value", 'field_name', 'val', trigger_type, event)).to eq('picklist')
    end

    it 'calls resolve_picklist_value for custom_multi_select_dropdown' do
      allow(field).to receive(:field_type).and_return('custom_multi_select_dropdown')
      expect(config).to receive(:resolve_picklist_value).with(field, 'val', trigger_type).and_return('picklist')
      expect(config.send("resolve_field_value", 'field_name', 'val', trigger_type, event)).to eq('picklist')
    end

    it 'handles custom_lookup with bo_ data_source' do
      allow(field).to receive(:field_type).and_return('custom_lookup')
      allow(field).to receive(:data_source).and_return('bo_foo')
      expect(config.send("resolve_field_value", 'field_name', 'val', trigger_type, event)).to eq({ value: 'val' })
    end

    it 'handles custom_multi_lookup with bo_ data_source' do
      allow(field).to receive(:field_type).and_return('custom_multi_lookup')
      allow(field).to receive(:data_source).and_return('bo_foo')
      expect(config.send("resolve_field_value", 'field_name', 'val', trigger_type, event)).to eq({ value: 'val' })
    end

    it 'calls resolve_lookup_value for custom_lookup with non-bo_ data_source' do
      allow(field).to receive(:field_type).and_return('custom_lookup')
      allow(field).to receive(:data_source).and_return('not_bo')
      allow(LookupFields::Constants).to receive(:DATA_SOURCE_CLASSES).and_return({ 'not_bo' => 'SomeClass' })
      expect(config).to receive(:resolve_lookup_value).with(field.name, 'val', trigger_type, nil).and_return(%w(oid dname))
      expect(config.send("resolve_field_value", 'field_name', 'val', trigger_type, event)).to eq({ id: 'oid', value: 'dname' })
    end

    it 'calls resolve_lookup_value for custom_multi_lookup with non-bo_ data_source and location_id class' do
      allow(field).to receive(:field_type).and_return('custom_multi_lookup')
      allow(field).to receive(:data_source).and_return('not_bo')
      allow(field).to receive(:name).and_return('location_id')
      allow(LookupFields::Constants).to receive(:DATA_SOURCE_CLASSES).and_return({ 'not_bo' => Csat::Constants::TICKET_FIELD_LOOKUP_CLASS_MAPPER[:location_id].to_s })
      expect(config).to receive(:resolve_lookup_value).with(field.name, 'val', trigger_type, nil).and_return(%w(oid dname))
      expect(config.send("resolve_field_value", 'location_id', 'val', trigger_type, event)).to eq({id: "oid", value: "dname"})
    end

    it 'calls resolve for ticket_type' do
      allow(field).to receive(:name).and_return('ticket_type')
      expect(config).to receive(:picklist_configuration_based_on_type).with(trigger_type).and_return(:PicklistConfig)
      expect(config).to receive(:resolve).with(:PicklistConfig, 'val').and_return('resolved_val')
      expect(config.send("resolve_field_value", 'ticket_type', 'val', trigger_type, event)).to eq('resolved_val')
    end

    it 'returns field_value for all other cases' do
      allow(field).to receive(:name).and_return('other_field')
      expect(config.send("resolve_field_value", 'other_field', 'val', trigger_type, event)).to eq(nil)
    end
  end

  describe '#resolve_picklist_value' do
    let(:config) { described_class.new }
    let(:field) { double('Field') }
    let(:trigger_type) { 'transactional' }

    it 'returns the resolved value directly if not an Integer' do
      expect(config).to receive(:resolve).with(:PicklistConfig, 'val').and_return('not_an_int')
      expect(config).to receive(:picklist_configuration_based_on_type).with(trigger_type).and_return(:PicklistConfig)
      expect(config.send("resolve_picklist_value", field, 'val', trigger_type)).to eq('not_an_int')
    end

    it 'returns the picklist value string if resolved value is an Integer and found in picklist' do
      picklist = double('Picklist')
      picklist_item = double('PicklistItem', value: 'picklist_value')
      expect(config).to receive(:resolve).with(:PicklistConfig, 'val').and_return(42)
      expect(config).to receive(:picklist_configuration_based_on_type).with(trigger_type).and_return(:PicklistConfig)
      expect(config).to receive(:picklist_based_on_type).with(trigger_type, field).and_return(picklist)
      expect(picklist).to receive(:find_by).with(id: 42).and_return(picklist_item)
      expect(config.send("resolve_picklist_value", field, 'val', trigger_type)).to eq('picklist_value')
    end

    it 'returns the integer resolved value as string if not found in picklist' do
      picklist = double('Picklist')
      expect(config).to receive(:resolve).with(:PicklistConfig, 'val').and_return(99)
      expect(config).to receive(:picklist_configuration_based_on_type).with(trigger_type).and_return(:PicklistConfig)
      expect(config).to receive(:picklist_based_on_type).with(trigger_type, field).and_return(picklist)
      expect(picklist).to receive(:find_by).with(id: 99).and_return(nil)
      expect(config.send("resolve_picklist_value", field, 'val', trigger_type).present?).to eq(false)
    end
  end

  private

  def expected_keys
    %i[survey_id name description trigger_type active module_id survey_info event config audience condition_data collectors integer_field_api_names survey_workspace_api_name]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def model_scoper
    Account.current.survey_triggers
  end

  def model_for_api_name(name = nil)
    begin
      FactoryBot.create(:csat_survey_trigger, name: name || Faker::Lorem.characters(number: 30), workspace_id: Workspace.current&.display_id, survey_id: survey.id, survey_info: survey.config, channels: channels)
    rescue ActiveRecord::RecordInvalid => e
      return if e.message.include?('Name has already been taken') # names have to be unique, if it's not api_name confict then return
      raise e
    end
  end

  def successful_import_model
    FactoryBot.create(:csat_survey_trigger, name: Faker::Lorem.word, workspace_id: Workspace.current&.display_id, survey_id: survey.id, survey_info: survey.config, channels: channels)
  end

  def expect_api_name_result(target_model_hash, source_model_hash)
    expect(target_model_hash['api_name']).to eql(source_model_hash['api_name'])
  end

  def new_model_data_from_source
    FactoryBot.create(:csat_survey_trigger, survey_id: survey.id, workspace_id: Workspace.current&.display_id, survey_info: survey.config, channels: channels)
  end

  def api_name_attribute
    :api_name
  end
end
