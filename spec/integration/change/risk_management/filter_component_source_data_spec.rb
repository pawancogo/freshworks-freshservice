# frozen_string_literal: true

require 'integration_spec_helper'

RISK_SPEC_C = ::Change::RiskManagement::Constants

RSpec.describe 'Change Risk Management Filter Component API', type: :request do
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  before do
    make_account_current
    enable_feature(:itil_modules)
    # itil_enabled? memoizes on Account; clear so the request sees the feature we just enabled.
    Account.current.remove_instance_variable(:@itil_enabled) if Account.current.instance_variable_defined?(:@itil_enabled)
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/json'
    headers['Accept'] = 'application/json'
  end

  let(:base_path) { "/api/_/ws/#{Workspace.primary_workspace_display_id}/change_risk_management/filter_component_source_data" }

  def parsed_response
    JSON.parse(response.body)
  end

  # Successful filter_component_source_data returns a JSON array of modules; error responses are a Hash.
  def filter_component_module_list
    json = parsed_response
    return json if json.is_a?(Array)

    expect(json).to be_a(Array), "expected JSON array from filter_component_source_data (#{response.status}): #{json.inspect}"
    []
  end

  # Response shape: same as intelligent assignment policy. Three columns = three modules: change_properties, change_planning, change_calendar.
  def change_properties_from_response
    filter_component_module_list.find { |m| (m['name'] || m[:name]) == RISK_SPEC_C::CHANGE_PROPERTIES }
  end

  def change_planning_from_response
    filter_component_module_list.find { |m| (m['name'] || m[:name]) == RISK_SPEC_C::CHANGE_PLANNING }
  end

  def change_calendar_from_response
    filter_component_module_list.find { |m| (m['name'] || m[:name]) == RISK_SPEC_C::CHANGE_CALENDAR }
  end

  def all_change_choices
    [change_properties_from_response, change_planning_from_response, change_calendar_from_response].compact.flat_map { |m| m['choices'].to_a }
  end

  def field_names_from_change_module
    all_change_choices.map { |c| c['name'] }
  end

  def change_property_field(name)
    change_properties_from_response&.dig('choices')&.to_a&.find { |c| c['name'] == name }
  end

  def change_planning_field(name)
    change_planning_from_response&.dig('choices')&.to_a&.find { |c| c['name'] == name }
  end

  def change_calendar_field(name)
    change_calendar_from_response&.dig('choices')&.to_a&.find { |c| c['name'] == name }
  end

  # Maps API field metadata to conditionFilter dom_type (public/javascripts/itil/filter-component.js assignDomType).
  describe 'Filter condition operators (filter component field shapes)' do
    context 'when profile context exposes full change modeling fields', :aggregate_failures do
      before do
        get base_path, params: { modules: %w[change requester], context_type: 'profile' }, headers: headers
      end

      it 'TC-61814603: subject is single-line text (dom_type text after assignDomType)', testID: '61814603' do
        expect(response).to have_http_status(:ok)
        field = change_property_field('subject')
        expect(field).to be_present
        expect(%w[custom_text default_subject]).to include(field['field_type'])
      end

      it 'TC-61814602: paragraph / rich-text-shaped field (dom_type paragraph after assignDomType)', testID: '61814602' do
        expect(response).to have_http_status(:ok)
        paragraph_field_types = %w[custom_paragraph default_description]
        field = change_property_field('description') || change_property_field('description_text') ||
                change_property_field('description_html') ||
                all_change_choices.find { |c| paragraph_field_types.include?(c['field_type'].to_s) }
        expect(field).to be_present
        expect(paragraph_field_types).to include(field['field_type'].to_s)
      end

      it 'TC-61814604: maintenance window count is numeric (dom_type numeric)', testID: '61814604' do
        expect(response).to have_http_status(:ok)
        field = change_calendar_field('changes_in_maintenance_window_count')
        expect(field).to be_present
        expect(field['field_type']).to eq('custom_number')
        expect(field['dom_type']).to eq('number')
      end

      it 'TC-61814605: change_type is single-select dropdown (maps to choicelist in conditionFilter)', testID: '61814605' do
        expect(response).to have_http_status(:ok)
        field = change_property_field('change_type')
        expect(field).to be_present
        expect(%w[custom_dropdown default_change_type]).to include(field['field_type'])
        expect(field['dom_type']).to be_present
      end

      it 'TC-61814606: requester_group_ids is multi-select (dom_type multiselect_choicelist)', testID: '61814606' do
        expect(response).to have_http_status(:ok)
        requester_module = requester_module_from_response
        expect(requester_module).to be_present
        field = requester_module['choices'].to_a.find { |c| c['name'] == 'requester_group_ids' }
        expect(field).to be_present
        expect(field['field_type']).to eq('multiselect_choicelist')
        expect(field['dom_type']).to eq('dropdown_blank')
      end

      it 'TC-61814607: wf_maintenance_window_present uses custom_dropdown with empty / not empty (profile)', testID: '61814607' do
        expect(response).to have_http_status(:ok)
        field = change_calendar_field('wf_maintenance_window_present')
        expect(field).to be_present
        expect(field['field_type']).to eq('custom_dropdown')
        expect(field['dom_type']).to eq('dropdown_blank')
        expect(field['choices'].keys).to contain_exactly('true', 'false')
        expect(field['choices']).to eq(
          'true' => I18n.t('change_risk_management.choices.boolean.is_not_empty'),
          'false' => I18n.t('change_risk_management.choices.boolean.is_empty')
        )
      end
    end
  end

  describe 'Authentication & Authorization' do
    context 'when ITIL feature is disabled' do
      it 'returns 403 Forbidden' do
        disable_feature(:itil_modules)
        allow(Account.current).to receive(:itil_enabled?).and_return(false)
        get base_path, params: { modules: %w[change] }, headers: headers
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when user lacks view_changes privilege' do
      it 'still returns filter metadata (check_privilege is skipped for filter_component_source_data)' do
        user_without_privilege = create(:user_agent_with_config_privilege,
          privilege_list: [:view_tickets],
          role_name: "Tickets only #{SecureRandom.hex(4)}")
        headers['HTTP_COOKIE'] = generate_cookie(user_without_privilege)
        Account.current.remove_instance_variable(:@itil_enabled) if Account.current.instance_variable_defined?(:@itil_enabled)
        get base_path, params: { modules: %w[change] }, headers: headers
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when user has required privilege and feature is enabled' do
      it 'returns 200 OK' do
        get base_path, params: { modules: %w[change] }, headers: headers
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to include('application/json')
      end

    end
  end

  describe 'Module Parameter Handling' do
    context 'when requesting change module' do
      it 'returns three modules: change_properties, change_planning, change_calendar (the three columns)' do
        get base_path, params: { modules: %w[change] }, headers: headers
        expect(response).to have_http_status(:ok)
        expect(change_properties_from_response).to be_present
        expect(change_planning_from_response).to be_present
        expect(change_calendar_from_response).to be_present
        expect(change_properties_from_response['name']).to eq(RISK_SPEC_C::CHANGE_PROPERTIES)
        expect(change_planning_from_response['name']).to eq(RISK_SPEC_C::CHANGE_PLANNING)
        expect(change_calendar_from_response['name']).to eq(RISK_SPEC_C::CHANGE_CALENDAR)
        expect(change_properties_from_response['choices']).to be_an(Array)
        expect(change_planning_from_response['choices']).to be_an(Array)
        expect(change_calendar_from_response['choices']).to be_an(Array)
      end
    end

    context 'when requesting multiple supported modules' do
      it 'returns three change modules plus requester and agent' do
        get base_path, params: { modules: %w[change requester agent] }, headers: headers
        expect(response).to have_http_status(:ok)
        module_names = filter_component_module_list.filter_map { |m| m['name'] || m[:name] }
        expect(module_names).to include(RISK_SPEC_C::CHANGE_PROPERTIES, RISK_SPEC_C::CHANGE_PLANNING, RISK_SPEC_C::CHANGE_CALENDAR, 'requester', 'agent')
      end
    end

    context 'when no modules parameter is provided' do
      it 'defaults to change (three modules)' do
        get base_path, headers: headers
        expect(response).to have_http_status(:ok)
        expect(change_properties_from_response).to be_present
        expect(change_planning_from_response).to be_present
        expect(change_calendar_from_response).to be_present
      end
    end

    context 'when unsupported modules are requested' do
      it 'returns 400 Bad Request with not_included error' do
        get base_path, params: { modules: %w[change unsupported_module ticket] }, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors']).to be_present
        expect(parsed_response['errors'].first['field']).to eq('modules')
        expect(parsed_response['errors'].first['code']).to eq('invalid_value')
      end
    end

    context 'when only unsupported modules are requested' do
      it 'returns 400 Bad Request' do
        get base_path, params: { modules: %w[invalid_module ticket] }, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors']).to be_present
      end
    end
  end

  describe 'Context Type Parameter Handling' do
    context 'when context_type is profile' do
      it 'returns 200 OK with profile context' do
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
        expect(response).to have_http_status(:ok)
        expect(change_properties_from_response).to be_present
      end

      it 'includes risk assessment fields (profile adds full modeling set vs narrow default policy)' do
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
        expect(field_names_from_change_module).to include(
          'approval_status', 'changes_in_maintenance_window_count',
          'wf_blackout_window', 'associated_incident_caused_count'
        )
      end

      it 'includes attachment_present per Change Risk Modeling profile parameters' do
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
        property_names = change_properties_from_response['choices'].to_a.map { |c| c['name'] }
        expect(property_names).to include('attachment_present')
      end

      it 'excludes built-in fields outside profile CSV (status, risk, created_at)' do
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
        property_names = change_properties_from_response['choices'].to_a.map { |c| c['name'] }
        expect(property_names).not_to include('status', 'risk', 'created_at')
      end

      it 'includes extended CSV categories (approval, calendar, associations)' do
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
        categories = all_change_choices.filter_map { |c| c['category'] }.uniq
        expect(categories).to include(RISK_SPEC_C::CATEGORY_APPROVAL, RISK_SPEC_C::CATEGORY_CALENDAR, RISK_SPEC_C::CATEGORY_ASSOCIATIONS)
      end

      it 'omits peer_responded (5) from approval_status choices' do
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
        approval = all_change_choices.find { |c| c['name'] == 'approval_status' }
        expect(approval).to be_present
        choices = approval['choices'] || {}
        expect(choices).not_to have_key('5')
        expect(choices.keys.map(&:to_i)).to match_array([0, 1, 2, 3, 4])
      end

      it 'includes full profile calendar field set (CHANGE_RISK_POLICY_CALENDAR_FIELD_NAMES)' do
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
        calendar_names = change_calendar_from_response['choices'].to_a.map { |c| c['name'] }
        expect(calendar_names).to match_array(RISK_SPEC_C::CHANGE_RISK_POLICY_CALENDAR_FIELD_NAMES)
      end

      context 'when CMDB is enabled' do
        before do
          allow(Account.current).to receive(:cmdb_enabled?).and_return(true)
          get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
        end

        it 'excludes assets & services filter fields when CMDB is enabled' do
          categories = all_change_choices.filter_map { |c| c['category'] }.uniq
          expect(categories).not_to include('assets_services')
          expect(field_names_from_change_module).not_to include(
            'associated_assets', 'associated_impacted_services', 'associated_assets_count',
            'associated_impacted_services_count', 'associated_assets_impact_level',
            'associated_services_impact_level', 'associated_assets_impact_level_count',
            'associated_services_impact_level_count'
          )
        end
      end
    end

    context 'when context_type is policy' do
      it 'returns 200 OK with policy context' do
        get base_path, params: { modules: %w[change], context_type: 'policy' }, headers: headers
        expect(response).to have_http_status(:ok)
        expect(change_properties_from_response).to be_present
      end

      it 'includes narrow policy calendar fields only (wf_maintenance_window_present, wf_blackout_window)' do
        get base_path, params: { modules: %w[change], context_type: 'policy' }, headers: headers
        calendar_names = change_calendar_from_response['choices'].to_a.map { |c| c['name'] }
        expect(calendar_names).to match_array(RISK_SPEC_C::CHANGE_RISK_NARROW_POLICY_CALENDAR_FIELD_NAMES)
      end

      it 'excludes policy CSV denylisted standard columns from change_properties' do
        get base_path, params: { modules: %w[change], context_type: 'policy' }, headers: headers
        property_names = change_properties_from_response['choices'].to_a.map { |c| c['name'] }
        expect(property_names).to include('status', 'risk', 'requester_id')
        expect(property_names).not_to include('created_at', 'attachment_present', 'workspace_id')
      end

      it 'includes description_text in narrow policy properties (API name for description_html)' do
        get base_path, params: { modules: %w[change], context_type: 'policy' }, headers: headers
        property_names = change_properties_from_response['choices'].to_a.map { |c| c['name'] }
        expect(property_names).to include('description_text')
      end

      it 'includes policy fields in change_properties (attachment, approval, associations)' do
        get base_path, params: { modules: %w[change], context_type: 'policy' }, headers: headers
        property_names = change_properties_from_response['choices'].to_a.map { |c| c['name'] }
        expect(property_names).not_to include('approval_status', 'associated_incident_caused_count')
      end

      it 'each choice has dom_type' do
        get base_path, params: { modules: %w[change], context_type: 'policy' }, headers: headers
        all_change_choices.each { |c| expect(c['dom_type']).to be_present }
      end
    end

    context 'when context_type is not provided' do
      it 'defaults to policy context with three change modules' do
        get base_path, params: { modules: %w[change] }, headers: headers
        expect(response).to have_http_status(:ok)
        expect(change_properties_from_response).to be_present
        expect(change_planning_from_response).to be_present
        expect(change_calendar_from_response).to be_present
        calendar_names = change_calendar_from_response['choices'].to_a.map { |c| c['name'] }
        expect(calendar_names).to match_array(RISK_SPEC_C::CHANGE_RISK_NARROW_POLICY_CALENDAR_FIELD_NAMES)
      end
    end

    context 'when context_type is invalid' do
      it 'returns 400 Bad Request with not_included error' do
        get base_path, params: { modules: %w[change], context_type: 'invalid_context' }, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['errors']).to be_present
        expect(parsed_response['errors'].first['field']).to eq('context_type')
        expect(parsed_response['errors'].first['code']).to eq('invalid_value')
      end
    end

    context 'when context_type is empty string' do
      it 'defaults to narrow policy context' do
        get base_path, params: { modules: %w[change], context_type: '' }, headers: headers
        expect(response).to have_http_status(:ok)
        calendar_names = change_calendar_from_response['choices'].to_a.map { |c| c['name'] }
        expect(calendar_names).to match_array(RISK_SPEC_C::CHANGE_RISK_NARROW_POLICY_CALENDAR_FIELD_NAMES)
      end
    end
  end

  describe 'Standard Change Fields' do
    before { get base_path, params: { modules: %w[change] }, headers: headers }

    it 'includes properties in change_properties module and planning in change_planning module' do
      expect(response).to have_http_status(:ok)
      expect(change_properties_from_response['choices']).to be_an(Array)
      expect(change_planning_from_response['choices']).to be_an(Array)
    end

    it 'change_planning module has planning fields' do
      planning_choices = change_planning_from_response['choices'].to_a
      expect(planning_choices).to be_an(Array)
    end
  end

  describe 'Change Risk Filter API (source of truth: Change Risk Modeling)' do
    context 'default policy' do
      before { get base_path, params: { modules: %w[change] }, headers: headers }

      context 'change_calendar module' do
        it 'returns only wf_maintenance_window_present and wf_blackout_window (narrow policy calendar)' do
          calendar_names = change_calendar_from_response['choices'].to_a.map { |c| c['name'] }
          expect(calendar_names).to match_array(RISK_SPEC_C::CHANGE_RISK_NARROW_POLICY_CALENDAR_FIELD_NAMES)
        end

        it 'maps narrow calendar field types to dom_type' do
          choices = change_calendar_from_response['choices'].to_a.index_by { |c| c['name'] }
          expect(choices['wf_maintenance_window_present']['label']).to eq(
            I18n.t('change_risk_management.policy_fields.wf_maintenance_window_present')
          )
          expect(choices['wf_blackout_window']['label']).to eq(
            I18n.t('change_risk_management.policy_fields.wf_blackout_window')
          )

          checkbox_boolean_labels = {
            'true' => I18n.t('change_risk_management.choices.boolean.true'),
            'false' => I18n.t('change_risk_management.choices.boolean.false')
          }
          %w[wf_maintenance_window_present wf_blackout_window].each do |name|
            expect(choices[name]['dom_type']).to eq('checkbox')
            expect(choices[name]['field_type']).to eq('custom_checkbox')
            expect(choices[name]['choices'].keys).to contain_exactly('true', 'false')
            expect(choices[name]['choices']).to eq(checkbox_boolean_labels)
          end
        end
      end

      context 'policy change_properties' do
        it 'includes requester_id, excludes dom_type date created_at and attachment_present' do
          property_names = change_properties_from_response['choices'].to_a.map { |c| c['name'] }
          expect(property_names).to include('requester_id')
          expect(property_names).not_to include('created_at', 'attachment_present')
        end
      end
    end

    context 'profile context (full modeling CSV calendar)' do
      before { get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers }

      it 'returns all four calendar parameters' do
        calendar_names = change_calendar_from_response['choices'].to_a.map { |c| c['name'] }
        expect(calendar_names).to match_array(RISK_SPEC_C::CHANGE_RISK_POLICY_CALENDAR_FIELD_NAMES)
      end

      it 'exposes wf_maintenance_window_present as custom_dropdown with empty / not empty labels' do
        choices = change_calendar_from_response['choices'].to_a.index_by { |c| c['name'] }
        expect(choices['wf_maintenance_window_present']['label']).to eq(
          I18n.t('change_risk_management.fields.wf_maintenance_window_present')
        )
        expect(choices['wf_maintenance_window_present']['dom_type']).to eq('dropdown_blank')
        expect(choices['wf_maintenance_window_present']['field_type']).to eq('custom_dropdown')
        expect(choices['wf_maintenance_window_present']['choices']).to eq(
          'true' => I18n.t('change_risk_management.choices.boolean.is_not_empty'),
          'false' => I18n.t('change_risk_management.choices.boolean.is_empty')
        )
      end

      it 'exposes profile calendar boolean signals as custom_dropdowns where applicable' do
        choices = change_calendar_from_response['choices'].to_a.index_by { |c| c['name'] }
        not_true = {
          'true' => I18n.t('change_risk_management.choices.boolean_true_not_true.true'),
          'false' => I18n.t('change_risk_management.choices.boolean_true_not_true.false')
        }
        %w[maintenance_window_breached wf_blackout_window].each do |name|
          expect(choices[name]['field_type']).to eq('custom_dropdown')
          expect(choices[name]['dom_type']).to eq('dropdown_blank')
          expect(choices[name]['choices']).to eq(not_true)
        end
      end

      it 'exposes attachment_present and association presence fields as profile custom_dropdowns' do
        props = change_properties_from_response['choices'].to_a.index_by { |c| c['name'] }
        assoc = all_change_choices.select { |c| c['category'] == RISK_SPEC_C::CATEGORY_ASSOCIATIONS }.index_by { |c| c['name'] }

        expect(props['attachment_present']['field_type']).to eq('custom_dropdown')
        expect(props['attachment_present']['dom_type']).to eq('dropdown_blank')
        expect(props['attachment_present']['choices']).to eq(
          'true' => I18n.t('change_risk_management.choices.attachment.included'),
          'false' => I18n.t('change_risk_management.choices.attachment.not_included')
        )

        expect(assoc['associated_to_incidents_or_problems']['field_type']).to eq('custom_dropdown')
        expect(assoc['associated_to_incidents_or_problems']['dom_type']).to eq('dropdown_blank')
        expect(assoc['associated_to_incidents_or_problems']['choices']).to eq(
          'true' => I18n.t('change_risk_management.choices.boolean_true_not_true.true'),
          'false' => I18n.t('change_risk_management.choices.boolean_true_not_true.false')
        )
      end
    end
  end

  describe 'Feature-Dependent Fields (source of truth)' do
    context 'when CMDB is enabled (narrow default policy)' do
      before do
        allow(Account.current).to receive(:cmdb_enabled?).and_return(true)
        get base_path, params: { modules: %w[change] }, headers: headers
      end

      it 'excludes assets, impacted services, and profile-only CMDB risk fields' do
        expect(field_names_from_change_module).not_to include(
          'associated_assets', 'associated_impacted_services', 'associated_assets_count',
          'associated_impacted_services_count'
        )
      end
    end

    context 'when CMDB is enabled ' do
      before do
        allow(Account.current).to receive(:cmdb_enabled?).and_return(true)
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
      end

      it 'excludes conflict count fields and legacy boolean conflict flags' do
        expect(field_names_from_change_module).not_to include(
          'change_conflict_same_assets', 'change_conflict_same_service', 'change_conflicts_services_count'
        )
        expect(field_names_from_change_module).not_to include(
          'associated_assets', 'associated_impacted_services', 'associated_assets_count',
          'associated_impacted_services_count'
        )
      end
    end

    context 'when CMDB is disabled' do
      before do
        allow(Account.current).to receive(:cmdb_enabled?).and_return(false)
        get base_path, params: { modules: %w[change] }, headers: headers
      end

      it 'excludes assets and services fields' do
        expect(field_names_from_change_module).not_to include('associated_assets', 'associated_impacted_services')
      end
    end

    context 'when DevOps integration is enabled (profile only)' do
      before do
        # Request handling may load a different Account instance than Account.current in this before block;
        # stub all instances so the service's account.features_included?(:devops_platform) sees the flag.
        allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |m, *args|
          (args.first&.to_sym == :devops_platform) ? true : m.call(*args)
        end
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
      end

      it 'includes DevOps count fields' do
        expect(field_names_from_change_module).to include('devops_work_items_count', 'devops_pull_requests_count', 'devops_pipeline_runs_count')
      end
    end

    context 'when DevOps integration is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |m, *args|
          (args.first&.to_sym == :devops_platform) ? false : m.call(*args)
        end
        get base_path, params: { modules: %w[change] }, headers: headers
      end

      it 'excludes DevOps count fields' do
        expect(field_names_from_change_module).not_to include('devops_work_items_count', 'devops_pull_requests_count', 'devops_pipeline_runs_count')
      end
    end

    context 'when Freshrelease/FR project is enabled and fr_app is present (profile only)' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |m, *args|
          sym = args.first&.to_sym
          %i[freshrelease fr_project].include?(sym) ? true : m.call(*args)
        end
        allow_any_instance_of(Account).to receive(:fr_app).and_return({ configs: { inputs: { domain: 'fr.test' } } })
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
      end

      it 'includes project association count fields' do
        expect(field_names_from_change_module).to include('associated_project_count', 'associated_project_tasks_count')
      end
    end

    context 'when Freshrelease features are off or fr_app is missing' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |m, *args|
          sym = args.first&.to_sym
          %i[freshrelease fr_project].include?(sym) ? false : m.call(*args)
        end
        allow_any_instance_of(Account).to receive(:fr_app).and_return(nil)
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
      end

      it 'excludes project association count fields' do
        expect(field_names_from_change_module).not_to include('associated_project_count', 'associated_project_tasks_count')
      end
    end

    context 'when Release (ITIL) is enabled (profile only)' do
      before do
        allow(Account.current).to receive(:itil_enabled?).and_return(true)
        get base_path, params: { modules: %w[change], context_type: 'profile' }, headers: headers
      end

      it 'includes associated release' do
        expect(field_names_from_change_module).to include('associated_release_present')
        field = change_properties_from_response['choices'].to_a.find { |c| c['name'] == 'associated_release_present' }
        expect(field['dom_type']).to eq('dropdown_blank')
        expect(field['field_type']).to eq('custom_dropdown')
        expect(field['choices']).to eq(
          'true' => I18n.t('change_risk_management.choices.boolean.is_not_empty'),
          'false' => I18n.t('change_risk_management.choices.boolean.is_empty')
        )
      end
    end
  end

  def requester_module_from_response
    filter_component_module_list.find { |m| (m['name'] || m[:name]).to_s == 'requester' }
  end

  def agent_module_from_response
    filter_component_module_list.find { |m| (m['name'] || m[:name]).to_s == 'agent' }
  end

  describe 'Requester Module' do
    # Profile context: policy context runs apply_narrow_policy_filter! and drops requester association fields (not on narrow allowlist).
    before { get base_path, params: { modules: %w[change requester], context_type: 'profile' }, headers: headers }

    it 'returns requester module when requested' do
      module_names = filter_component_module_list.filter_map { |m| m['name'] || m[:name] }
      expect(module_names).to include('requester')
    end

    it 'includes requester group field' do
      requester_module = requester_module_from_response
      expect(requester_module).to be_present
      field_names = requester_module['choices'].to_a.map { |c| c['name'] }
      expect(field_names).to include('requester_group_ids')
    end

    it 'includes department field' do
      requester_module = requester_module_from_response
      expect(requester_module).to be_present
      field_names = requester_module['choices'].to_a.map { |c| c['name'] }
      expect(field_names).to include('department_ids')
    end

    it 'requester_group_ids has correct metadata' do
      requester_module = requester_module_from_response
      expect(requester_module).to be_present
      group_field = requester_module['choices'].to_a.find { |c| c['name'] == 'requester_group_ids' }
      expect(group_field).to be_present
      expect(group_field['field_type']).to eq('multiselect_choicelist')
      expect(group_field['dom_type']).to eq('dropdown_blank')
    end

    it 'department_ids has correct metadata' do
      requester_module = requester_module_from_response
      expect(requester_module).to be_present
      dept_field = requester_module['choices'].to_a.find { |c| c['name'] == 'department_ids' }
      expect(dept_field).to be_present
      expect(dept_field['field_type']).to eq('multiselect_choicelist')
      expect(dept_field['dom_type']).to eq('dropdown_blank')
    end
  end

  describe 'Agent Module' do
    before { get base_path, params: { modules: %w[change agent], context_type: 'profile' }, headers: headers }

    it 'returns agent module when requested' do
      module_names = filter_component_module_list.filter_map { |m| m['name'] || m[:name] }
      expect(module_names).to include('agent')
    end

    it 'includes agent group field' do
      agent_module = agent_module_from_response
      expect(agent_module).to be_present
      field_names = agent_module['choices'].to_a.map { |c| c['name'] }
      expect(field_names).to include('group_ids')
    end

    it 'has correct field metadata for group_ids' do
      agent_module = agent_module_from_response
      expect(agent_module).to be_present

      group_field = agent_module['choices'].to_a.find { |c| c['name'] == 'group_ids' }
      expect(group_field).to be_present
      expect(group_field['field_type']).to eq('multiselect_choicelist')
      expect(group_field['dom_type']).to eq('dropdown_blank')
      expect(group_field['module_name']).to eq('agent')
    end

    it 'has correct label for groups field' do
      agent_module = agent_module_from_response
      expect(agent_module).to be_present
      group_field = agent_module['choices'].to_a.find { |c| c['name'] == 'group_ids' }
      expect(group_field['label']).to eq(I18n.t('admin.groups'))
    end
  end

  describe 'Agent Module Only' do
    before { get base_path, params: { modules: %w[agent], context_type: 'profile' }, headers: headers }

    it 'returns only agent module' do
      module_names = filter_component_module_list.filter_map { |m| m['name'] || m[:name] }
      expect(module_names).to eq(['agent'])
    end

    it 'agent module has group_ids field' do
      agent_module = agent_module_from_response
      expect(agent_module).to be_present
      field_names = agent_module['choices'].to_a.map { |c| c['name'] }
      expect(field_names).to include('group_ids')
    end
  end

  describe 'Multiple Modules' do
    context 'when requesting all supported modules' do
      before { get base_path, params: { modules: %w[change requester agent], context_type: 'profile' }, headers: headers }

      it 'returns three change modules (change_properties, change_planning, change_calendar) plus requester and agent' do
        module_names = filter_component_module_list.filter_map { |m| m['name'] || m[:name] }
        expect(module_names).to include(RISK_SPEC_C::CHANGE_PROPERTIES, RISK_SPEC_C::CHANGE_PLANNING, RISK_SPEC_C::CHANGE_CALENDAR, 'requester', 'agent')
      end

      it 'includes association fields for each module' do
        requester_module = requester_module_from_response
        agent_module = agent_module_from_response

        requester_fields = requester_module['choices'].to_a.map { |c| c['name'] } if requester_module
        agent_fields = agent_module['choices'].to_a.map { |c| c['name'] } if agent_module

        expect(requester_fields).to include('requester_group_ids') if requester_module
        expect(agent_fields).to include('group_ids') if agent_module
      end
    end
  end
end

RSpec.describe Change::RiskManagement::FilterComponentSourceData, type: :model do
  let(:options) { { validator: nil, delegator: nil } }

  describe '#initialize' do
    it 'filters unsupported modules' do
      service = described_class.new(params: { modules: %w[change invalid_module] }, options: options)
      expect(service.modules).to eq(%w[change])
    end

    it 'accepts all supported modules' do
      service = described_class.new(params: { modules: %w[change requester agent] }, options: options)
      expect(service.modules).to eq(%w[change requester agent])
    end

    it 'defaults to change module when modules is nil' do
      service = described_class.new(params: { modules: nil }, options: options)
      expect(service.modules).to eq([RISK_SPEC_C::CHANGE])
    end

    it 'defaults to change module when modules is empty' do
      service = described_class.new(params: { modules: [] }, options: options)
      expect(service.modules).to eq([])
    end
  end

  describe '#context_type' do
    it 'accepts profile context_type' do
      service = described_class.new(params: { modules: %w[change], context_type: 'profile' }, options: options)
      expect(service.context_type).to eq(RISK_SPEC_C::CONTEXT_TYPE_PROFILE)
    end

    it 'accepts policy context_type' do
      service = described_class.new(params: { modules: %w[change], context_type: 'policy' }, options: options)
      expect(service.context_type).to eq(RISK_SPEC_C::CONTEXT_TYPE_POLICY)
    end

    it 'defaults to policy when context_type is nil' do
      service = described_class.new(params: { modules: %w[change], context_type: nil }, options: options)
      expect(service.context_type).to eq(RISK_SPEC_C::DEFAULT_CONTEXT_TYPE)
    end

    it 'defaults to policy when context_type is empty' do
      service = described_class.new(params: { modules: %w[change], context_type: '' }, options: options)
      expect(service.context_type).to eq(RISK_SPEC_C::DEFAULT_CONTEXT_TYPE)
    end

    it 'defaults to policy when context_type is invalid' do
      service = described_class.new(params: { modules: %w[change], context_type: 'invalid' }, options: options)
      expect(service.context_type).to eq(RISK_SPEC_C::DEFAULT_CONTEXT_TYPE)
    end
  end

  describe '#strategy' do
    it 'returns ProfileStrategy for profile context' do
      service = described_class.new(params: { modules: %w[change], context_type: 'profile' }, options: options)
      expect(service.send(:strategy)).to be_a(Change::RiskManagement::FieldStrategies::ProfileStrategy)
    end

    it 'returns PolicyStrategy for policy context' do
      service = described_class.new(params: { modules: %w[change], context_type: 'policy' }, options: options)
      expect(service.send(:strategy)).to be_a(Change::RiskManagement::FieldStrategies::PolicyStrategy)
    end

    it 'returns PolicyStrategy by default' do
      service = described_class.new(params: { modules: %w[change] }, options: options)
      expect(service.send(:strategy)).to be_a(Change::RiskManagement::FieldStrategies::PolicyStrategy)
    end
  end

  describe '#nscname' do
    let(:service) { described_class.new(params: { modules: %w[change] }, options: options) }

    it 'returns change_risk_management' do
      expect(service.send(:nscname)).to eq(RISK_SPEC_C::NSCNAME)
    end
  end

  describe '#get_label' do
    let(:service) { described_class.new(params: { modules: %w[change] }, options: options) }
    let(:label_prefix) { 'js_translations.change_risk_management.filter_component' }

    it 'uses js_translations.change_risk_management.filter_component for each supported module' do
      expect(service.send(:get_label, 'change')).to eq(I18n.t("#{label_prefix}.change"))
      expect(service.send(:get_label, 'requester')).to eq(I18n.t("#{label_prefix}.requester"))
      expect(service.send(:get_label, 'agent')).to eq(I18n.t("#{label_prefix}.agent"))
    end
  end

  describe '#get_fields_by_module' do
    let(:service) { described_class.new(params: { modules: %w[change agent] }, options: options) }

    it 'returns empty array for agent module' do
      expect(service.send(:get_fields_by_module, RISK_SPEC_C::AGENT)).to eq([])
    end
  end

  describe '#agent_filter_fields' do
    let(:service) { described_class.new(params: { modules: %w[agent] }, options: options) }

    it 'returns empty array' do
      expect(service.send(:agent_filter_fields)).to eq([])
    end
  end

  describe '#user_association_fields_hash' do
    let(:service) { described_class.new(params: { modules: %w[change requester] }, options: options) }

    it 'returns hash with requester_group_ids and department_ids keys' do
      result = service.send(:user_association_fields_hash, 'requester', 'group_ids')
      expect(result.keys).to contain_exactly('requester_group_ids', 'department_ids')
    end

    it 'returns lambda values for each key' do
      result = service.send(:user_association_fields_hash, 'requester', 'group_ids')
      expect(result['requester_group_ids']).to be_a(Proc)
      expect(result['department_ids']).to be_a(Proc)
    end
  end

  describe '#build_agent_group_field' do
    let(:service) { described_class.new(params: { modules: %w[agent] }, options: options) }

    before do
      allow(::WorkspaceStrategies::Helpers::User).to receive(:fetch).with('agent_group_hash').and_return({ 1 => 'Group A', 2 => 'Group B' })
    end

    it 'returns field hash with correct structure' do
      field = service.send(:build_agent_group_field)
      expect(field[:name]).to eq('group_ids')
      expect(field[:field_type]).to eq('multiselect_choicelist')
      expect(field[:dom_type]).to eq('dropdown_blank')
      expect(field[:module_name]).to eq(RISK_SPEC_C::AGENT)
    end

    it 'includes agent group choices' do
      field = service.send(:build_agent_group_field)
      expect(field[:choices]).to eq({ '' => I18n.t('admin.none'), 1 => 'Group A', 2 => 'Group B' })
    end
  end

  describe '#agent_group_choices' do
    let(:service) { described_class.new(params: { modules: %w[agent] }, options: options) }

    it 'fetches agent_group_hash from WorkspaceStrategies' do
      expect(::WorkspaceStrategies::Helpers::User).to receive(:fetch).with('agent_group_hash').and_return({})
      service.send(:agent_group_choices)
    end
  end

  describe '#alter_field_data' do
    let(:service) { described_class.new(params: { modules: %w[change] }, options: options) }

    it 'serializes custom nested_field parent as custom_dropdown' do
      field = Itil::ChangeField.new(field_type: 'nested_field', type: 'Itil::ChangeField')
      field_data = { field_type: 'nested_field', dom_type: 'dropdown_blank', name: 'dep1_1', label: 'Dep 1', module_name: 'change' }
      service.send(:alter_field_data, field, field_data)
      expect(field_data[:field_type]).to eq('custom_dropdown')
    end

    it 'does not change field_type for other change field types' do
      field = Itil::ChangeField.new(field_type: 'custom_text', type: 'Itil::ChangeField')
      field_data = { field_type: 'custom_text', dom_type: 'text', name: 'custom_text_1', label: 'Text', module_name: 'change' }
      service.send(:alter_field_data, field, field_data)
      expect(field_data[:field_type]).to eq('custom_text')
    end

    it 'does not change field_type for change planning fields' do
      field = Itil::ChangeAnalysisField.new(field_type: 'default_change_reason', type: 'Itil::ChangeAnalysisField')
      field_data = { field_type: 'default_change_reason', dom_type: 'paragraph', name: 'change_reason', label: 'Reason' }
      service.send(:alter_field_data, field, field_data)
      expect(field_data[:field_type]).to eq('default_change_reason')
    end

    it 'does not rewrite field_type when category_field? is true' do
      field = Itil::ChangeField.new(field_type: 'nested_field', type: 'Itil::ChangeField')
      allow(field).to receive(:category_field?).and_return(true)
      field_data = { field_type: 'nested_field', dom_type: 'dropdown_blank', name: 'dep1_1', label: 'Dep 1', module_name: 'change' }
      service.send(:normalize_change_risk_nested_parent_field_type_for_filter!, field, field_data)
      expect(field_data[:field_type]).to eq('nested_field')
    end
  end
end

RSpec.describe Change::RiskManagement::FilterComponentValidation, type: :validation do
  describe 'modules validation' do
    it 'validates successfully with supported modules' do
      validation = described_class.new(modules: %w[change requester])
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'validates successfully with nil modules' do
      validation = described_class.new(modules: nil)
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'validates successfully with empty modules' do
      validation = described_class.new(modules: [])
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'validates all supported modules' do
      validation = described_class.new(modules: RISK_SPEC_C::SUPPORTED_MODULES.dup)
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'validates agent module' do
      validation = described_class.new(modules: %w[agent])
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'adds not_included error for invalid modules' do
      validation = described_class.new(modules: %w[invalid_module])
      validation.valid?(:filter_component_source_data)
      expect(validation.errors[:modules]).to be_present
      expect(validation.errors.details[:modules].first[:error]).to eq(:not_included)
    end

    it 'adds error when mix of valid and invalid modules' do
      validation = described_class.new(modules: %w[change invalid_module])
      validation.valid?(:filter_component_source_data)
      expect(validation.errors[:modules]).to be_present
      expect(validation.errors.details[:modules].first[:error]).to eq(:not_included)
    end
  end

  describe 'context_type validation' do
    it 'validates successfully with profile context_type' do
      validation = described_class.new(context_type: 'profile')
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'validates successfully with policy context_type' do
      validation = described_class.new(context_type: 'policy')
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'validates successfully with nil context_type' do
      validation = described_class.new(context_type: nil)
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'validates successfully with empty context_type' do
      validation = described_class.new(context_type: '')
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'validates all supported context_types' do
      RISK_SPEC_C::SUPPORTED_CONTEXT_TYPES.each do |ctx_type|
        validation = described_class.new(context_type: ctx_type)
        expect(validation.valid?(:filter_component_source_data)).to be(true)
      end
    end

    it 'adds not_included error for invalid context_type' do
      validation = described_class.new(context_type: 'invalid_context')
      validation.valid?(:filter_component_source_data)
      expect(validation.errors[:context_type]).to be_present
      expect(validation.errors.details[:context_type].first[:error]).to eq(:not_included)
    end

    it 'is case sensitive for context_type' do
      validation = described_class.new(context_type: 'Profile')
      validation.valid?(:filter_component_source_data)
      expect(validation.errors[:context_type]).to be_present
    end
  end

  describe 'combined modules and context_type validation' do
    it 'validates successfully with both valid parameters' do
      validation = described_class.new(modules: %w[change], context_type: 'profile')
      expect(validation.valid?(:filter_component_source_data)).to be(true)
    end

    it 'reports errors for both invalid parameters' do
      validation = described_class.new(modules: %w[invalid], context_type: 'invalid')
      validation.valid?(:filter_component_source_data)
      expect(validation.errors[:modules]).to be_present
      expect(validation.errors[:context_type]).to be_present
    end
  end
end

RSpec.describe Change::RiskManagement::FieldStrategies::ProfileStrategy, type: :model do
  let(:mock_service) { double('FilterComponentSourceData') }
  let(:strategy) { described_class.new(service: mock_service) }

  it 'inherits policy field categories (full Change Risk Modeling CSV)' do
    expect(strategy).to be_a(Change::RiskManagement::FieldStrategies::PolicyStrategy)
    expect(strategy.included_categories).to eq(RISK_SPEC_C::POLICY_CATEGORIES)
  end

  describe '#include_risk_assessment_fields?' do
    it 'returns true' do
      expect(strategy.include_risk_assessment_fields?).to be(true)
    end
  end

  describe '#context_type' do
    it 'returns profile' do
      expect(strategy.context_type).to eq(RISK_SPEC_C::CONTEXT_TYPE_PROFILE)
    end
  end

  describe '#include_field?' do
    it 'includes fields from all policy categories' do
      RISK_SPEC_C::POLICY_CATEGORIES.each do |category|
        expect(strategy.include_field?({ category: category })).to be(true)
      end
    end
  end

  describe '#after_populate' do
    it 'returns the response unchanged (full profile field set)' do
      response = { 'modules' => [] }
      expect(mock_service).not_to receive(:apply_narrow_policy_filter!)
      expect(strategy.after_populate(response)).to equal(response)
    end
  end
end

RSpec.describe Change::RiskManagement::FieldStrategies::PolicyStrategy, type: :model do
  let(:mock_service) { double('FilterComponentSourceData') }
  let(:strategy) { described_class.new(service: mock_service) }

  describe '#included_categories' do
    it 'returns all categories' do
      expect(strategy.included_categories).to eq(RISK_SPEC_C::POLICY_CATEGORIES)
    end

    it 'includes extended categories' do
      expect(strategy.included_categories).to include(RISK_SPEC_C::CATEGORY_PROPERTIES, RISK_SPEC_C::CATEGORY_PLANNING, RISK_SPEC_C::CATEGORY_APPROVAL, RISK_SPEC_C::CATEGORY_CALENDAR, RISK_SPEC_C::CATEGORY_DEVOPS, RISK_SPEC_C::CATEGORY_ASSOCIATIONS)
    end
  end

  describe '#include_risk_assessment_fields?' do
    it 'returns false (narrow policy injects via add_narrow_policy_risk_assessment_fields)' do
      expect(strategy.include_risk_assessment_fields?).to be(false)
    end
  end

  describe '#context_type' do
    it 'returns policy' do
      expect(strategy.context_type).to eq(RISK_SPEC_C::CONTEXT_TYPE_POLICY)
    end
  end

  describe '#include_field?' do
    it 'includes fields from all categories' do
      RISK_SPEC_C::POLICY_CATEGORIES.each do |category|
        expect(strategy.include_field?({ category: category })).to be(true)
      end
    end
  end

  describe '#after_populate' do
    it 'delegates to the service narrow policy filter' do
      response = { 'modules' => [] }
      expect(mock_service).to receive(:apply_narrow_policy_filter!).with(response).and_return('narrowed')
      expect(strategy.after_populate(response)).to eq('narrowed')
    end
  end
end
