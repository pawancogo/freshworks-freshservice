# frozen_string_literal: true
require 'helpers/payloads/csat/payload_helper'
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::SurveyConfiguration, instance_management: true do
  include ::Payloads::Csat::PayloadHelper

  let(:survey_configuration) { InstanceManagement::Modules::SurveyConfiguration.new }

  before(:each) do
    @account = Account.current
    Workspace.primary_workspace.make_current
    @account.users.first.make_current

    allow_any_instance_of(Dynamic::Csat::Survey).to receive(:reload).and_return(survey)
    allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
    allow_any_instance_of(Account).to receive(:itsm_csat_survey_sandbox?).and_return(true)
    allow_any_instance_of(Dynamic::Csat::Survey).to receive(:destroy).and_return(nil)
    allow_any_instance_of(Csat::SurveyService).to receive(:list).and_return({ 'surveys' => [survey.config] })
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:create).and_return(survey.config)
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:update).and_return(survey.config)
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:bulk_fetch).and_return({ 'surveys' => [survey.config] })
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:remove_translation).and_return({ success: true })
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:import_translation).and_return({ is_enabled: false, language: 'ar', link: 'some_link' }.with_indifferent_access)
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:activate).and_return({ success: true })
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:pause).and_return({ success: true })
    allow_any_instance_of(Account).to receive(:supported_languages).and_return(%w[en ar])
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'SurveyConfiguration', _partial_status: false, _dependencies: false, global: false, skip_api_name_population: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "should import as failed if survey creation fails" do
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:create).and_return({ success: false })
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:update).and_return({ success: false })
    expect { survey_configuration.import(survey, survey.api_name, { id: survey.id, config: survey.config, agent: { api_name: @source_account.users.first.api_name } }) }.to raise_error(InstanceManagement::Exceptions::CustomException, 'Failed to create/update survey')
  end

  it "should import as failed if survey limit is exceeded" do
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:create).and_return({ limit_reached: true })
    expect { survey_configuration.import(nil, survey.api_name, { id: survey.id, config: survey.config, agent: { api_name: @source_account.users.first.api_name } }) }.to raise_error(InstanceManagement::Exceptions::ImportValidationException, "Reached the limit of #{Csat::Constants::MAX_SURVEY_LIMIT} surveys")
  end

  it "should import as failed if duplicate name is present" do
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:create).and_return({ duplicate_name: true })
    expect { survey_configuration.import(nil, survey.api_name, { id: survey.id, config: survey.config, agent: { api_name: @source_account.users.first.api_name } }) }.to raise_error(InstanceManagement::Exceptions::ImportValidationException, 'Survey with the same name already exists')
  end

  it "should generate correct internal url for survey" do
    internal_url = survey_configuration.internal_url(survey.send(:find_instance_configuration))
    expect(internal_url).to eq("/ws/#{survey.workspace_id}/a/admin/surveys/#{survey.id}/edit")
  end

  it "check return values when source and target questions might be empty" do
    expect(survey_configuration.map_question_ids(survey.config, {})).to be_nil
    expect(survey_configuration.map_question_ids({ question_details: { questions: nil } }, survey.config)).to be_truthy
    expect(survey_configuration.map_question_ids(survey.config, { question_details: {} })).to be_nil
  end

  it "scoper should return empty list when API call returns blank response" do
    allow_any_instance_of(Csat::SurveyService).to receive(:list).and_return({})
    expect(survey_configuration.scoper).to eql([])
  end

  it "scoper should return empty list if required flags are not enabled" do
    allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(false)
    expect(survey_configuration.scoper).to eql([])

    allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
    allow_any_instance_of(Account).to receive(:itsm_csat_survey_sandbox?).and_return(false)
    expect(survey_configuration.scoper).to eql([])
  end

  it "scoper should return empty list when API call returns empty survey list" do
    allow_any_instance_of(Csat::SurveyService).to receive(:list).and_return({ 'surveys' => [] })
    expect(survey_configuration.scoper).to eql([])
  end

  it "scoper should return empty list when API call returns string or empty response" do
    allow_any_instance_of(Csat::SurveyService).to receive(:list).and_return('Sample Error')
    expect(survey_configuration.scoper).to eql([])

    allow_any_instance_of(Csat::SurveyService).to receive(:list).and_return({})
    expect(survey_configuration.scoper).to eql([])
  end

  it "scoper should return list of survey objects when API call returns survey list" do
    survey_configuration.scoper.each do |survey|
      expect(survey.class).to eql(Dynamic::Csat::Survey)
    end
  end

  it "fetch_surveys should return list of survey objects when API call returns survey list when current user is not set" do
    current_user = User.current
    User.reset_current
    survey_configuration.fetch_surveys.each do |survey|
      expect(survey.class).to eql(Dynamic::Csat::Survey)
    end
    current_user.make_current
  end

  it "payload_with_user_privileges should reset current user when current user is not set" do
    current_user = User.current
    User.reset_current
    Csat::SurveySandboxService.call(action: :payload_with_user_privileges)
    expect(User.current).to be_nil
    current_user.make_current
  end

  it "fetch_surveys should not reset current user when current user is set" do
    @agent.make_current
    Csat::SurveySandboxService.call(action: :payload_with_user_privileges)
    expect(User.current.id).to eql(@agent.id)
  end

  it "fetch_surveys should return list of survey objects when API call returns surveys without survey_translation_info" do
    survey_without_translation = survey.config.dup
    survey_without_translation.delete('survey_translation_info')
    allow_any_instance_of(Csat::SurveyService).to receive(:list).and_return({ 'surveys' => [survey_without_translation] })
    survey_configuration.fetch_surveys.each do |survey|
      expect(survey.class).to eql(Dynamic::Csat::Survey)
    end
  end

  it "should return as such for clean method when there are no questions" do
    expect(survey_configuration.clean_survey_payload({})).to be_eql({})
    expect(survey_configuration.clean_survey_payload({ question_details: {} })).to be_eql({ question_details: {} }.with_indifferent_access)
  end

  it "should import successfully when language is non-default language" do
    api_name = survey.api_name.dup
    survey_configuration.find_config_by_api_name(api_name)
    survey_configuration.find_configs_by_api_names(api_name)
    survey_configuration.find_configs_by_api_names([api_name])
    survey_configuration.batch_populate_configurations([survey])
    status, _, _, _ = survey_configuration.import(survey, api_name, { id: survey.id, config: survey.config })
    expect(status).to be(InstanceManagement::ConfigSetItem.statuses[:completed])
  end

  it "should import successfully when survey has to be activated" do
    survey_configuration.batch_populate_configurations([survey])
    config_copy = survey.config.deep_dup
    config_copy['state'] = 'ACTIVE'
    api_name = survey.api_name.dup
    status, _, _, _ = survey_configuration.import(survey, api_name, { id: survey.id, config: config_copy })
    expect(status).to be(InstanceManagement::ConfigSetItem.statuses[:completed])
  end

  it "should raise exception when activation call fails" do
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:activate).and_return({ success: false })
    survey_configuration.batch_populate_configurations([survey])
    config_copy = survey.config.deep_dup
    config_copy['state'] = 'ACTIVE'
    api_name = survey.api_name.dup
    expect { survey_configuration.import(survey, api_name, { id: survey.id, config: config_copy }) }.to raise_error(InstanceManagement::Exceptions::CustomException)
  end

  it "should import successfully when survey does not exist in target account" do
    status, _, _, _ = survey_configuration.import(nil, survey.api_name, { id: survey.id, config: survey.config })
    expect(status).to be(InstanceManagement::ConfigSetItem.statuses[:completed])
  end

  it "should import translation successfully when all api calls succeed" do
    survey_configuration.import_translations(survey.config, survey.config)
  end

  it "should perform state change successfully when source is DRAFT and target is ACTIVE" do
    source_config = survey.config.deep_dup
    target_config = survey.config.deep_dup

    source_config['state'] = 'DRAFT'
    target_config['state'] = 'ACTIVE'

    expect(survey_configuration.get_target_survey_state(source_config, target_config)).to eql('PAUSE')
  end

  it "should perform state change successfully when source is ACTIVE and target is PAUSE" do
    source_config = survey.config.deep_dup
    target_config = survey.config.deep_dup

    source_config['state'] = 'ACTIVE'
    target_config['state'] = 'PAUSE'

    expect(survey_configuration.get_target_survey_state(source_config, target_config)).to eql('ACTIVE')
  end

  it "should perform state change successfully when source is DRAFT and target is PAUSE" do
    source_config = survey.config.deep_dup
    target_config = survey.config.deep_dup

    source_config['state'] = 'DRAFT'
    target_config['state'] = 'PAUSE'

    expect(survey_configuration.get_target_survey_state(source_config, target_config)).to eql('PAUSE')
  end

  it "should set product meta for target survey if source has product meta" do
    source_config = survey.config.deep_dup
    target_config = survey.config.deep_dup
    survey_id = Time.now.to_i.to_s
    source_config['meta']['product_meta'] = { survey_id: survey_id }
    survey_configuration.set_product_meta(source_config, target_config)
    expect(target_config[:meta][:product_meta][:survey_id]).to eql(survey_id)
  end

  it "should not set user for target survey if current user is not set" do
    allow(User).to receive(:current).and_return(nil)
    target_config = survey.config.deep_dup
    survey_configuration.set_version_user_details(target_config)
    expect(target_config[:meta][:created_by]).to be_nil
    expect(target_config[:meta][:updated_by]).to be_nil
  end

  it "should perform state change successfully when source is DRAFT and target has not been created yet" do
    source_config = survey.config.deep_dup
    source_config['state'] = 'DRAFT'

    expect(survey_configuration.get_target_survey_state(source_config, nil)).to be_nil
  end

  it "should import translation successfully source link is not present" do
    source_config = survey.config.dup
    source_config['survey_translation_info'][0]['link'] = nil
    survey_configuration.import_translations(survey.config, source_config)
  end

  it "should return partially_completed status when add api call does not succeed" do
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:import_translation).and_return({ success: false })
    expect { survey_configuration.import_translations(survey.config, { 'id': survey.id }) }.to raise_error(InstanceManagement::Exceptions::CustomRetryException)
  end

  it "should raise exception when import api call does not succeed" do
    allow_any_instance_of(Csat::SurveySandboxService).to receive(:import_translation).and_return({ success: false })
    new_survey_config = survey.config.deep_dup
    new_survey_config['survey_translation_info'][0]['is_enabled'] = !new_survey_config['survey_translation_info'][0]['is_enabled']
    expect { survey_configuration.import_translations(survey.config, new_survey_config) }.to raise_error(InstanceManagement::Exceptions::CustomRetryException)
  end

  private

  def survey
    config = survey_created['data']['payload']['survey']
    config['updated_by'] = @source_account.users.first.id
    Dynamic::Csat::Survey.new(id: config['id'], config: config.with_indifferent_access)
  end

  def expected_keys
    %i[id api_name config workspace_id]
  end

  def successful_import_model
    new_model_data_from_source
  end

  def new_model_data_from_source
    survey.populate_configuration
    survey
  end

  def model_for_api_name(name = nil)
    model = survey
    model.config['name'] = name if name.present?
    model
  end

  def api_name_value(model)
    model.api_name
  end

  def update_api_name_attribute(model) end

  def fetch_model_with_api_name(model)
    model_for_api_name
  end

  def expect_api_name_result(target_model_hash, source_model_hash)
    expect(target_model_hash['api_name']).to eql(source_model_hash['api_name'])
  end

  def model_with_same_name(name)
    # platform ensures that no two surveys share the same api_name
  end

  def api_name_attribute
    :api_name
  end
end
