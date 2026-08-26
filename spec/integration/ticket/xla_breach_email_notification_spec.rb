# frozen_string_literal: true

# Validates XLA breach email notification after workspace seeding, using the same serialization as
# +EmailTemplatesController#show+ (+EmailNotificationBlueprint+ :private_api_show) — no HTTP round-trip.
# TC-61811610 / TC-61811627: new workspace → +Seeds::Workspace::Itsm::EmailNotifications+,
# then blueprint payload: subject template + i18n list name (+itil.ticket.xla_score_breached+).
#
require_relative '../../integration_spec_helper'

RSpec.describe 'XLA breach email notification (email template payload)', type: :request do
  include IntegrationTestHelpers
  include WorkspacesHelper

  let(:xla_notification_type) { EmailNotification::TICKET_XLA_SCORE_BREACHED }
  let(:seeded_agent_subject) { 'XLA breach: Ticket #{{ticket.id}} needs attention' }
  let(:expected_notification_list_name) do
    token = EmailNotification::TICKET_EMAIL_NOTIFICATION_TYPES[xla_notification_type]
    I18n.t("itil.ticket.#{token}")
  end

  before do
    make_account_current do |account|
      allow(account).to receive(:itsm_ticket_xla_policy?).and_return(true)
    end
    stub_request(:any, /formserv-staging\.freshworksapi\.com/).to_rack(FakeFormserv)
    stub_request(:any, /freshidtest\.local\.dev/).to_rack(FakeFreshid)
    stub_request(:any, /central-staging\.freshworksapi\.com/).to_rack(FakeCentralServ) if EnvHelper.mock_central?
    stub_request(:any, /mailservice\.email-stag\.com/).to_rack(FakeEmailServ) if EnvHelper.mock_email?
    stub_request(:any, /lego-stage\.freshworksapi\.com/).to_rack(FakeLegoServ) if EnvHelper.mock_lego?
  end

  # Mirrors +EmailTemplatesController#show+ → +render_view(EmailNotificationBlueprint, @item, 200, { ... })+
  def email_template_private_api_payload(itil_email_notification)
    EmailNotificationBlueprint.render_as_hash(
      itil_email_notification,
      view: :private_api_show,
      root: :email_template,
      agent_notification: true
    ).deep_stringify_keys
  end

  describe 'TC-61811610: XLA Breach Notification available (blueprint payload)' do
    it 'seeds XLA breach row on new workspace and blueprint subject matches seed', testID: 'TC-61811610' do
      new_workspace = nil
      make_account_current do |account|
        allow(account).to receive(:itsm_ticket_xla_policy?).and_return(true)
        @account = account
        new_workspace = create_workspace(name: "XLA-TC-61811610-#{SecureRandom.hex(4)}")
        new_workspace.make_current
      end

      seed_attrs = Seeds::Workspace::Itsm::EmailNotifications.xla_score_breached_notification_row(
        account_id: Account.current.id,
        workspace_id: new_workspace.display_id
      )
      xla_row = Itil::EmailNotification.find_by(
        account_id: Account.current.id,
        workspace_id: new_workspace.display_id,
        notification_type: xla_notification_type
      )
      expect(xla_row).to be_present, 'expected workspace seed to create TICKET_XLA_SCORE_BREACHED (see Seeds::Workspace::Itsm::EmailNotifications)'
      expect(xla_row.agent_subject_template).to eq(seed_attrs[:agent_subject_template])

      json = email_template_private_api_payload(xla_row)
      expect(json).to have_key('email_template')
      expect(json.dig('email_template', 'id')).to eq(xla_notification_type)
      expect(json.dig('email_template', 'enabled')).to be true
      expect(json.dig('email_template', 'subject')).to eq(seeded_agent_subject)
      expect(json.dig('email_template', 'body').to_s).to include('breached its XLA threshold')
    end
  end

  describe 'TC-61811627: template list name and subject (blueprint payload)' do
    it 'seeds XLA breach on new workspace; blueprint subject matches seed; i18n name is XLA Breach Notification', testID: 'TC-61811627' do
      new_workspace = nil
      make_account_current do |account|
        allow(account).to receive(:itsm_ticket_xla_policy?).and_return(true)
        @account = account
        new_workspace = create_workspace(name: "XLA-TC-61811627-#{SecureRandom.hex(4)}")
        new_workspace.make_current
      end

      seed_attrs = Seeds::Workspace::Itsm::EmailNotifications.xla_score_breached_notification_row(
        account_id: Account.current.id,
        workspace_id: new_workspace.display_id
      )
      xla_row = Itil::EmailNotification.find_by(
        account_id: Account.current.id,
        workspace_id: new_workspace.display_id,
        notification_type: xla_notification_type
      )
      expect(xla_row).to be_present, 'expected workspace seed to create TICKET_XLA_SCORE_BREACHED (see Seeds::Workspace::Itsm::EmailNotifications)'
      expect(xla_row.agent_subject_template).to eq(seed_attrs[:agent_subject_template])

      expect(expected_notification_list_name).to eq('XLA Breach Notification')

      json = email_template_private_api_payload(xla_row)
      expect(json.dig('email_template', 'subject')).to eq(seeded_agent_subject)
    end
  end
end
