# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for audit log entries related to checklist template operations.
# The audit log service (HyperTrail) is mocked via FreshpipeServices::BaseService;
# the full fetch + controller render pipeline is exercised.
#
# ROUTES: GET /api/_/audit_logs/fetch?type=checklist_template
# CONTROLLER: AuditLogsController#fetch
# TRANSFORMER: AuditLog::Transformer -> AuditLog::Transformers::ChecklistTemplate
#              AuditLog::Transformer -> AuditLog::Transformers::ChecklistTemplateMapping
#
# The mock returns pre-transformed audit data because the FreshpipeServices
# consumer handles transformation internally. This tests routing, auth,
# parameter handling, and response rendering.
#
# Change strings use I18n keys under audit_log.checklist_template.description.*
# (same as AuditLog::Transformers::ChecklistTemplate) so copy stays in sync with en.yml.
RSpec.describe 'Audit Log - Checklist Templates', type: :request do
  include Integration::Checklist::ChecklistApiHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end

  before do
    headers['HTTP_COOKIE'] = generate_cookie(user)
    make_account_current
  end

  # Matches AuditLog::Transformers::ChecklistTemplate#t — single source of truth with en.yml.
  def checklist_template_description(key, **options)
    I18n.t("audit_log.checklist_template.description.#{key}", **options)
  end

  def build_audit_entry(action:, object_name:, changes:, object_id: 'CLT-100', object_type: 'checklist_template')
    {
      time: Time.current.strftime('%b %d, %Y %I:%M %p'),
      actor_type: 0,
      actor_id: user.id,
      actor_name: user.name,
      object_type: object_type,
      object_id: object_id,
      action: action,
      ip_address: '127.0.0.1',
      changes: changes,
      object_name: object_name,
      color_flag: action.downcase.tr(' ', '_'),
      workspace: {
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        workspace_name: 'Global',
        workspace_logo: nil,
        logo_id: nil,
        logo_icon: nil
      },
      object_user_id: nil,
      object_state: nil,
      object_display_id: nil,
      is_object_linkable: true,
      freshworks_support_label: ''
    }
  end

  def mock_audit_log_service(entries)
    response = { data: entries, next_page_token: nil }
    allow_any_instance_of(FreshpipeServices::BaseService)
      .to receive(:from_consumer)
      .and_return(response)
  end

  describe 'GET /api/_/audit_logs/fetch' do
    context 'checklist template creation' do
      it 'returns audit log entry for checklist template creation', testID: 'TC-61814533' do
        template_name = 'Onboarding Checklist'
        expected_change = checklist_template_description('create', name: template_name)
        entry = build_audit_entry(
          action: I18n.t('admin.audit_log.action.create'),
          object_name: template_name,
          changes: [expected_change]
        )
        mock_audit_log_service([entry])

        fetch_audit_logs(type: 'checklist_template', headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        data = json['data']
        expect(data).to be_an(Array)
        expect(data.length).to eq(1)
        expect(data.first['object_type']).to eq('checklist_template')
        expect(data.first['object_name']).to eq(template_name)
        expect(data.first['changes'].first).to eq(expected_change)
      end
    end

    context 'checklist template update with details' do
      it 'returns audit log entry for checklist template update including item changes', testID: 'TC-61814534' do
        template_name = 'IT Setup Checklist'
        none_label = I18n.t('js_translations.none')
        expected_changes = [
          checklist_template_description('update.generic_template', name: template_name),
          checklist_template_description('update.name', old_name: 'Old Name', new_name: template_name),
          checklist_template_description('update.description', old_value: none_label, new_value: 'New description'),
          checklist_template_description('update.added_item', item_name: 'Setup VPN'),
          checklist_template_description('update.removed_item', item_name: 'Old Item'),
          checklist_template_description('update.marked_mandatory', item_name: 'Verify ID'),
          checklist_template_description('update.removed_mandatory', item_name: 'Optional Item'),
          checklist_template_description('update.modified_item', old_value: 'Old Title', new_value: 'New Title')
        ]
        entry = build_audit_entry(
          action: I18n.t('admin.audit_log.action.update'),
          object_name: template_name,
          changes: expected_changes
        )
        mock_audit_log_service([entry])

        fetch_audit_logs(type: 'checklist_template', headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['data'].first['changes']).to eq(expected_changes)
      end
    end

    context 'checklist template deletion' do
      it 'returns audit log entry for checklist template deletion', testID: 'TC-61814535' do
        template_name = 'Deprecated Checklist'
        expected_change = checklist_template_description('delete', name: template_name)
        entry = build_audit_entry(
          action: I18n.t('admin.audit_log.action.delete'),
          object_name: template_name,
          changes: [expected_change]
        )
        mock_audit_log_service([entry])

        fetch_audit_logs(type: 'checklist_template', headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        data = json['data'].first
        expect(data['changes'].first).to eq(expected_change)
      end
    end

    context 'checklist template enable/disable' do
      it 'returns audit log entry for enabling a checklist template', testID: 'TC-61814536' do
        template_name = 'Hardware Checklist'
        expected_changes = [
          checklist_template_description('update.generic_template', name: template_name),
          checklist_template_description('update.enabled', name: template_name)
        ]
        entry = build_audit_entry(
          action: I18n.t('admin.audit_log.action.update'),
          object_name: template_name,
          changes: expected_changes
        )
        mock_audit_log_service([entry])

        fetch_audit_logs(type: 'checklist_template', headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['data'].first['changes']).to eq(expected_changes)
      end

      it 'returns audit log entry for disabling a checklist template', testID: 'TC-61814537' do
        template_name = 'Software Checklist'
        expected_changes = [
          checklist_template_description('update.generic_template', name: template_name),
          checklist_template_description('update.disabled', name: template_name)
        ]
        entry = build_audit_entry(
          action: I18n.t('admin.audit_log.action.update'),
          object_name: template_name,
          changes: expected_changes
        )
        mock_audit_log_service([entry])

        fetch_audit_logs(type: 'checklist_template', headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['data'].first['changes']).to eq(expected_changes)
      end
    end

    context 'checklist template mapping (link/unlink)' do
      it 'returns audit log entry for linking a service item to a checklist template', testID: 'TC-61814538, TC-61823184' do
        template_name = 'Onboarding Checklist'
        item_name = 'Laptop Request'
        expected_change = checklist_template_description('link', item_name: item_name, checklist_name: template_name)
        entry = build_audit_entry(
          action: I18n.t('admin.audit_log.action.update'),
          object_name: template_name,
          object_type: 'checklist_template',
          changes: [expected_change]
        )
        mock_audit_log_service([entry])

        fetch_audit_logs(type: 'checklist_template', headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['data'].first['changes'].first).to eq(expected_change)
      end

      it 'returns audit log entry for unlinking a service item from a checklist template', testID: 'TC-61814539, TC-61823185' do
        template_name = 'Onboarding Checklist'
        item_name = 'Monitor Request'
        expected_change = checklist_template_description('unlink', item_name: item_name, checklist_name: template_name)
        entry = build_audit_entry(
          action: I18n.t('admin.audit_log.action.update'),
          object_name: template_name,
          object_type: 'checklist_template',
          changes: [expected_change]
        )
        mock_audit_log_service([entry])

        fetch_audit_logs(type: 'checklist_template', headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['data'].first['changes'].first).to eq(expected_change)
      end
    end

    context 'bold formatting in audit logs' do
      it 'displays checklist template name and item names in bold', testID: 'TC-61814540' do
        template_name = 'Security Checklist'
        item_name = 'Enable 2FA'
        expected_changes = [
          checklist_template_description('update.generic_template', name: template_name),
          checklist_template_description('update.added_item', item_name: item_name)
        ]
        entry = build_audit_entry(
          action: I18n.t('admin.audit_log.action.update'),
          object_name: template_name,
          changes: expected_changes
        )
        mock_audit_log_service([entry])

        fetch_audit_logs(type: 'checklist_template', headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        changes = json['data'].first['changes']
        changes.each do |change|
          expect(change).to include('<strong>')
          expect(change).to include('</strong>')
        end
        expect(changes.first).to eq(expected_changes.first)
        expect(changes.last).to eq(expected_changes.last)
      end
    end
  end
end
