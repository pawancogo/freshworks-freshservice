# frozen_string_literal: true

require_relative '../../../spec_helper'

RISK_SPEC_C = ::Change::RiskManagement::Constants

RSpec.describe Change::RiskManagement::FilterComponentSourceData, type: :service do
  let(:service) { described_class.new(params: { modules: %w[change] }) }

  describe '#load_field_choices' do
    let(:user_one) { instance_double(User, id: 101, name: 'Full Name', name_with_suffix: 'Deact Name') }
    let(:agent_row) { instance_double(Agent, user_id: 101, user: user_one) }
    let(:default_agent_field) do
      instance_double(Itil::ChangeField, field_type: 'default_agent', field_name: 'owner_id')
    end

    it 'uses field.choices_hash for change module non-agent fields' do
      field = instance_double(Itil::ChangeField, field_type: 'custom_dropdown', field_name: 'category')
      allow(field).to receive(:choices_hash).with(false).and_return({ 'x' => 'y' })
      expect(service.send(:load_field_choices, field, RISK_SPEC_C::CHANGE, false)).to eq({ 'x' => 'y' })
    end

    context 'when field is default_agent (Change Agent / owner_id)' do
      it 'returns active IT agents for the respective IT workspace only when not global' do
        allow(Agent).to receive(:exclude_ba_agents).with([101]).and_return([101])
        ws = instance_double(Workspace, global_workspace?: false)
        allow(Workspace).to receive(:current).and_return(ws)
        allow(ws).to receive(:agents_from_cache).and_return([agent_row])

        result = service.send(:load_field_choices, default_agent_field, RISK_SPEC_C::CHANGE, false)
        expect(result).to eq(101 => 'Deact Name')
        expect(ws).to have_received(:agents_from_cache)
      end

      it 'returns active IT agents from all visible IT workspaces when global (union, deduped by user_id)' do
        global_ws = instance_double(Workspace, global_workspace?: true)
        it_ws_a = instance_double(Workspace, non_global_it_like_template?: true)
        it_ws_b = instance_double(Workspace, non_global_it_like_template?: true)
        biz_ws = instance_double(Workspace, non_global_it_like_template?: false)
        user_dup = instance_double(User, id: 202, name: 'U2', name_with_suffix: 'U2')
        agent_dup = instance_double(Agent, user_id: 202, user: user_dup)

        allow(Agent).to receive(:exclude_ba_agents).with([101, 202]).and_return([101, 202])
        allow(Workspace).to receive(:current).and_return(global_ws)
        workspaces = double('workspaces_relation', visible: [it_ws_a, biz_ws, it_ws_b])
        acct = instance_double(Account, workspaces: workspaces)
        allow(Account).to receive(:current).and_return(acct)
        allow(it_ws_a).to receive(:agents_from_cache).and_return([agent_row])
        allow(it_ws_b).to receive(:agents_from_cache).and_return([agent_dup, agent_dup])

        result = service.send(:load_field_choices, default_agent_field, RISK_SPEC_C::CHANGE, false)
        expect(result).to eq(101 => 'Deact Name', 202 => 'U2')
        expect(biz_ws).not_to receive(:agents_from_cache)
      end

      it 'excludes business agents (license_type not it_agent)' do
        allow(Agent).to receive(:exclude_ba_agents).with([101, 303]).and_return([101])
        biz_user = instance_double(User, id: 303, name: 'Biz', name_with_suffix: 'Biz')
        biz_agent = instance_double(Agent, user_id: 303, user: biz_user)
        ws = instance_double(Workspace, global_workspace?: false)
        allow(Workspace).to receive(:current).and_return(ws)
        allow(ws).to receive(:agents_from_cache).and_return([agent_row, biz_agent])

        result = service.send(:load_field_choices, default_agent_field, RISK_SPEC_C::CHANGE, false)
        expect(result).to eq(101 => 'Deact Name')
        expect(result).not_to have_key(303)
      end
    end
  end

  describe '#alter_nested_field_data' do
    it 'sets category to properties on nested level rows (dep2/dep3) so they survive expand_change_into_three_modules' do
      rows = [
        { name: 'dep2_test', label: 'Level 2', ignore_action: true, choices: {} },
        { name: 'dep3_test', label: 'Level 3', field_type: 'custom_dropdown', choices: {} }
      ]
      service.send(:alter_nested_field_data, rows)
      expect(rows).to all(include(category: RISK_SPEC_C::CATEGORY_PROPERTIES))
    end
  end

  describe '#boolean_true_false_choices' do
    it 'uses localized title-cased True/False labels for checkbox RHS (e.g. wf_blackout_window)' do
      expect(service.send(:boolean_true_false_choices)).to eq(
        'true' => I18n.t('change_risk_management.choices.boolean.true'),
        'false' => I18n.t('change_risk_management.choices.boolean.false')
      )
    end
  end

  describe '#boolean_yes_no_choices' do
    it 'uses localized Yes/No labels' do
      expect(service.send(:boolean_yes_no_choices)).to eq(
        'true' => I18n.t('change_risk_management.choices.boolean.yes'),
        'false' => I18n.t('change_risk_management.choices.boolean.no')
      )
    end
  end

  describe '#profile_true_not_true_choices' do
    it 'uses localized true / not true labels' do
      expect(service.send(:profile_true_not_true_choices)).to eq(
        'true' => I18n.t('change_risk_management.choices.boolean_true_not_true.true'),
        'false' => I18n.t('change_risk_management.choices.boolean_true_not_true.false')
      )
    end
  end

  describe '#profile_attachment_included_choices' do
    it 'uses localized included / not included labels' do
      expect(service.send(:profile_attachment_included_choices)).to eq(
        'true' => I18n.t('change_risk_management.choices.attachment.included'),
        'false' => I18n.t('change_risk_management.choices.attachment.not_included')
      )
    end
  end

  describe '#risk_assessment_label' do
    it 'uses policy_fields under default policy context' do
      expect(service.send(:risk_assessment_label, 'wf_maintenance_window_present')).to eq(
        I18n.t('change_risk_management.policy_fields.wf_maintenance_window_present')
      )
    end

    it 'uses fields under profile context for CSV copy' do
      profile_service = described_class.new(params: { modules: %w[change], context_type: 'profile' })
      expect(profile_service.send(:risk_assessment_label, 'wf_maintenance_window_present')).to eq(
        I18n.t('change_risk_management.fields.wf_maintenance_window_present')
      )
    end
  end

  describe '#filter_and_group_choices' do
    it 'places nested parent and uncategorized sibling rows in properties for default (policy) context' do
      choices = [
        { name: 'dep1_test', category: RISK_SPEC_C::CATEGORY_PROPERTIES, field_type: 'nested_field' },
        { name: 'dep2_test', field_type: 'custom_dropdown', ignore_action: true, choices: {} }
      ]
      properties, planning, calendar = service.send(:filter_and_group_choices, choices)
      expect(properties.map { |c| c[:name] }).to eq(%w[dep1_test dep2_test])
      expect(planning).to eq([])
      expect(calendar).to eq([])
    end

    it 'includes nested child rows after alter_nested_field_data assigns category' do
      nested_rows = [{ name: 'dep2_test', field_type: 'custom_dropdown', ignore_action: true, choices: {} }]
      service.send(:alter_nested_field_data, nested_rows)
      choices = [
        { name: 'dep1_test', category: RISK_SPEC_C::CATEGORY_PROPERTIES, field_type: 'nested_field' },
        nested_rows.first
      ]
      properties, = service.send(:filter_and_group_choices, choices)
      expect(properties.map { |c| c[:name] }).to contain_exactly('dep1_test', 'dep2_test')
    end

    it 'groups calendar choices when allowed for expand' do
      choices = [
        { name: 'wf_maintenance_window_present', category: RISK_SPEC_C::CATEGORY_CALENDAR, field_type: 'custom_checkbox' }
      ]
      _props, _planning, calendar = service.send(:filter_and_group_choices, choices)
      expect(calendar.map { |c| c[:name] }).to eq(['wf_maintenance_window_present'])
    end

    it 'drops calendar fields not in the policy narrow allowlist under policy context' do
      policy_service = described_class.new(params: { modules: %w[change], context_type: 'policy' })
      choices = [
        { name: 'maintenance_window_breached', category: RISK_SPEC_C::CATEGORY_CALENDAR, field_type: 'custom_checkbox' }
      ]
      _props, _planning, calendar = policy_service.send(:filter_and_group_choices, choices)
      expect(calendar).to eq([])
    end

    it 'drops properties on denylist under profile context' do
      profile_service = described_class.new(params: { modules: %w[change], context_type: 'profile' })
      choices = [{ name: 'status', category: RISK_SPEC_C::CATEGORY_PROPERTIES, field_type: 'custom_dropdown' }]
      properties, = profile_service.send(:filter_and_group_choices, choices)
      expect(properties).to eq([])
    end
  end

  describe '#strip_change_risk_filter_date_choices_pending_ui!' do
    let(:policy_svc) { described_class.new(params: { modules: %w[change], context_type: 'policy' }) }
    let(:profile_svc) { described_class.new(params: { modules: %w[change], context_type: 'profile' }) }

    def change_row_names(svc, choice_rows)
      response = [{ name: RISK_SPEC_C::CHANGE, choices: choice_rows }]
      svc.send(:strip_change_risk_filter_date_choices_pending_ui!, response)
      response.first[:choices].map { |c| (c[:name] || c['name']).to_s }
    end

    it 'leaves rows whose dom_type is not date' do
      rows = [
        { name: 'planned_start_date', dom_type: 'text', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
        { name: 'subject', dom_type: 'text', category: RISK_SPEC_C::CATEGORY_PROPERTIES }
      ]
      expect(change_row_names(policy_svc, rows)).to eq(%w[planned_start_date subject])
    end

    it 'strips every dom_type date row for policy and profile alike' do
      rows = [
        { name: 'planned_start_date', dom_type: 'date', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
        { name: 'planned_end_date', 'dom_type' => 'date', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
        { name: 'cf_review', dom_type: 'date', category: RISK_SPEC_C::CATEGORY_PROPERTIES, field_type: 'custom_date' },
        { name: 'created_at', dom_type: 'date', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
        { name: 'subject', dom_type: 'date', category: RISK_SPEC_C::CATEGORY_PROPERTIES }
      ]
      expect(change_row_names(policy_svc, rows)).to eq([])
      expect(change_row_names(profile_svc, rows)).to eq([])
    end

    it 'strips dom_type date rows but keeps non-date rows (policy and profile)' do
      rows = [
        { name: 'subject', dom_type: 'text', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
        { name: 'created_at', dom_type: 'date', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
        { name: 'planned_start_date', dom_type: 'date', category: RISK_SPEC_C::CATEGORY_PROPERTIES }
      ]
      expect(change_row_names(policy_svc, rows)).to eq(%w[subject])
      expect(change_row_names(profile_svc, rows)).to eq(%w[subject])
    end

    it 'ignores non-change modules and blank choice lists' do
      response = [
        { name: 'requester', choices: [{ name: 'x', dom_type: 'date' }] },
        { name: RISK_SPEC_C::CHANGE, choices: nil }
      ]
      policy_svc.send(:strip_change_risk_filter_date_choices_pending_ui!, response)
      expect(response[0][:choices].size).to eq(1)
      expect(response[1][:choices]).to be_nil
    end

    it 'returns the same response object' do
      response = [{ name: RISK_SPEC_C::CHANGE, choices: [] }]
      expect(policy_svc.send(:strip_change_risk_filter_date_choices_pending_ui!, response)).to be(response)
    end

    it 'no-ops on an empty response array' do
      expect { policy_svc.send(:strip_change_risk_filter_date_choices_pending_ui!, []) }.not_to raise_error
    end

    it 'skips assigning when change choices is an empty array' do
      response = [{ name: RISK_SPEC_C::CHANGE, choices: [] }]
      policy_svc.send(:strip_change_risk_filter_date_choices_pending_ui!, response)
      expect(response.first[:choices]).to eq([])
    end

    it 'matches the change module when the module hash uses a string name key' do
      response = [{ 'name' => RISK_SPEC_C::CHANGE, choices: [{ name: 'd', dom_type: 'date' }] }]
      policy_svc.send(:strip_change_risk_filter_date_choices_pending_ui!, response)
      expect(response.first[:choices]).to eq([])
    end

    it 'reads choices from string key when symbol :choices is absent' do
      response = [{ name: RISK_SPEC_C::CHANGE, 'choices' => [{ name: 'd', 'dom_type' => 'date' }, { name: 'k', dom_type: 'text' }] }]
      policy_svc.send(:strip_change_risk_filter_date_choices_pending_ui!, response)
      remaining = response.first[:choices] || response.first['choices']
      expect(remaining.map { |c| (c[:name] || c['name']).to_s }).to eq(%w[k])
    end

    it 'keeps rows when dom_type is blank or non-date including symbol dom_type' do
      rows = [
        { name: 'no_dom', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
        { name: 'blank_dom', dom_type: '', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
        { name: 'sym_text', dom_type: :text, category: RISK_SPEC_C::CATEGORY_PROPERTIES }
      ]
      expect(change_row_names(policy_svc, rows)).to eq(%w[no_dom blank_dom sym_text])
    end

    it 'strips when dom_type is the symbol :date' do
      rows = [{ name: 'd', dom_type: :date, category: RISK_SPEC_C::CATEGORY_PROPERTIES }]
      expect(change_row_names(policy_svc, rows)).to eq([])
    end

    it 'processes only the change module when multiple modules are present' do
      response = [
        { name: 'requester', choices: [{ name: 'r1', dom_type: 'date' }] },
        { name: RISK_SPEC_C::CHANGE, choices: [{ name: 'c1', dom_type: 'date' }, { name: 'c2', dom_type: 'text' }] }
      ]
      policy_svc.send(:strip_change_risk_filter_date_choices_pending_ui!, response)
      expect(response[0][:choices].map { |c| c[:name] }).to eq(%w[r1])
      expect(response[1][:choices].map { |c| c[:name] }).to eq(%w[c2])
    end

    it 'with strip applied first, profile filter_and_group_choices leaves only non-date properties' do
      profile_service = described_class.new(params: { modules: %w[change], context_type: 'profile' })
      choices = [
        { name: 'subject', category: RISK_SPEC_C::CATEGORY_PROPERTIES, dom_type: 'text' },
        { name: 'planned_start_date', category: RISK_SPEC_C::CATEGORY_PROPERTIES, dom_type: 'date', field_type: 'default_planned_start_date' },
        { name: 'planned_end_date', category: RISK_SPEC_C::CATEGORY_PROPERTIES, dom_type: 'date', field_type: 'default_planned_end_date' },
        { name: 'cf_review', category: RISK_SPEC_C::CATEGORY_PROPERTIES, dom_type: 'date', field_type: 'custom_date' },
        { name: 'created_at', category: RISK_SPEC_C::CATEGORY_PROPERTIES, dom_type: 'date', field_type: 'custom_date' }
      ]
      response = [{ name: RISK_SPEC_C::CHANGE, choices: choices }]
      profile_service.send(:strip_change_risk_filter_date_choices_pending_ui!, response)
      properties, = profile_service.send(:filter_and_group_choices, response.first[:choices])
      expect(properties.map { |c| c[:name] }).to eq(%w[subject])
    end
  end

  describe '#populate_response' do
    it 'runs strip_change_risk_filter_date_choices_pending_ui! on @response after after_populate and before expand' do
      svc = described_class.new(params: { modules: %w[change] })
      built = [
        {
          name: RISK_SPEC_C::CHANGE,
          choices: [
            { name: 'date_field', dom_type: 'date', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
            { name: 'text_field', dom_type: 'text', category: RISK_SPEC_C::CATEGORY_PROPERTIES }
          ]
        }
      ]
      allow(svc).to receive(:filter_component_source_data).and_return(built)
      allow(svc).to receive(:add_narrow_policy_risk_assessment_fields)
      strat = instance_double(Change::RiskManagement::FieldStrategies::PolicyStrategy, include_risk_assessment_fields?: false)
      allow(strat).to receive(:after_populate) { |response| response }
      allow(svc).to receive(:strategy).and_return(strat)
      allow(svc).to receive(:expand_change_into_three_modules) do |response_arg|
        names = response_arg.first[:choices].map { |c| c[:name] }
        expect(names).to eq(%w[text_field])
        :expand_return_value
      end

      expect(svc.send(:populate_response)).to eq(:expand_return_value)
    end
  end

  describe '#get_i18_path' do
    it 'uses planning fields path for change analysis fields' do
      field = instance_double(Itil::ChangeAnalysisField, type: 'Itil::ChangeAnalysisField')
      expect(service.send(:get_i18_path, field)).to eq('change_planning_fields.fields')
    end

    it 'uses change fields path for standard change fields' do
      field = instance_double(Itil::ChangeField, type: 'Itil::ChangeField')
      expect(service.send(:get_i18_path, field)).to eq('change_fields.fields')
    end
  end

  describe '#determine_field_category' do
    it 'returns planning for analysis fields' do
      field = instance_double(Itil::ChangeAnalysisField, type: 'Itil::ChangeAnalysisField')
      expect(service.send(:determine_field_category, field)).to eq(RISK_SPEC_C::CATEGORY_PLANNING)
    end

    it 'returns properties for other field types' do
      field = instance_double(Itil::ChangeField, type: 'Itil::ChangeField')
      expect(service.send(:determine_field_category, field)).to eq(RISK_SPEC_C::CATEGORY_PROPERTIES)
    end
  end

  describe '#dom_type_for_ui' do
    it 'returns blank values unchanged' do
      expect(service.send(:dom_type_for_ui, nil)).to be_nil
      expect(service.send(:dom_type_for_ui, '')).to eq('')
    end

    it 'returns supported dom types unchanged' do
      expect(service.send(:dom_type_for_ui, 'checkbox')).to eq('checkbox')
    end

    it 'maps known unsupported dom types' do
      expect(service.send(:dom_type_for_ui, 'html_paragraph')).to eq('paragraph')
    end

    it 'falls back to the original dom_type when unmapped' do
      expect(service.send(:dom_type_for_ui, 'unknown_dom')).to eq('unknown_dom')
    end
  end

  describe '#alter_field_data' do
    let(:field) do
      instance_double(
        Itil::ChangeField,
        type: 'Itil::ChangeField'
      )
    end

    it 'fills type, category, dom_type, and label' do
      fd = { name: 'subject', label: 'Subject', dom_type: 'html_paragraph' }
      service.send(:alter_field_data, field, fd)
      expect(fd[:type]).to eq('Itil::ChangeField')
      expect(fd[:category]).to eq(RISK_SPEC_C::CATEGORY_PROPERTIES)
      expect(fd[:dom_type]).to eq('paragraph')
      expect(fd[:label]).to be_present
    end

    it 'resolves planning impact label from change_risk_management.fields.change_impact_description' do
      fd = { name: 'change_impact', label: 'Fallback', dom_type: 'text' }
      planning_field = instance_double(Itil::ChangeField, type: 'Itil::ChangeAnalysisField')
      expect(service).to receive(:change_risk_field_label).with(
        'change_impact_description', default_for_fields: 'Fallback'
      ).and_call_original
      service.send(:alter_field_data, planning_field, fd)
      expect(fd[:name]).to eq('change_impact_description')
    end

    it "maps the default_requester form field (field name 'email') to requester_id for change risk filter metadata" do
      fd = { name: 'email', label: 'Requester', dom_type: 'requester' }
      expect(service).to receive(:change_risk_field_label).with(
        'requester_id', default_for_fields: 'Requester'
      ).and_call_original
      service.send(:alter_field_data, field, fd)
      expect(fd[:name]).to eq('requester_id')
    end
  end

  describe '#change_risk_field_label' do
    let(:profile_service) { described_class.new(params: { modules: %w[change], context_type: 'profile' }) }
    let(:policy_service) { described_class.new(params: { modules: %w[change], context_type: 'policy' }) }

    it 'in profile context calls fields i18n only when default_for_fields is :__use_i18n_only__' do
      expect(I18n).to receive(:t).with("#{RISK_SPEC_C::I18N_PREFIX}.fields.custom_key_xyz").and_return('fields_only')
      expect(profile_service.send(:change_risk_field_label, 'custom_key_xyz')).to eq('fields_only')
    end

    it 'in profile context passes default to fields i18n when default_for_fields is a string' do
      expect(I18n).to receive(:t).with(
        "#{RISK_SPEC_C::I18N_PREFIX}.fields.other_key",
        default: 'Human label'
      ).and_return('Resolved')
      expect(profile_service.send(:change_risk_field_label, 'other_key', default_for_fields: 'Human label')).to eq('Resolved')
    end

    it 'in policy context looks up policy_fields with fields translation as default' do
      expect(I18n).to receive(:t).with("#{RISK_SPEC_C::I18N_PREFIX}.fields.policy_label_key").and_return('from_fields')
      expect(I18n).to receive(:t).with(
        "#{RISK_SPEC_C::I18N_PREFIX}.policy_fields.policy_label_key",
        default: 'from_fields'
      ).and_return('from_policy')
      expect(policy_service.send(:change_risk_field_label, 'policy_label_key')).to eq('from_policy')
    end

    it 'in policy context returns fields label when policy_fields resolves to the same default' do
      expect(I18n).to receive(:t).with("#{RISK_SPEC_C::I18N_PREFIX}.fields.shared_fallback_key").and_return('same')
      expect(I18n).to receive(:t).with(
        "#{RISK_SPEC_C::I18N_PREFIX}.policy_fields.shared_fallback_key",
        default: 'same'
      ).and_return('same')
      expect(policy_service.send(:change_risk_field_label, 'shared_fallback_key')).to eq('same')
    end

    it 'resolves change_impact_description from change_risk_management.fields when default is a bad string' do
      label = profile_service.send(
        :change_risk_field_label,
        'change_impact_description',
        default_for_fields: 'Translation missing: en.module_names.Impact details'
      )
      expect(label).to eq(I18n.t('change_risk_management.fields.change_impact_description'))
    end
  end

  describe '#get_fields_by_module' do
    it 'returns no fields for agent module' do
      expect(service.send(:get_fields_by_module, RISK_SPEC_C::AGENT)).to eq([])
    end
  end

  describe '#requester_filter_fields' do
    it 'returns [] when account has no contact_form' do
      acct = instance_double(Account)
      allow(service).to receive(:account).and_return(acct)
      allow(acct).to receive(:respond_to?).with(:contact_form).and_return(false)
      expect(service.send(:requester_filter_fields)).to eq([])
    end

    it 'returns matching contact fields when present' do
      acct = instance_double(Account)
      cf = instance_double('ContactForm')
      loc = double('contact_field', name: 'location_id')
      allow(acct).to receive(:respond_to?).with(:contact_form).and_return(true)
      allow(acct).to receive(:contact_form).and_return(cf)
      allow(cf).to receive(:contact_fields_from_cache).and_return([loc])
      allow(service).to receive(:account).and_return(acct)
      expect(service.send(:requester_filter_fields)).to eq([loc])
    end
  end

  describe '#add_agent_association_fields' do
    it 'appends group_ids when agent module row exists' do
      agent_row = { name: RISK_SPEC_C::AGENT, choices: [] }
      svc = described_class.new(params: { modules: %w[change agent] })
      svc.instance_variable_set(:@widget_data, [agent_row])
      allow(svc).to receive(:agent_group_choices).and_return({ '1' => 'G1' })
      svc.send(:add_agent_association_fields)
      expect(agent_row[:choices].last[:name]).to eq('group_ids')
    end

    it 'does nothing when agent module is missing' do
      svc = described_class.new(params: { modules: %w[change agent] })
      svc.instance_variable_set(:@widget_data, [{ name: 'change', choices: [] }])
      expect { svc.send(:add_agent_association_fields) }.not_to(change { svc.instance_variable_get(:@widget_data) })
    end
  end

  describe '#agent_group_choices' do
    it 'returns none-only hash when agent group hash is blank' do
      allow(::WorkspaceStrategies::Helpers::User).to receive(:fetch).with('agent_group_hash').and_return(nil)
      expect(service.send(:agent_group_choices).keys).to eq([''])
    end

    it 'merges sorted group choices when hash is present' do
      allow(::WorkspaceStrategies::Helpers::User).to receive(:fetch).with('agent_group_hash').and_return(
        2 => 'Beta', 1 => 'alpha'
      )
      result = service.send(:agent_group_choices)
      expect(result['']).to be_present
      expect(result.values).to include('alpha', 'Beta')
    end
  end

  describe 'narrow policy filtering helpers' do
    let(:policy_service) { described_class.new(params: { modules: %w[change], context_type: 'policy' }) }

    it 'dedupes choices with the same name' do
      choices = [
        { name: 'subject', category: RISK_SPEC_C::CATEGORY_PROPERTIES },
        { name: 'subject', category: RISK_SPEC_C::CATEGORY_PROPERTIES, field_type: 'custom_text' }
      ]
      expect(policy_service.send(:dedupe_choices_by_name, choices).size).to eq(1)
    end

    it 'keeps only narrow-policy calendar fields for calendar category' do
      choice = { name: 'wf_maintenance_window_present', category: RISK_SPEC_C::CATEGORY_CALENDAR }
      expect(policy_service.send(:narrow_policy_keeps_choice?, choice)).to be(true)
    end

    it 'drops planning fields on the excluded list' do
      choice = { name: 'planned_effort', category: RISK_SPEC_C::CATEGORY_PLANNING }
      expect(policy_service.send(:narrow_policy_keeps_choice?, choice)).to be(false)
    end

    it 'keeps planning fields on the standard allowlist' do
      choice = { name: 'change_reason_description', category: RISK_SPEC_C::CATEGORY_PLANNING }
      expect(policy_service.send(:narrow_policy_keeps_choice?, choice)).to be(true)
    end

    it 'keeps planning rows typed as change analysis fields' do
      choice = { name: 'other_planning', category: RISK_SPEC_C::CATEGORY_PLANNING, type: 'Itil::ChangeAnalysisField' }
      expect(policy_service.send(:narrow_policy_keeps_choice?, choice)).to be(true)
    end

    it 'drops property fields on the narrow excluded list' do
      choice = { name: 'workspace_id', category: RISK_SPEC_C::CATEGORY_PROPERTIES }
      expect(policy_service.send(:narrow_policy_keeps_choice?, choice)).to be(false)
    end

    it 'keeps property fields on the narrow allowlist' do
      choice = { name: 'subject', category: RISK_SPEC_C::CATEGORY_PROPERTIES }
      expect(policy_service.send(:narrow_policy_keeps_choice?, choice)).to be(true)
    end

    it 'keeps custom property fields in the properties bucket' do
      choice = { name: 'custom_xyz', category: RISK_SPEC_C::CATEGORY_PROPERTIES, field_type: 'custom_dropdown' }
      expect(policy_service.send(:narrow_policy_keeps_choice?, choice)).to be(true)
    end

    it 'returns false for unknown categories' do
      choice = { name: 'x', category: 'unknown' }
      expect(policy_service.send(:narrow_policy_keeps_choice?, choice)).to be(false)
    end

    it 'filters module choices in apply_narrow_policy_filter!' do
      response = [
        { name: 'change', choices: [{ name: 'subject', category: RISK_SPEC_C::CATEGORY_PROPERTIES }, { name: 'workspace_id', category: RISK_SPEC_C::CATEGORY_PROPERTIES }] }
      ]
      out = policy_service.send(:apply_narrow_policy_filter!, response)
      expect(out.first[:choices].map { |c| c[:name] }).to eq(['subject'])
    end
  end

  describe '#expand_change_into_three_modules' do
    it 'passes through non-change modules unchanged' do
      response = [{ name: 'requester', choices: [] }]
      out = service.send(:expand_change_into_three_modules, response)
      expect(out.size).to eq(1)
      expect(out.first['name']).to eq('requester')
    end
  end

  describe '#build_risk_assessment_field' do
    it 'includes data_source when present' do
      profile = described_class.new(params: { modules: %w[change], context_type: 'profile' })
      field = profile.send(:build_risk_assessment_field,
        name: 'x', label_key: 'subject', field_type: 'custom_text', dom_type: 'text',
        category: RISK_SPEC_C::CATEGORY_PROPERTIES, data_source: 'api')
      expect(field[:data_source]).to eq('api')
    end
  end

  describe '#get_label' do
    let(:label_prefix) { 'js_translations.change_risk_management.filter_component' }

    it 'uses js_translations.change_risk_management.filter_component for each supported module' do
      expect(service.send(:get_label, 'change')).to eq(I18n.t("#{label_prefix}.change"))
      expect(service.send(:get_label, 'requester')).to eq(I18n.t("#{label_prefix}.requester"))
      expect(service.send(:get_label, 'agent')).to eq(I18n.t("#{label_prefix}.agent"))
    end
  end

  describe 'feature flag helpers' do
    let(:acct) { instance_double(Account) }

    before do
      allow(Account).to receive(:current).and_return(acct)
    end

    it 'delegates devops_enabled? to Account.current.features_included?(:devops_platform)' do
      allow(acct).to receive(:features_included?).with(:devops_platform).and_return(false)
      expect(service.send(:devops_enabled?)).to be(false)
    end

    describe '#freshrelease_enabled?' do
      it 'is true when :freshrelease is enabled and fr_app is present' do
        allow(acct).to receive(:features_included?).with(:freshrelease).and_return(true)
        allow(acct).to receive(:features_included?).with(:fr_project).and_return(false)
        allow(acct).to receive(:fr_app).and_return({ domain: 'fr.example' })
        expect(service.send(:freshrelease_enabled?)).to be(true)
      end

      it 'is true when :fr_project is enabled and fr_app is present' do
        allow(acct).to receive(:features_included?).with(:freshrelease).and_return(false)
        allow(acct).to receive(:features_included?).with(:fr_project).and_return(true)
        allow(acct).to receive(:fr_app).and_return({ domain: 'fr.example' })
        expect(service.send(:freshrelease_enabled?)).to be(true)
      end

      it 'is false when neither :freshrelease nor :fr_project is enabled' do
        allow(acct).to receive(:features_included?).with(:freshrelease).and_return(false)
        allow(acct).to receive(:features_included?).with(:fr_project).and_return(false)
        expect(service.send(:freshrelease_enabled?)).to be(false)
      end

      it 'is false when features are on but fr_app is blank' do
        allow(acct).to receive(:features_included?).with(:freshrelease).and_return(true)
        allow(acct).to receive(:features_included?).with(:fr_project).and_return(false)
        allow(acct).to receive(:fr_app).and_return(nil)
        expect(service.send(:freshrelease_enabled?)).to be(false)
      end
    end

    it 'delegates release_enabled? to Account.current.itil_enabled?' do
      allow(acct).to receive(:itil_enabled?).and_return(false)
      expect(service.send(:release_enabled?)).to be(false)
    end
  end

  describe '#boolean_selected_not_selected_choices' do
    it 'returns localized selected / not selected labels' do
      expect(service.send(:boolean_selected_not_selected_choices).keys).to contain_exactly('true', 'false')
    end
  end

  describe '#approval_status_choices' do
    it 'uses Itil::Approval numeric keys but omits peer_responded (empty label / backend-only)' do
      choices = service.send(:approval_status_choices)
      expect(choices.keys).to contain_exactly(0, 1, 2, 3, 4)
      expect(choices).not_to have_key(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
      expect(choices[0]).to eq(I18n.t('itil.ticket.approvals.requested'))
    end
  end

  describe '#deep_stringify' do
    it 'stringifies nested structures' do
      input = { a: 1, b: [{ c: :d }] }
      out = service.send(:deep_stringify, input)
      expect(out).to eq('a' => 1, 'b' => [{ 'c' => :d }])
    end
  end
end
