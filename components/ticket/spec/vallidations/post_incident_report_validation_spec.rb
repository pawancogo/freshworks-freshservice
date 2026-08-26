# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Ticket::PostIncidentReportValidation, type: :unit do
  include ::Ticket::TicketsTestHelper
  include Ticket::PostIncidentReportHelper
  include WorkspacesHelper

  describe '#call' do
    let(:params) { { action: 'create' } }
    let(:ticket) { double('Helpdesk::Ticket') }

    it 'instantiates the corresponding validation class' do
      expect(described_class::Create).to receive(:new).with(params, params[:action], ticket)
      described_class.call(params, params[:action], ticket)
    end
  end

  describe 'Update validation for approvals' do
    let(:account) { @account }
    let(:agent) { @agent }
    let(:ticket) do
      Current::MajorIncident.mim_event!
      create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    end
    let!(:pir) { FactoryBot.create(:post_incident_report, ticket: ticket, workspace_id: ticket.workspace_id, updated_by: agent.id) }

    before do
      config = { approvals: { mandatory: true } }
      allow_any_instance_of(Ticket::PostIncidentReportValidation::Update).to receive(:get_pir_config).and_return(config)
      allow(ticket).to receive(:post_incident_report).and_return(pir) # Ensure the association is mocked
    end

    context 'when feature flag is on and approval is mandatory' do
      it 'fails if both state and content are updated' do
        params = { 'state' => 2, 'subject' => 'New Subject' }
        validator = described_class.call(params, 'update', ticket)
        expect(validator.valid?).to be false
        expect(validator.errors[:base]).to include('Content and state cannot be updated together when approval is mandated')
      end

      it 'fails if state is updated to published without approval' do
        pir.update!(approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        params = { 'state' => 2 }
        validator = described_class.call(params, 'update', ticket)
        expect(validator.valid?).to be false
        expect(validator.errors[:approval_status]).to include('Approval chain should be in approved status to publish')
      end

      it 'passes if state is updated to published with approval' do
        # Set specific approval statuses for testing - use update_column to bypass callbacks
        pir.update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        params = { 'state' => 2 }
        validator = described_class.call(params, 'update', ticket)
        expect(validator.valid?).to be true
      end

      it 'passes if only content is updated' do
        params = { 'subject' => 'New Subject' }
        validator = described_class.call(params, 'update', ticket)
        expect(validator.valid?).to be true
      end
    end

    context 'when approval is not mandatory' do
      before do
        config = { approvals: { mandatory: false } }
        allow_any_instance_of(Ticket::PostIncidentReportValidation::Update).to receive(:get_pir_config).and_return(config)
        allow_any_instance_of(Ticket::PostIncidentReportValidation::Update).to receive(:approval_mechanism_enabled?).and_return(false)
      end

      it 'passes even if both state and content are updated' do
        params = { 'state' => Helpdesk::PostIncidentReport.states[:published], 'subject' => 'New Subject' }
        validator = described_class.call(params, 'update', ticket)
        expect(validator.valid?).to be true
      end
    end

    context 'with edge cases' do
      it 'returns :other when validation scenario does not match' do
        params = { 'subject' => 'New Subject' }
        validator = described_class.call(params, 'update', ticket)
        expect(validator.send(:validation_scenario)).to eq(:other)
      end

      it 'handles nil post_incident_report gracefully' do
        allow(ticket).to receive(:post_incident_report).and_return(nil)
        params = { 'state' => Helpdesk::PostIncidentReport.states[:published] }
        validator = described_class.call(params, 'update', ticket)
        expect { validator.valid? }.not_to raise_error
      end
    end
  end

  describe Ticket::PostIncidentReportValidation::Create, type: :model do
    before do
      unless @account.features.major_incident?
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
      end
    end

    let(:ticket) do
      Current::MajorIncident.mim_event!
      create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    end

    let(:request_params) { post_incident_report_params(ticket.display_id) }

    subject { described_class.new(request_params, 'create', ticket) }

    describe '#validate :subject' do
      context 'when subject has wrong datatype' do
        let(:request_params) { post_incident_report_params(ticket.display_id).tap { |hsh| hsh[:subject] = Faker::Number.number(digits: 8).to_i } }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:subject, :datatype_mismatch)
        end
      end

      context 'when subject is not provided in params' do
        let(:request_params) { post_incident_report_params(ticket.display_id).except(:subject) }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:subject, :missing_field)
        end
      end

      context 'when subject is blank' do
        let(:request_params) { post_incident_report_params(ticket.display_id).tap { |hsh| hsh[:subject] = '' } }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:subject, :too_long_too_short)
        end
      end

      context 'when subject is more than max allowed characters' do
        let(:request_params) { post_incident_report_params(ticket.display_id).tap { |hsh| hsh[:subject] = Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING + 1) } }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:subject, :too_long_too_short)
        end
      end

      context 'with valid params' do
        let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }
        let(:request_params) do
          post_incident_report_params(ticket.display_id).tap do |hsh|
            hsh[:is_related_incident_enabled] = true
            hsh[:post_incident_report_template_id] = template.id
          end
        end
        it 'passes validator' do
          validator = subject
          expect(validator.valid?).to be_truthy
        end
      end
    end

    describe '#validate :content_html' do
      context 'when content_html has wrong datatype' do
        let(:request_params) { post_incident_report_params(ticket.display_id).tap { |hsh| hsh[:content_html] = Faker::Number.number(digits: 8).to_i } }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:content_html, :datatype_mismatch)
        end
      end

      context 'when content_html is not provided in params' do
        let(:request_params) { post_incident_report_params(ticket.display_id).except(:content_html) }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:content_html, :missing_field)
        end
      end
    end

    describe '#validate_mi_type' do
      context 'when the ticket is not a major incident' do
        before { allow(ticket).to receive(:major_incident?).and_return(false) }

        it 'adds an error to the errors hash' do
          subject.send(:validate_mi_type)
          expect(subject.errors).to be_of_kind(:ticket_type, :invalid_pir_action)
        end
      end

      context 'when the ticket is a major incident' do
        before { allow(ticket).to receive(:major_incident?).and_return(true) }

        it 'does not add an error to the errors hash' do
          subject.send(:validate_mi_type)
          expect(subject.errors).not_to include(:ticket_type)
        end
      end
    end

    describe '#validate :is_related_incident_enabled' do
      let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }

      context 'when is_related_incident_enabled has wrong datatype' do
        let(:request_params) do
          post_incident_report_params(ticket.display_id).tap do |hsh|
            hsh[:is_related_incident_enabled] = Faker::Number.number(digits: 8).to_i
            hsh[:post_incident_report_template_id] = template.id
          end
        end

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:is_related_incident_enabled, :datatype_mismatch)
        end
      end

      context 'when is_related_incident_enabled is not present' do
        let(:request_params) do
          post_incident_report_params(ticket.display_id).tap do |hsh|
            hsh[:post_incident_report_template_id] = template.id
          end
        end

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:is_related_incident_enabled, :missing_field)
        end
      end

      context 'when is_related_incident_enabled is blank/nil' do
        let(:request_params) do
          post_incident_report_params(ticket.display_id).tap do |hsh|
            hsh[:is_related_incident_enabled] = nil
            hsh[:post_incident_report_template_id] = template.id
          end
        end

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:is_related_incident_enabled, :datatype_mismatch)
        end
      end

      context 'when is_related_incident_enabled is valid' do
        let(:request_params) do
          post_incident_report_params(ticket.display_id).tap do |hsh|
            hsh[:is_related_incident_enabled] = true
            hsh[:post_incident_report_template_id] = template.id
          end
        end

        it 'passes validator' do
          validator = subject
          expect(validator.valid?).to be_truthy
        end
      end
    end

    describe '#validate_post_incident_report_template' do
      context 'when post_incident_report_template_id is present and valid' do
        let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }
        let(:request_params) do
          post_incident_report_params(ticket.display_id).tap do |hsh|
            hsh[:is_related_incident_enabled] = true
            hsh[:post_incident_report_template_id] = template.id
          end
        end

        it 'passes validator' do
          validator = subject
          expect(validator.valid?).to be_truthy
        end
      end

      context 'when post_incident_report_template_id is not present' do
        let(:request_params) do
          post_incident_report_params(ticket.display_id).tap do |hsh|
            hsh[:is_related_incident_enabled] = true
          end
        end

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:post_incident_report_template_id, :datatype_mismatch)
        end
      end

      context 'when post_incident_report_template_id is present and invalid' do
        let(:request_params) do
          post_incident_report_params(ticket.display_id).tap do |hsh|
            hsh[:is_related_incident_enabled] = true
            hsh[:post_incident_report_template_id] = Faker::Number.number(digits: 8).to_i
          end
        end

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:post_incident_report_template_id, :invalid_id)
        end
      end

      context 'when post_incident_report_template_id is nil' do
        let(:request_params) do
          post_incident_report_params(ticket.display_id).tap do |hsh|
            hsh[:is_related_incident_enabled] = true
            hsh[:post_incident_report_template_id] = nil
          end
        end

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:post_incident_report_template_id, :datatype_mismatch)
        end
      end
    end

    describe '#validate pir_present?' do
      context 'when pir already exists for a ticket' do
        let!(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
        end
      end
    end
  end

  describe Ticket::PostIncidentReportValidation::Update, type: :model do
    before do
      unless @account.features.major_incident?
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
      end
    end

    let(:request_params) { post_incident_report_params(ticket.display_id) }
    let(:ticket) do
      Current::MajorIncident.mim_event!
      create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    end

    subject { described_class.new(request_params, 'update', ticket) }

    describe '#validate :subject' do
      context 'when subject has wrong datatype' do
        let(:request_params) { post_incident_report_params(ticket.display_id).tap { |hsh| hsh[:subject] = Faker::Number.number(digits: 8).to_i } }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:subject, :datatype_mismatch)
        end
      end

      context 'when subject is not provided in params' do
        let(:request_params) { post_incident_report_params(ticket.display_id).except(:subject) }

        it 'passes validator' do
          validator = subject
          expect(validator.valid?).to be_truthy
        end
      end

      context 'when subject is blank' do
        let(:request_params) { post_incident_report_params(ticket.display_id).tap { |hsh| hsh[:subject] = '' } }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:subject, :too_long_too_short)
        end
      end

      context 'when subject is more than max allowed characters' do
        let(:request_params) { post_incident_report_params(ticket.display_id).tap { |hsh| hsh[:subject] = Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING + 1) } }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:subject, :too_long_too_short)
        end
      end

      context 'with valid params' do
        it 'passes validator' do
          validator = subject
          expect(validator.valid?).to be_truthy
        end
      end
    end

    describe '#validate :content_html' do
      context 'when content_html has wrong datatype' do
        let(:request_params) { post_incident_report_params(ticket.display_id).tap { |hsh| hsh[:content_html] = Faker::Number.number(digits: 8).to_i } }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:content_html, :datatype_mismatch)
        end
      end

      context 'when content_html is not provided in params' do
        let(:request_params) { post_incident_report_params(ticket.display_id).except(:content_html) }

        it 'passes validator' do
          validator = subject
          expect(validator.valid?).to be_truthy
        end
      end

      context 'with valid params' do
        it 'passes validator' do
          validator = subject
          expect(validator.valid?).to be_truthy
        end
      end
    end

    describe '#validate :state' do
      context 'when valid state is provided' do
        it 'passes validator' do
          validator = described_class.new({ state: Helpdesk::PostIncidentReport.states.values.sample }, 'update', ticket)
          expect(validator.valid?).to be_truthy
        end
      end

      context 'when invalid state is provided' do
        it 'fails validator' do
          validator = described_class.new({ state: Faker::Lorem.characters }, 'update', ticket)
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:state, :not_included)
        end
      end
    end

    describe '#validate_mi_type' do
      context 'when the ticket is not a major incident' do
        before { allow(ticket).to receive(:major_incident?).and_return(false) }

        it 'adds an error to the errors hash' do
          subject.send(:validate_mi_type)
          expect(subject.errors).to be_of_kind(:ticket_type, :invalid_pir_action)
        end
      end

      context 'when the ticket is a major incident' do
        before { allow(ticket).to receive(:major_incident?).and_return(true) }

        it 'does not add an error to the errors hash' do
          subject.send(:validate_mi_type)
          expect(subject.errors).not_to include(:ticket_type)
        end
      end
    end

    let(:validator) { Ticket::PostIncidentReportValidation.call(params, 'update', ticket) }
    let(:params) { {} }

    describe '#get_pir_config' do
      before do
        ::Config.where(workspace_id: ticket.workspace_id, config_type: ::Config::TYPES[:post_incident_reports]).destroy_all
      end

      context 'when a config record exists' do
        let(:config_data) { { approvals: { mandatory: true } } }
        before do
          FactoryBot.create(:config,
                            account_id: account.id,
                            workspace_id: ticket.workspace_id,
                            config_type: ::Config::TYPES[:post_incident_reports],
                            config: config_data)
        end

        it 'returns the config hash' do
          expect(validator.send(:get_pir_config)).to eq(config_data)
        end
      end

      context 'when no config record exists' do
        it 'returns an empty hash' do
          expect(validator.send(:get_pir_config)).to eq({})
        end
      end
    end
  end

  describe Ticket::PostIncidentReportValidation::Export, type: :model do
    before do
      unless @account.features.major_incident?
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
      end
    end

    let(:request_params) { post_incident_report_params(ticket.display_id).slice(:ticket_id) }
    let(:ticket) do
      Current::MajorIncident.mim_event!
      create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    end
    let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id) }

    subject { described_class.new(request_params, 'export', ticket) }

    context 'when type has invalid value' do
      let(:request_params) { post_incident_report_params(ticket.display_id).slice(:ticket_id).tap { |hsh| hsh[:type] = 'invalid' } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
        expect(validator.errors).to be_of_kind(:type, :not_included)
      end
    end

    context 'when type is not provided in params' do

      it 'validator fails' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end

    context 'with valid params' do
      let(:request_params) { post_incident_report_params(ticket.display_id).slice(:ticket_id).tap { |hsh| hsh[:type] = 'pdf' } }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end
  end
end
