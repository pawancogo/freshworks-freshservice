# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Integrations::JiraWorker do
  include JiraHelper

  describe '#perform' do
    let(:local_ticket) { double('Ticket') }
    let(:local_problem) { double('Problem') }
    let(:local_change) { double('ItilChange') }
    let(:local_release) { double('Release') }
    let(:operation) { 'update' }
    let(:options) { { operation: operation } }

    before do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @installed_app = create_installed_application(@account)
      @jira_issue = Integrations::JiraIssue.new(@installed_app)
      params = {'webhookEvent' => 'jira:issue_updated', 'timestamp' => Time.now.to_i, 'changelog' => {
          'id' => '10300', 'items' => [
            {'field' => 'resolution', 'fieldtype' => 'jira', 'fieldId' => 'resolution', 'from' => nil, 'fromString' => nil, 'to' => '10000', 'toString' => 'Done'},
            {'field' => 'status', 'fieldtype' => 'jira', 'fieldId' => 'status', 'from' => '10001', 'fromString' => 'Selected for Development', 'to' => '10002', 'toString' => 'Done'}
          ]
        }}
      @jira_webhook = Integrations::JiraWebhook.new(params, nil, {})
      # allow(@account).to receive(:installed_app_data).with(Integrations::Constants::APP_NAMES[:jira]).and_return(@installed_app)
      allow(@installed_app).to receive(:decrypt_password).and_return('decrypted_password')
      allow(Rails.logger).to receive(:debug)
      allow(NewRelic::Agent).to receive(:notice_error)
      allow_any_instance_of(Integrations::JiraWorker).to receive(:exclude_attachment?).and_return(false)
      allow_any_instance_of(Integrations::JiraWorker).to receive(:allow_notes?).and_return(true)
    end

    context 'when no @installed_app' do
      it 'returns early' do
        allow(Account.current).to receive(:installed_app_data).with(Integrations::Constants::APP_NAMES[:jira]).and_return(nil)
        expect_any_instance_of(Integrations::JiraWorker).not_to receive(:exclude_attachment?)
        subject.perform(options)
      end
    end

    context 'when operation is notify' do
      let(:operation) { 'notify' }
      let(:params) { { event_type: 'issue_updated', issue_key: 'JIRA-123', user: 'alice' } }
      let(:options) { { operation: operation, params: params, remote_integratable_id: 1, selected_key: 'key' } }

      it 'calls update_local on Integrations::JiraWebhook' do
        expect(Integrations::JiraWebhook).to receive(:new).with(options[:params]).and_return(@jira_webhook)
        expect(@jira_webhook).to receive(:update_local).with(@installed_app, 1, 'key')
        subject.perform(options)
      end
    end

    context 'when operation is update' do
      let(:operation) { 'update' }
      let(:options) do
        {
          operation: operation,
          local_integratable_type: 'issue-tracking-ticket',
          local_integratable_id: 42,
          integrated_resource: { 'remote_integratable_id' => 99 }
        }
      end

      before do
        allow(Account.current).to receive_message_chain(:tickets, :find).with(42).and_return(local_ticket)
        allow(Integrations::JiraIssue).to receive(:new).with(@installed_app).and_return(@jira_issue)
        allow(@jira_issue).to receive(:update_desc)
        allow(@jira_issue).to receive(:update)
        allow(@jira_issue).to receive(:construct_attachment_params)
        allow(@jira_issue).to receive(:push_existing_notes_to_jira)
      end

      it 'calls update methods on Integrations::JiraIssue' do
        expect(@jira_issue).to receive(:update_desc).with(options, local_ticket)
        expect(@jira_issue).to receive(:update).with(options, false)
        expect(@jira_issue).to receive(:construct_attachment_params).with(99, local_ticket)
        expect(@jira_issue).to receive(:push_existing_notes_to_jira).with(99, local_ticket)
        subject.perform(options)
      end
    end

    context 'when operation is link_issue' do
      let(:operation) { 'link_issue' }
      let(:options) do
        {
          operation: operation,
          local_integratable_type: 'issue-tracking-problem',
          local_integratable_id: 43,
          integrated_resource: { 'remote_integratable_id' => 100 }
        }
      end

      before do
        allow(Account.current).to receive_message_chain(:problems, :find).with(43).and_return(local_problem)
        allow(Integrations::JiraIssue).to receive(:new).with(@installed_app).and_return(@jira_issue)
        allow(@jira_issue).to receive(:construct_attachment_params)
        allow(@jira_issue).to receive(:push_existing_notes_to_jira)
      end

      it 'calls construct_attachment_params and push_existing_notes_to_jira' do
        expect(@jira_issue).to receive(:construct_attachment_params).with(100, local_problem)
        expect(@jira_issue).to receive(:push_existing_notes_to_jira).with(100, local_problem)
        subject.perform(options)
      end
    end

    context 'when operation is something else' do
      let(:operation) { 'create' }
      let(:options) { { operation: operation } }
      let(:http_proxy) { double('HttpRequestProxy') }

      before do
        allow(HttpRequestProxy).to receive(:new).and_return(http_proxy)
        allow(Integrations::JiraWebhook).to receive(:new).with(@installed_app, http_proxy, options).and_return(@jira_webhook)
        allow(@jira_webhook).to receive(:send)
      end

      it 'calls send on @jira_webhook' do
        expect(@jira_webhook).to receive(:send).with(operation)
        subject.perform(options)
      end
    end

    context 'when local_integratable_type is issue-tracking-change' do
      let(:operation) { 'update' }
      let(:options) do
        {
          operation: operation,
          local_integratable_type: 'issue-tracking-change',
          local_integratable_id: 44,
          integrated_resource: { 'remote_integratable_id' => 101 }
        }
      end

      before do
        allow(Account.current).to receive_message_chain(:itil_changes, :find).with(44).and_return(local_change)
        allow(Integrations::JiraIssue).to receive(:new).with(@installed_app).and_return(@jira_issue)
        allow(@jira_issue).to receive(:update_desc)
        allow(@jira_issue).to receive(:update)
        allow(@jira_issue).to receive(:construct_attachment_params)
        allow(@jira_issue).to receive(:push_existing_notes_to_jira)
      end

      it 'handles issue-tracking-change type' do
        expect(@jira_issue).to receive(:update_desc).with(options, local_change)
        expect(@jira_issue).to receive(:update).with(options, false)
        expect(@jira_issue).to receive(:construct_attachment_params).with(101, local_change)
        expect(@jira_issue).to receive(:push_existing_notes_to_jira).with(101, local_change)
        subject.perform(options)
      end
    end

    context 'when local_integratable_type is issue-tracking-release' do
      let(:operation) { 'update' }
      let(:options) do
        {
          operation: operation,
          local_integratable_type: 'issue-tracking-release',
          local_integratable_id: 45,
          integrated_resource: { 'remote_integratable_id' => 102 }
        }
      end

      before do
        allow(Account.current).to receive_message_chain(:releases, :find).with(45).and_return(local_release)
        allow(Integrations::JiraIssue).to receive(:new).with(@installed_app).and_return(@jira_issue)
        allow(@jira_issue).to receive(:update_desc)
        allow(@jira_issue).to receive(:update)
        allow(@jira_issue).to receive(:construct_attachment_params)
        allow(@jira_issue).to receive(:push_existing_notes_to_jira)
      end

      it 'handles issue-tracking-release type' do
        expect(@jira_issue).to receive(:update_desc).with(options, local_release)
        expect(@jira_issue).to receive(:update).with(options, false)
        expect(@jira_issue).to receive(:construct_attachment_params).with(102, local_release)
        expect(@jira_issue).to receive(:push_existing_notes_to_jira).with(102, local_release)
        subject.perform(options)
      end
    end

    context 'when Timeout::Error is raised' do
      let(:operation) { 'update' }
      let(:options) do
        {
          operation: operation,
          local_integratable_type: 'issue-tracking-ticket',
          local_integratable_id: 42,
          integrated_resource: { 'remote_integratable_id' => 99 }
        }
      end

      before do
        allow(Account.current).to receive_message_chain(:tickets, :find).with(42).and_return(local_ticket)
        allow(Integrations::JiraIssue).to receive(:new).and_return(@jira_issue)
        allow(@jira_issue).to receive(:update_desc).and_raise(Timeout::Error.new('timeout'))
      end

      it 'rescues Timeout::Error and logs' do
        expect(Rails.logger).to receive(:debug).with(/Timeout error on jira updates/)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Timeout::Error))
        subject.perform(options)
      end
    end

    context 'when generic Exception is raised' do
      let(:operation) { 'update' }
      let(:options) do
        {
          operation: operation,
          local_integratable_type: 'issue-tracking-ticket',
          local_integratable_id: 42,
          integrated_resource: { 'remote_integratable_id' => 99 }
        }
      end

      before do
        allow(Account.current).to receive_message_chain(:tickets, :find).with(42).and_return(local_ticket)
        allow(Integrations::JiraIssue).to receive(:new).and_return(@jira_issue)
        allow(@jira_issue).to receive(:update_desc).and_raise(StandardError.new('fail'))
      end

      it 'rescues Exception and logs' do
        expect(Rails.logger).to receive(:debug).with(/Jira rescue updates Failed/)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))
        subject.perform(options)
      end
    end
  end
end
