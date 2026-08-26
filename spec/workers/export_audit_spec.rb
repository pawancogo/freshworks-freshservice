# frozen_string_literal: true
require 'spec_helper'
class AuditLogExport
  extend AuditLog::Export
end

describe ExportAudit do

  include Export::Util
  setup :activate_authlogic

  it { is_expected.to be_processed_in :itilExportQueue }

  it 'should execute only audit export worker' do
    params = {
      status: 2000,
      status_text: 'success',
      data: { export_url: 'https://s3.amazonaws.com/feeds-export-use/exports/abcd...' },
      webhook: true,
      portal: @account.name,
      current_user_id: @agent.id
    }
    allow_any_instance_of(ExportAudit).to receive(:process).and_return(nil)
    Sidekiq::Testing.inline! { SidekiqWorker.enqueue(ExportAudit, params) }
  end

  def get_audit_data
    {
      actor: { name: 'System', id: '11000343096', type: '0' },
      timestamp: 1667374645856,
      object: { type: 'account', name: 'arihantjain', id: '213799' },
      account_id: '213799',
      content: {
        "type": 'change_lifecycle',
        "properties": {
          "id": '1',
          "name": Faker::Name.name,
        },
        changes: { 'approvals': {'approvable_id': [nil, 2], 'approval_status': [nil, 0], 'approver': {'id': 1, 'name': 'Support afdsa', 'email': 'sample@freshservice.com'}, 'actionable_method': 6, 'actionable_type': 'Group', 'requested_for': {'id': 12, 'name': 'Import Created Agent - 1', 'email': 'newcreated1@asdfasdflkjhb.com'}} }, system_changes: [] },
      action: 'update'
    }
  end

  def get_invalid_audit_data
    {
      actor: { name: 'System', id: '11000343096', type: '0' },
      timestamp: 1667374645856,
      object: { type: 'test', name: 'arihantjain', id: '213799' },
      account_id: '213799',
      content: { type: 'test', properties: { cname: nil, actor: { name: 'System' }, full_domain: 'arihantjain.freshservice.com', name: 'arihantjain' }, changes: {}, system_changes: [] },
      action: 'update'
    }
  end

  it 'should execute entire audit log export process' do
    params = {
      status: 2000,
      status_text: 'success',
      data: { export_url: 'https://s3.amazonaws.com/feeds-export-use/exports/abcd...' },
      webhook: true,
      portal: @account.name,
      current_user_id: @agent.id
    }

    allow_any_instance_of(ExportAudit).to receive(:write_file_from_remote).and_return(nil)
    # Creating my own file similar to hypertrail that uploads in S3 so that we can avoid copying data from remote S3 URL
    random_id = UUIDTools::UUID.timestamp_create.hexdigest
    allow_any_instance_of(UUIDTools::UUID).to receive(:hexdigest).and_return(random_id)
    current_job_folder_path = "#{Rails.root}/tmp/export/#{@account.id}/audit/#{params[:current_user_id]}/#{random_id}"
    FileUtils.mkdir_p current_job_folder_path
    File.open("#{current_job_folder_path}/hypertrail_audit_data.json", 'w') { |f| f.write(get_audit_data.to_json) }
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(['Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>'])
    allow_any_instance_of(AuditLog::Transformers::ChangeConfig).to receive(:transform_description).and_return(['Removed agent <strong>NJ Test(niran@yopmail.com)</strong> from <strong>HR workspace</strong>'])
    allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return(nil)
    result = ExportAudit.new.perform(params)
    expect(result).to be_a Array
    expect(result.first).to eq("#{current_job_folder_path}.tar.gz")
  end

  it 'should execute entire audit log export process invalid type case' do
    params = {
      status: 2000,
      status_text: 'success',
      data: { export_url: 'https://s3.amazonaws.com/feeds-export-use/exports/abcd...' },
      webhook: true,
      portal: @account.name,
      current_user_id: @agent.id
    }

    allow_any_instance_of(ExportAudit).to receive(:write_file_from_remote).and_return(nil)
    # Creating my own file similar to hypertrail that uploads in S3 so that we can avoid copying data from remote S3 URL
    random_id = UUIDTools::UUID.timestamp_create.hexdigest
    allow_any_instance_of(UUIDTools::UUID).to receive(:hexdigest).and_return(random_id)
    current_job_folder_path = "#{Rails.root}/tmp/export/#{@account.id}/audit/#{params[:current_user_id]}/#{random_id}"
    FileUtils.mkdir_p current_job_folder_path
    File.open("#{current_job_folder_path}/hypertrail_audit_data.json", 'w') { |f| f.write(get_invalid_audit_data.to_json) }
    allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return(nil)
    result = ExportAudit.new.perform(params)
    expect(result).to be_a Array
    expect(result.first).to eq("#{current_job_folder_path}.tar.gz")
  end

  it 'should rescue and log the error in case of exception' do
    params = {
      status: 2000,
      status_text: 'success',
      data: { export_url: 'https://s3.amazonaws.com/feeds-export-use/exports/abcd...' },
      webhook: true,
      portal: @account.name,
      current_user_id: @agent.id
    }

    allow_any_instance_of(ExportAudit).to receive(:write_file_from_remote).and_return(nil)
    # Creating my own file similar to hypertrail that uploads in S3 so that we can avoid copying data from remote S3 URL
    random_id = UUIDTools::UUID.timestamp_create.hexdigest
    allow_any_instance_of(UUIDTools::UUID).to receive(:hexdigest).and_return(random_id)
    current_job_folder_path = "#{Rails.root}/tmp/export/#{@account.id}/audit/#{params[:current_user_id]}/#{random_id}"
    FileUtils.mkdir_p current_job_folder_path
    File.open("#{current_job_folder_path}/hypertrail_audit_data.json", 'w') { |f| f.write(get_invalid_audit_data.to_json) }
    allow_any_instance_of(DataExportMailer).to receive(:audit_log_export).and_raise(StandardError)
    expect(Rails.logger).to receive(:tagged).with('AUDITLOG-EXPORT').once
    ExportAudit.new.perform(params)
  end

  it 'should test assumed user data in audit log' do
    assumed_user_name, original_user_name = Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10)
    transformed_data = [
      {
        time: Time.zone.now.to_s,
        object_type: 'user',
        object_name: '=sum(100+1)',
        action: 'created',
        actor_name: assumed_user_name.dup,
        changes: ['data'],
        ip_address: 123,
        ori_actor_name: original_user_name.dup,
        workspace: {
          workspace_name: ''
        }
      }
    ]

    audit_log_export = Object.new.extend(AuditLog::Export)
    csv_file_path = Rails.root.join('audit_log.csv')
    File.delete(csv_file_path)  if File.exist?(csv_file_path)

    audit_log_export.populate_csv(transformed_data, 'audit_log', Rails.root.to_path)

    csv_data = CSV.read(csv_file_path)
    keys = csv_data.first
    values = csv_data.last

    expect(values[keys.find_index('Name')]).to eq("\"'=sum(100+1)\"")
    expect(values[keys.find_index('Performed by')]).to eq("#{assumed_user_name&.concat(" (#{I18n.t("js_translations.audit_logs.assumed_by", agent_name: original_user_name)})")}")
    File.delete(csv_file_path)  if File.exist?(csv_file_path)
  end

  it 'should test sanitize data in audit log if there is no data changed' do
    transformed_data = [
      {
        time: Time.zone.now.to_s,
        object_type: 'workflow',
        object_name: '=sum(100+1)',
        action: 'created',
        actor_name: "=1+2'\" ;,=1+2",
        changes: [''],
        ip_address: 123,
        workspace: {
          workspace_name: ''
        }
      }
    ]

    audit_log_export = Object.new.extend(AuditLog::Export)
    csv_file_path = Rails.root.join('audit_log.csv')
    File.delete(csv_file_path)  if File.exist?(csv_file_path)
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)

    audit_log_export.populate_csv(transformed_data, 'audit_log', Rails.root.to_path)

    csv_data = CSV.read(csv_file_path)
    expect(csv_data.size).to eq(1)
    File.delete(csv_file_path)  if File.exist?(csv_file_path)
  end

  it 'should include the freshworks support label in the audit log export for a freshworks agent' do
    user_name = Faker::Lorem.characters(number: 10)
    transformed_data = [
      {
        time: Time.zone.now.to_s,
        object_type: 'user',
        object_name: 'test user',
        action: 'created',
        actor_name: user_name,
        changes: ['data'],
        ip_address: 123,
        freshworks_support_label: 'Freshworks Support',
        workspace: { workspace_name: '' }
      }
    ]
    audit_log_export = Object.new.extend(AuditLog::Export)
    csv_file_path = Rails.root.join('audit_log.csv')
    File.delete(csv_file_path) if File.exist?(csv_file_path)
    audit_log_export.populate_csv(transformed_data, 'audit_log', Rails.root.to_path)
    csv_data = CSV.read(csv_file_path)
    keys = csv_data.first
    values = csv_data.last
    expect(values[keys.find_index('Performed by')]).to eq("#{user_name} (#{I18n.t('js_translations.fw_support_agent.title')})")
    File.delete(csv_file_path) if File.exist?(csv_file_path)
  end

end

RSpec.describe AuditLog::Export do
  include WorkspacesHelper
  context 'ESM Audit export test transform method' do
  end
end
