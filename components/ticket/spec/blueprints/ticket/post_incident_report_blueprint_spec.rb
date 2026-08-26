# frozen_string_literal: true

require_relative '../../spec_helper'

module Ticket
  RSpec.describe PostIncidentReportBlueprint, type: :blueprint do
    include ::Ticket::TicketsTestHelper
    include WorkspacesHelper

    before do
      unless @account.features.major_incident?
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
      end
      allow(CloudAdapter::Storage).to receive(:store)
      allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
      allow(CloudAdapter::Storage).to receive(:delete)
    end

    let(:ticket) do
      Current::MajorIncident.mim_event!
      create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    end
    let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }
    let(:expectations) do
      [
        ['ticket_id', ticket.display_id],
        ['display_id', post_incident_report.display_id],
        ['subject', post_incident_report.subject],
        ['updated_by', @agent.id],
        ['state', Helpdesk::PostIncidentReport.states['draft']],
      ]
    end

    it 'should render basic fields' do
      expected_keys = %w(id)
      json = described_class.render_as_json(post_incident_report, view: :basic)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    # Can be cleaned up once itom_pir_templates is GA
    it 'should render central skeleton fields' do
      expected_keys = %w(subject ticket_id display_id state updated_by created_at updated_at id workspace_id)
      json = described_class.render_as_json(post_incident_report, view: :central_skeleton)
      (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
    end

    it 'should render central skeleton fields' do
      expected_keys = %w(subject ticket_id display_id state updated_by created_at updated_at id workspace_id is_related_incident_enabled post_incident_report_template_id)
      json = described_class.render_as_json(post_incident_report, view: :central_skeleton)
      (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
    end

    it 'should render central associations fields' do
      expected_keys = %w(ticket)
      json = described_class.render_as_json(post_incident_report, view: :central_associations)
      (json.keys & expected_keys).should be_eql(expected_keys)
      central_associations_value_check(json['ticket'])
    end

    it 'should render public_api_v2 fields' do
      expected_keys = %w(id created_at updated_at subject updated_by workspace_id ticket_id state related_incident_enabled content_html)
      json = described_class.render_as_json(post_incident_report, view: :public_api_v2)
      (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
    end

    it 'should render public_api_index fields' do
      expected_keys = %w(id created_at updated_at subject updated_by workspace_id ticket_id state related_incident_enabled)
      json = described_class.render_as_json(post_incident_report, view: :public_api_index)
      (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
    end

    context 'when account is ESM' do
      before do

        allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
      end

      let(:ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: primary_workspace.display_id)
      end

      it 'should render skeleton fields' do
        expected_keys = %w(subject ticket_id display_id state updated_by created_at updated_at id workspace_id)
        json = described_class.render_as_json(post_incident_report, view: :skeleton)
        (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
        skeleton_value_check(json)
      end

      it 'should render private_api fields' do
        expected_keys = %w(subject ticket_id state updated_by created_at updated_at id workspace_id content_html)
        json = described_class.render_as_json(post_incident_report, view: :private_api)
        (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
        private_api_value_check(json)
      end
    end

    it 'should render table_ui_private field' do
      expected_keys = %w(id created_at updated_at subject updated_by workspace_id ticket_id state)
      json = described_class.render_as_json(post_incident_report, view: :table_ui_private)
      (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
      table_ui_private_value_check(json)
    end

    private

    def skeleton_value_check(json)
      expectations << ['workspace_id', post_incident_report.workspace_id]

      expectations.each do |property, value|
        expect(json[property]).to eq(value)
      end
    end

    def central_associations_value_check(json)
      expectations = [
        ['display_id', ticket.display_id],
        ['id', ticket.id],
        ['human_display_id', ticket.human_display_id]
      ]
      expectations.each do |property, value|
        expect(json[property]).to eq(value)
      end
    end

    def private_api_value_check(json)
      expectations.reject! { |item| item[0] == 'display_id' }
      expectations << ['id', post_incident_report.display_id]
      skeleton_value_check(json)
    end

    def table_ui_private_value_check(json)
      expectations.reject! { |item| item[0] == 'display_id' }
      expectations.push(
        ['id', post_incident_report.display_id],
        ['workspace_id', post_incident_report.workspace_id],
        ['impacted_services', impacted_services]
      )
      expectations.each do |property, value|
        expect(json[property]).to eq(value)
      end
    end

    def impacted_services
      impacted_services = post_incident_report.ticket.config_service_items.pluck('name')
      impacted_services.presence
    end
  end
end
