# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Helpdesk::PostIncidentReportTemplate, type: :model do
  include ::Ticket::TicketsTestHelper
  include WorkspacesHelper

  before_all do
    @account.make_current
  end

  before(:each) do
    unless @account.features.major_incident?
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        @account.features.major_incident.create
      end
    end
    allow(CloudAdapter::Storage).to receive(:store)
  end

  let(:ticket) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
  end

  describe 'associations' do
    it { should belong_to(:workspace).with_primary_key(:display_id).inverse_of(:post_incident_report_templates) }
    it { should belong_to(:account) }
    it { should have_many(:post_incident_reports).inverse_of(:post_incident_report_template).dependent(:nullify) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name).on(:create) }
    it { should validate_presence_of(:template_data).on(:create) }

    it 'validates enum state' do
      should define_enum_for(:state).with_values(active: 1, inactive: 0)
    end
  end

  describe 'callbacks' do
    let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }
    let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, post_incident_report_template_id: template.id) }

    # Model specs do not reset User.current globally; one example sets @agent as current.
    after { User.reset_current }

    it 'nullifies post_incident_report_template_id on associated post_incident_reports before destroy' do
      pir = post_incident_report
      expect { template.destroy }.to change { pir.reload.post_incident_report_template_id }.from(template.id).to(nil)
    end

    it 'enqueues the UpdateWorker job with correct arguments' do
      @agent.make_current
      expect(SidekiqWorker).to receive(:enqueue).with(
        Ticket::PostIncidentReport::UpdateWorker,
        current_user_id: @agent.id,
        template_id: template.id,
        workspace_id: template.workspace_id,
        params:
        {
          post_incident_report_template_id: nil
        }
      )
      template.deleted = true
      template.save
    end
  end
end
