# frozen_string_literal: true
require 'rails_helper'

RSpec.describe DataExportMailer, type: :mailer do
  include TicketHelper

  before(:each) do
    Portal.reset_current
    @account.make_current
    @agent.make_current

    Sidekiq::Worker.clear_all
    @account.data_exports.where(source: DataExport::EXPORT_TYPE[:pir_template]).each(&:destroy)
  end

  let(:user) { add_test_agent(@account) }
  let(:ticket) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
  end
  let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }
  let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }
  let(:export_params) do
    {
      exporter_type: 'pir_template',
      export_type: 'pir_template',
      format: Ticket::PostIncidentReport::Constants::ALLOWED_TEMPLATE_EXPORT_FORMAT.first,
      export_object_id: Faker::Number.number(digits: 4),
      account_id: Faker::Number.number(digits: 4),
      current_user_id: @agent.id,
      host: @account.full_domain,
      user_id: @agent.id,
    }
  end
  let(:url) { 'http://example.com/export' }
  let(:options) do
    {
      user: user,
      url: url,
      export_type: 'pir_template',
      export_params: export_params
    }
  end

  describe '#pir_export' do
    let(:options) { super().merge(pir: pir, export_type: 'pir') }
    let(:mail) { described_class.pir_export(options) }

    it 'sets the correct email headers' do
      expect(mail.to).to eq([user[:email]])
      expect(mail.from).to include('it@localhost.freshgenie.com')
      expect(mail.subject).to include('Export of Post Incident Report')
    end
  end

  describe '#pir_template_export' do
    let(:options) { super().merge(template: template) }
    let(:mail) { described_class.pir_template_export(options) }

    it 'sets the correct email headers' do
      expect(mail.to).to eq([user[:email]])
      expect(mail.from).to include('it@localhost.freshgenie.com')
      expect(mail.subject).to include("#{template.name} export file is ready")
    end

    it 'sets instance variables for the email template' do
      expect(mail.body.encoded).to include("Please find a copy of #{template.name} attached with this email.")
    end
  end

  describe '#location_export' do
    let(:mail) { described_class.location_export(options) }
    let(:options) do
      {
        user: user,
        url: url,
        type: 'location',
        domain: 'example.com',
        export_params: { from_email: 'no-reply@example.com' }
      }
    end

    it 'sets the correct email headers' do
      expect(mail.to).to eq([user.email])
      expect(mail.from).to include('no-reply@example.com')
      expect(mail.subject).to eq(
                                CustomTranslate.by_strategy(
                                  'export_data.location_export.subject',
                                  type: options[:type].capitalize,
                                  domain: options[:domain]
                                )
                              )
    end

    it 'renders the correct email body' do
      expect(mail.body.encoded).to include(url)
    end

    it 'includes the correct custom headers' do
      expect(mail['Auto-Submitted'].value).to eq('auto-generated')
      expect(mail['X-Auto-Response-Suppress'].value).to eq('DR, RN, OOF, AutoReply')
    end
  end

  describe '#workspace_export' do
    let(:mail) { described_class.workspace_export(options) }
    let(:options) do
      {
        user: user,
        url: url,
        type: 'workspace',
        domain: 'example.com',
        export_params: { from_email: 'no-reply@example.com' }
      }
    end

    it 'sets the correct email headers' do
      expect(mail.to).to eq([user.email])
      expect(mail.from).to include('no-reply@example.com')
      expect(mail.subject).to eq(
                                CustomTranslate.by_strategy(
                                  'export_data.workspace_export.subject',
                                  type: options[:type].capitalize,
                                  domain: options[:domain]
                                )
                              )
    end

    it 'renders the correct email body' do
      expect(mail.body.encoded).to include(url)
    end

    it 'includes the correct custom headers' do
      expect(mail['Auto-Submitted'].value).to eq('auto-generated')
      expect(mail['X-Auto-Response-Suppress'].value).to eq('DR, RN, OOF, AutoReply')
    end
  end

  describe '#client_export' do
    let(:mail) { described_class.workspace_export(options) }
    let(:options) do
      {
        user: user,
        url: url,
        type: 'Client',
        domain: 'example.com',
        export_params: { from_email: 'no-reply@example.com' }
      }
    end

    it 'sets the correct email headers' do
      allow_any_instance_of(Account).to receive(:msp?).and_return(true)
      allow_any_instance_of(Account).to receive(:mode).and_return('msp')
      options[:type] = WorkspaceService::Manager.get_service.label
      CustomTranslate.by_strategy(
        'export_data.workspace_export.subject',
        type: options[:type].capitalize,
        domain: options[:domain]
      )
    end
  end

  describe '#ticket_export email config resolution', account_mode: :msp do
    include Itil::ItilModuleHelper

    let(:department) { create_itil_department }
    let(:department_email_config) do
      email = "dept-#{rand(1000..9999)}@#{@account.full_domain}"
      config = @account.email_configs.new(
        to_email: email,
        reply_email: email,
        name: 'Department Email',
        active: true,
        department_id: department.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      )
      config.save(validate: false)
      config.update_column(:primary_role, true)
      config.reload
    end

    let(:base_export_params) do
      {
        start_date: 1.week.ago.to_s,
        end_date: Time.current.to_s,
        ticket_state_filter: 'all'
      }
    end

    let(:base_options) do
      {
        user: @agent,
        url: 'http://example.com',
        portal_name: 'Test Portal',
        domain: @account.full_domain,
        export_params: base_export_params
      }
    end

    context 'when from_email is in friendly format and matches an email config' do
      it 'extracts email using Mail::Address and uses the matching config' do
        config = department_email_config
        friendly_email = "#{config.name} <#{config.reply_email}>"
        options = base_options.deep_merge(export_params: { from_email: friendly_email })

        mail = described_class.ticket_export(options)

        expect(mail.from).to include(config.reply_email)
      end
    end

    context 'when from_email is plain email format and matches an email config' do
      it 'uses the matching email config' do
        config = department_email_config
        options = base_options.deep_merge(export_params: { from_email: config.reply_email })

        mail = described_class.ticket_export(options)

        expect(mail.from).to include(config.reply_email)
      end
    end

    context 'when from_email does not match any email config' do
      it 'falls back to account primary email config' do
        options = base_options.deep_merge(export_params: { from_email: 'unknown@nonexistent.com' })

        mail = described_class.ticket_export(options)

        expect(mail.from).to include('unknown@nonexistent.com')
      end
    end

    context 'when from_email is not provided' do
      it 'uses default friendly email from WorkspaceStrategies' do
        default_email = WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email')
        expected_address = Mail::Address.new(default_email).address

        mail = described_class.ticket_export(base_options)

        expect(mail.from).to include(expected_address)
      end
    end
  end

  describe '#ticket_export email config resolution', account_mode: :itsm do
    let(:workspace_email_config) do
      email = "workspace-#{rand(1000..9999)}@#{@account.full_domain}"
      config = @account.email_configs.new(
        to_email: email,
        reply_email: email,
        name: 'Workspace Email',
        active: true,
        workspace_id: Workspace.primary_workspace_display_id
      )
      config.save(validate: false)
      config.update_column(:primary_role, true)
      config.reload
    end

    let(:base_export_params) do
      {
        start_date: 1.week.ago.to_s,
        end_date: Time.current.to_s,
        ticket_state_filter: 'all'
      }
    end

    let(:base_options) do
      {
        user: @agent,
        url: 'http://example.com',
        portal_name: 'Test Portal',
        domain: @account.full_domain,
        export_params: base_export_params
      }
    end

    context 'when from_email is in friendly format and matches an email config' do
      it 'extracts email using Mail::Address and uses the matching config' do
        config = workspace_email_config
        friendly_email = "#{config.name} <#{config.reply_email}>"
        options = base_options.deep_merge(export_params: { from_email: friendly_email })

        mail = described_class.ticket_export(options)

        expect(mail.from).to include(config.reply_email)
      end
    end

    context 'when from_email is plain email format and matches an email config' do
      it 'uses the matching email config' do
        config = workspace_email_config
        options = base_options.deep_merge(export_params: { from_email: config.reply_email })

        mail = described_class.ticket_export(options)

        expect(mail.from).to include(config.reply_email)
      end
    end

    context 'when from_email does not match any email config' do
      it 'falls back to account primary email config' do
        options = base_options.deep_merge(export_params: { from_email: 'unknown@nonexistent.com' })

        mail = described_class.ticket_export(options)

        expect(mail.from).to include('unknown@nonexistent.com')
      end
    end

    context 'when from_email is not provided' do
      it 'uses default friendly email from WorkspaceStrategies' do
        default_email = WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('default_friendly_email')
        expected_address = Mail::Address.new(default_email).address

        mail = described_class.ticket_export(base_options)

        expect(mail.from).to include(expected_address)
      end
    end
  end
end
