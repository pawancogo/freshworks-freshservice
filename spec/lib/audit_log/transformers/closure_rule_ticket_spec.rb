# frozen_string_literal: true

require 'spec_helper'
load 'support/audit_log/closure_rules_helper.rb'

describe AuditLog::Transformers::ClosureRuleTicket do
  let(:klass) { AuditLog::Transformers::ClosureRuleTicket }

  describe '#ClosureRuleTicket update ticket rules' do
    it 'humanizes the Enabled "Time entry is added"' do
      hypertrail_response = make_hypertrail_response_time_entry_added
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_time_tracker")), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_time_tracker"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled Time entry"' do
      hypertrail_response = make_hypertrail_response_time_entry_disabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_time_tracker")), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_time_tracker"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Enabled Associated tasks are completed' do
      hypertrail_response = make_hypertrail_response_associated_tasks_enabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_incompleted_tasks")), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_incompleted_tasks"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled Associated tasks are completed' do
      hypertrail_response = make_hypertrail_response_associated_tasks_disabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_incompleted_tasks")), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_incompleted_tasks"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Enabled “Child cases are” and set condition as “Child cases are Either closed or resolved”' do
      hypertrail_response = make_hypertrail_response_child_tasks_closed_or_resolved_enabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_enabled_closed_or_resolved'), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_enabled_closed_or_resolved')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Modified “Child cases are Closed” to “Child cases are Either closed or resolved”' do
      hypertrail_response = make_hypertrail_response_child_tasks_modified_to_resolve
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_modified_to_resolved'), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_modified_to_resolved')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Modified “Child cases are Closed” to “Child cases are Either closed or resolved” closed' do
      hypertrail_response = make_hypertrail_response_child_tasks_modified_to_close
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_modified_to_closed'), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_modified_to_closed')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled “Child cases conditions”' do
      hypertrail_response = make_hypertrail_response_child_tasks_disabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.disabled'), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.disabled')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Disabled “Child cases conditions” for ticket closed conditions' do
      hypertrail_response = make_hypertrail_response_remove_closed_conditions
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.disabled'), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.disabled')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the enabled child cases closed' do
      hypertrail_response = make_hypertrail_response_child_tasks_closed_enabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_closed_enabled'), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_closed_enabled')]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the enable resolution note' do
      hypertrail_response = make_hypertrail_response_resolution_enabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_resolution")), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_resolution"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the disable resolution note' do
      hypertrail_response = make_hypertrail_response_resolution_disabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_resolution")), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_resolution"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the enable incident report' do
      hypertrail_response = make_hypertrail_response_incident_report_enabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_post_incident_report_is_published")), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_post_incident_report_is_published"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the disable incident report' do
      hypertrail_response = make_hypertrail_response_incident_report_disabled
      ticket_condition = get_ticket_condition('request')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'request'), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_post_incident_report_is_published")), set_modified_translation_string("#{ticket_condition}.to_resolve", 'request'), t('disabled_attribute', attribute_name: I18n.t("closure_rules.check_post_incident_report_is_published"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Time entry added for only close condition' do
      hypertrail_response = make_hypertrail_ticket_response_close_time_entry
      ticket_condition = get_ticket_condition('incident')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'incident'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_time_tracker"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the Time entry added for only resolve condition' do
      hypertrail_response = make_hypertrail_ticket_response_close_time_resolve
      ticket_condition = get_ticket_condition('incident')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_resolve", 'incident'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_time_tracker"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end

    it 'check if alert key is skipped' do
      hypertrail_response = make_hypertrail_ticket_response_alert_key_skipped
      ticket_condition = get_ticket_condition('incident')
      expected_response = [set_modified_translation_string("#{ticket_condition}.to_close", 'incident'), t('enabled_attribute', attribute_name: I18n.t("closure_rules.check_ticket_incompleted_tasks"))]
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end
  end
end

describe AuditLog::Transformers::Config do
  let(:klass) { AuditLog::Transformers::Config }

  it 'returns object_name of the ticket transformer' do
    hypertrail_response = make_hypertrail_response_time_entry_added
    expected_response = I18n.t('audit_log.transformer.object_name.closure_rules_ticket')
    transformed = klass.new(hypertrail_response, {}).object_name(hypertrail_response[:properties])
    expect(transformed).to eq(expected_response)
  end
end
