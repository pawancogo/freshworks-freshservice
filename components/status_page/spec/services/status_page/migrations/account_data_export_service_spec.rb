# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe StatusPage::Migrations::AccountDataExportService, type: :serviceobject do
  include WorkspaceHelper

  let(:fst_account_id) { Faker::Number.number(digits: 8).to_i }
  subject { described_class.new(fst_account_id: fst_account_id) }

  describe '#call' do
    before do
      allow_any_instance_of(Account).to receive(:organisation_from_cache).and_return(Organisation.new(org_uid: Faker::Number.number(digits: 6), domain: Faker::Internet.domain_name, name: Faker::Company.name))
    end

    # Ensure current workspace has a primary email config (shared account may not have one, causing flakiness).
    before do
      next unless Workspace.current
      if Workspace.current.primary_email_config.blank?
        create_primary_email_config
        ec = @account.primary_email_config
        ec.update!(workspace_id: Workspace.current.display_id) if ec&.workspace_id.blank?
      end
    end

    let(:expected_data) do
      {
        organisation: {
          domain: @account.organisation_domain,
          freshid_org_uid: @account.organisation_from_cache.org_uid
        },
        account: {
          freshid_account_id: @account.freshid_account_id,
          product_account_id: @account.id,
          product_subdomain: @account.full_domain,
          state: StatusPage::Constants::ACCOUNT_STATUS[@account.subscription.state.to_sym],
          flags: @account.flags.slice(*StatusPage.temp_flags)
        },
        workspace: {
          id: Workspace.current.display_id,
          state: Workspace.current.state
        },
        email_config: {
          id: Workspace.current.primary_email_config.id,
          reply_email: Workspace.current.primary_email_config.reply_email,
          custom_mailbox: !!Workspace.current.primary_email_config.custom_mailbox,
          primary_role: Workspace.current.primary_email_config.primary_role
        }
      }
    end

    it 'exports account data to S3' do
      expect_any_instance_of(StatusPage::Migrations::DataHandlers::WriteService).to receive(:call).with(module_name: :account_data, data: expected_data)
      subject.call
    end

    it 'raises exception when export fails' do
      allow_any_instance_of(StatusPage::Migrations::DataHandlers::WriteService).to receive(:call).and_raise(StatusPage::Exceptions::ImportException.new('Error'))
      expect { subject.call }.to raise_error(StatusPage::Exceptions::ImportException, 'Error')
    end

    context 'when workspace has status page' do
      let(:it_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }

      before do
        it_workspace.make_current
        save_single_status_page_config
        expected_data[:workspace] = {
          id: it_workspace.display_id,
          state: it_workspace.state
        }
        expected_data[:account][:id] = StatusPage.account_config.config[:account_id]
        primary_email_config = it_workspace.primary_email_config
        expected_data[:email_config] = {
          id: primary_email_config.id,
          reply_email: primary_email_config.reply_email,
          custom_mailbox: !!primary_email_config.custom_mailbox,
          primary_role: primary_email_config.primary_role
        }
      end

      it 'exports account data to S3' do
        expect_any_instance_of(StatusPage::Migrations::DataHandlers::WriteService).to receive(:call).with(module_name: :account_data, data: expected_data)
        subject.call
      end
    end
  end
end
