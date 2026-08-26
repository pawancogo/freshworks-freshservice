# frozen_string_literal: true

require 'spec_helper'
load 'support/audit_log/closure_rules_helper.rb'

describe AuditLog::Transformers::ClosureRuleProblem do
  let(:klass) { AuditLog::Transformers::ClosureRuleProblem }

  describe '#ClosureRuleProblem update problem rules' do
    it 'humanizes the Enabled "Time entry is added"' do
      hypertrail_response = make_hypertrail_response_problem_time_entry_added
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_problem_time_tracker"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled Time entry"' do
      hypertrail_response = make_hypertrail_response_problem_time_entry_disabled
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_problem_time_tracker"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Enabled Associated tasks are completed' do
      hypertrail_response = make_hypertrail_response_problem_incomplete_tasks_enabled
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_problem_incompleted_tasks"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled Associated tasks are completed' do
      hypertrail_response = make_hypertrail_response_problem_incomplete_tasks_disabled
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_problem_incompleted_tasks"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Enabled analysis completed' do
      hypertrail_response = make_hypertrail_problem_analysis_completed_enabled
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_analysis_completed"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled analysis completed' do
      hypertrail_response = make_hypertrail_problem_analysis_completed_disabled
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_analysis_completed"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Enabled workaround / Solution is added' do
      hypertrail_response = make_hypertrail_problem_workaround_enabled
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_workaround_or_solution_added"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled workaround / Solution is added' do
      hypertrail_response = make_hypertrail_problem_workaround_disabled
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_workaround_or_solution_added"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Modified “Associated incidents are Either resolved or closed” to “Associated incidents are Closed”' do
      hypertrail_response = make_hypertrail_problem_modify_incident
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_modified_to_closed')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Modified  “Associated incidents are Closed” to “Associated incidents are Either resolved or closed”' do
      hypertrail_response = make_hypertrail_problem_modify_closed_to_resolved
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_modified_resolved')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Modified  “Associated incidents are Closed” to “Associated incidents are closed”' do
      hypertrail_response = make_hypertrail_problem_enable_incidents_closed
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_enabled_resolved')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled “Associated incidents are” and set condition as “Closed”' do
      hypertrail_response = make_hypertrail_problem_disable_incident_closed
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_disabled')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled “Associated incidents are” and set condition as “Closed” for closed or resolved' do
      hypertrail_response = make_hypertrail_problem_disable_incident_closed_or_resolved
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_disabled')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Enabled “Associated incidents are” and set condition as “Closed”' do
      hypertrail_response = make_hypertrail_problem_enable_incident_closed
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_enabled_closed')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Time entry added for only close condition' do
      hypertrail_response = make_hypertrail_problem_response_close_time_entry
      expected_response = [ I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close")), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_problem_time_tracker"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end
  end
end

describe AuditLog::Transformers::Config do
  let(:klass) { AuditLog::Transformers::Config }

  it 'returns object_name of the ticket transformer' do
    hypertrail_response = make_hypertrail_response_problem_time_entry_added
    expected_response = I18n.t('audit_log.transformer.object_name.closure_rules_problem')
    transformed = klass.new(hypertrail_response, {}).object_name(hypertrail_response[:properties])
    expect(transformed).to eq(expected_response)
  end
end
