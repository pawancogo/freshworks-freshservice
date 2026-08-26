# frozen_string_literal: true

require_relative '../../spec_helper'

# ConditionEvaluator + ActionEvaluator pipeline for Ticket, Change, and Problem
# with validation action (rule[:validation] = true) vs without validation action (rule[:validation] = false).
# Validation rule shape matches DB: action_data.action has only { "name": [message_text], "property": "message" },
# condition_data.all can be null (see business_rules.rule_data).
RSpec.describe 'Form validation action', type: :integration do
  let(:user_states) { { current_user: { id: 1 } } }
  let(:options) { { form_type: :new_form } }

  def run_pipeline(current_state, saved_state, field_states, rules)
    cond_eval = ItilBusinessRule::Executor::ConditionEvaluator::Base.new(
      current_state, field_states, user_states, options
    )
    cond_eval.run_rules(rules)
    action_eval = ItilBusinessRule::Executor::ActionEvaluator::Base.new(
      saved_state, current_state, field_states, options
    )
    action_eval.execute
  end

  # Validation rule: action is only the error message (name = message text, property = 'message').
  # Mirrors rule_data: {"action_data": {"action": [{"name": ["!!! Oops !!!!"], "property": "message"}]}, "condition_data": {"all": null}}
  def rule_with_validation(message: '!!! Oops !!!!')
    {
      condition: { 'all' => nil },
      action: { 'action' => [{ 'name' => [message], 'property' => 'message' }] },
      reverse: false,
      validation: true
    }
  end

  def rule_without_validation(field_name: 'description_html', property: 'mandate')
    {
      condition: { 'all' => [] },
      action: { 'action' => [{ 'name' => [field_name], 'property' => property }] },
      reverse: false,
      validation: false
    }
  end

  # Rule that mandates multiple fields (e.g. group_id and a custom text field)
  def rule_without_validation_mandate_fields(field_names)
    {
      condition: { 'all' => [] },
      action: { 'action' => field_names.map { |f| { 'name' => [f], 'property' => 'mandate' } } },
      reverse: false,
      validation: false
    }
  end

  shared_examples 'with validation action' do |module_name|
    it "records validation error (message action only) for #{module_name}" do
      message_text = '!!! Oops !!!!'
      current_state = { 'status' => 1 }
      saved_state = current_state.dup
      field_states = {}
      rules = [rule_with_validation(message: message_text)]

      response = run_pipeline(current_state, saved_state, field_states, rules)

      # Error shows the message from action name (field_display_name in validation_error_entry)
      expect(response[:errors]).to include(
        a_hash_including(error_type: :validation, field_display_name: message_text)
      )
    end

    # End-to-end: validation error message flows from rule → condition evaluator → action evaluator → response
    it "returns validation error message in response errors (e2e) for #{module_name}" do
      message_text = 'Please fix this before submitting.'
      current_state = { 'status' => 1 }
      saved_state = current_state.dup
      field_states = {}
      rules = [rule_with_validation(message: message_text)]

      response = run_pipeline(current_state, saved_state, field_states, rules)

      expect(response).to be_a(Hash)
      expect(response).to have_key(:errors)
      expect(response[:errors].size).to eq(1)
      err = response[:errors].first
      expect(err[:error_type]).to eq(:validation)
      expect(err[:field_display_name]).to eq(message_text)
      expect(err[:field_label]).to be_nil
      expect(err[:disabled_br_action]).to eq(false)
    end

    it "returns multiple validation error messages when multiple validation rules match (e2e) for #{module_name}" do
      msg1 = 'First error'
      msg2 = 'Second error'
      current_state = { 'status' => 1 }
      saved_state = current_state.dup
      field_states = {}
      rules = [
        rule_with_validation(message: msg1),
        rule_with_validation(message: msg2)
      ]

      response = run_pipeline(current_state, saved_state, field_states, rules)

      validation_errors = response[:errors].select { |e| e[:error_type] == :validation }
      expect(validation_errors.size).to eq(2)
      expect(validation_errors.map { |e| e[:field_display_name] }).to eq([msg1, msg2])
    end

    it "escapes single quotes in validation error message (e2e) for #{module_name}" do
      message_text = "Don't leave this empty"
      current_state = { 'status' => 1 }
      saved_state = current_state.dup
      field_states = {}
      rules = [rule_with_validation(message: message_text)]

      response = run_pipeline(current_state, saved_state, field_states, rules)

      err = response[:errors].first
      expect(err[:field_display_name]).to eq('Don&#39;t leave this empty')
    end
  end

  shared_examples 'without validation action' do |module_name|
    it "applies field action only (no validation error entry) for #{module_name}" do
      field_key = 'description_html'
      current_state = { 'status' => 1, field_key => nil }
      saved_state = current_state.dup
      field_states = { field_key => { mandatory: false, display_name: field_key.titleize, label: field_key } }
      rules = [rule_without_validation(field_name: field_key)]

      response = run_pipeline(current_state, saved_state, field_states, rules)

      validation_errors = response[:errors].select { |e| e[:error_type] == :validation }
      expect(validation_errors).to be_empty
      expect(field_states[field_key][:mandatory]).to be true
    end

    it "mandates group field and one custom text field for #{module_name}" do
      group_key = 'group_id'
      custom_text_key = 'cf_custom_text_1'
      current_state = { 'status' => 1, group_key => nil, custom_text_key => nil }
      saved_state = current_state.dup
      field_states = {
        group_key => { mandatory: false, display_name: 'Group', label: 'group_id' },
        custom_text_key => { mandatory: false, display_name: 'Custom Text', label: custom_text_key }
      }
      rules = [rule_without_validation_mandate_fields([group_key, custom_text_key])]

      response = run_pipeline(current_state, saved_state, field_states, rules)

      validation_errors = response[:errors].select { |e| e[:error_type] == :validation }
      expect(validation_errors).to be_empty
      expect(field_states[group_key][:mandatory]).to be true
      expect(field_states[custom_text_key][:mandatory]).to be true
    end
  end

  describe 'Ticket' do
    include_examples 'with validation action', 'Ticket'
    include_examples 'without validation action', 'Ticket'
  end

  describe 'Change' do
    include_examples 'with validation action', 'Change'
    include_examples 'without validation action', 'Change'
  end

  describe 'Problem' do
    include_examples 'with validation action', 'Problem'
    include_examples 'without validation action', 'Problem'
  end
end
