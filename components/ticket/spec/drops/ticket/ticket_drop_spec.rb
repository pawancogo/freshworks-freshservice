# frozen_string_literal: true
require_relative '../../spec_helper'
require './components/ams/spec/helpers/ams/alerts_helper'
require 'time_helper_methods.rb'
require 'nokogiri'
require Rails.root.to_s.concat('/spec/lib/shared_examples/itam_placeholders_drop.rb')

describe ::Ticket::TicketDrop do
  include TicketHelper
  include GroupHelper
  include Catalog::ItemHelper
  include Itil::ChangeHelper
  include Ams::AlertsHelper
  include TimeHelperMethods
  include WorkspacesHelper
  include Ticket::TicketFieldsTestHelper
  include Itil::ModulesAssociationHelper
  include AttachmentHelper
  include JourneyHelper
  include TimeEntriesTestHelper
  include TimeTrackingServiceHelper

  setup :activate_authlogic
  before do
    @account.reload
    @account.make_current
    @category = create_service_category
  end

  let!(:test_ticket) { create_ticket({status: 2}, create_group(@account, {name: 'Ticket drop'})) }
  let(:item) { create_service_item(@category.id) }
  let(:service_request) { create_service_request({ requester_id: @agent.id }) }

  it_should_behave_like 'ItamPlaceholdersDrop', {module_name: 'ticket'}

  context 'ticket drop basic properties - ' do
    [:ticket_type, :group, :from_email, :description_html, :requester, :actual_requester, :requester_status_name,
     :source_name, :portal_name, :closed?, :active?, :major_ticket?, :minor_ticket?, :department_head, :human_display_id,
     :incident?, :service_request?, :attachments, :cloud_files, :source].each do |placeholder|
      it "should return #{placeholder}" do
        ticket = @account.tickets.first || test_ticket
        td = ::Ticket::TicketDrop.new(ticket)
        td.send(placeholder).should eql(ticket.send(placeholder))
      end
    end
  end

  describe '#resolution_notes' do
    context 'default_resolution_notes should return html resolution notes' do
      it 'resolution notes when it is added to ticket' do
        ticket = create_ticket({ resolution_notes: 'Resolution Notes...', responder_id: @account.agents.first.user.id })
        td = ::Ticket::TicketDrop.new(ticket)
        expect(td.default_resolution_notes).to be_eql('<div>Resolution Notes...</div>')
      end
      it 'nil when resolution notes is not added to ticket' do
        ticket = create_ticket({ status: 1, source: 2, resolution: false })
        td = ::Ticket::TicketDrop.new(ticket)
        expect(td.default_resolution_notes).to be_nil
      end
    end
  end

  describe '#client and contact placeholders' do
    context 'when account type is ITSM', account_mode: :itsm do
      it 'should resolve client and contact values to custom field values' do
        workspace = create_workspace
        field = create_custom_field('client', 'text', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        ticket = create_ticket({ workspace_id: workspace.display_id, custom_field: { field.name => 'test'} })
        td = ::Ticket::TicketDrop.new(ticket)
        expect(td.client).to be_eql('test')
        expect(td.contact).to be_nil
      end
    end

    context 'when account type is MSP', account_mode: :msp do
      it 'should resolve client and contact values to associations workspace and requester respectively' do
        workspace = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
        ticket = create_ticket({ workspace_id: workspace.display_id })
        td = ::Ticket::TicketDrop.new(ticket)
        expect(td.client).to be_eql(workspace)
        expect(td.contact).to be_eql(ticket.requester)
      end
    end
  end

  describe '#primary_alert' do
    let(:ams_ticket) { create_ticket({ status: 2, source: 14 }, create_group(@account, { name: 'Ticket drop' })) }

    context 'when AMS is enabled for that account' do
      before { allow(Ams).to receive(:enabled_in_current_account?).and_return(true) }

      context 'when ticket does not have source as alerts' do
        it 'returns primary_alert to be nil' do
          td = ::Ticket::TicketDrop.new(test_ticket)
          expect(td.primary_alert).to be_nil
        end
      end

      context 'when ticket has source as alerts' do
        it 'returns primary alert properties' do
          alert = sample_primary_alert
          td = ::Ticket::TicketDrop.new(ams_ticket)
          allow(Ams).to receive(:enabled_in_current_account?).and_return(true)
          allow_any_instance_of(Ams::TicketService).to receive(:primary_alert).and_return(Ams::Alert.new(alert).to_liquid)
          alert_attributes_for_wf.each do |field|
            next if %w(additional_info tags created_at occurrence_time acknowledged_by severity).include? field

            expect(td.primary_alert.send(field)).to be_eql(alert[field])
          end
          expect(td.primary_alert.tags).to be_eql(alert['tags'].join(', '))
          expect(td.primary_alert.additional_info).to be_eql(alert['additional_info'].to_json)
          expect(td.primary_alert.occurrence_time).to be_eql(alert['occurrence_time'].in_time_zone(@agent.time_zone).strftime(@account.date_type(:short_day_with_time_and_zone)))
          expect(td.primary_alert.created_at).to be_eql(alert['created_at'].in_time_zone(@agent.time_zone).strftime(@account.date_type(:short_day_with_time_and_zone)))
          expect(Ams::Constants::ALERT_SEVERITY[td.primary_alert.severity.to_sym]).to be_eql(alert['severity'])
        end
      end
    end

    context 'when AMS is NOT enabled for that account' do
      it 'returns primary_alert to be nil' do
        allow(Ams).to receive(:enabled_in_current_account?).and_return(false)
        td = ::Ticket::TicketDrop.new(test_ticket)
        expect(td.primary_alert).to be_nil
      end
    end
  end

  context 'ticket drop additional properties - ' do

    it 'should return human display id' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.id.should eql(test_ticket.human_display_id)
    end

    it 'should html escaped subject when escape is set' do
      begin
        test_ticket.subject = '<div>check<div>'
        test_ticket.save!
        test_ticket.escape_liquid_attributes = true
        td = ::Ticket::TicketDrop.new(test_ticket)
        td.subject.should eql(h(test_ticket.subject))
      ensure
        test_ticket.escape_liquid_attributes = false
      end
    end

    it 'should return subject when escape is not set' do
      test_ticket.subject = '<div>check<div>'
      test_ticket.save!
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.subject.should eql(test_ticket.subject)
    end

    it 'raw id should return returns id' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.raw_id.should eql(test_ticket.id)
    end

    it 'description_text should return description' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.description_text.should eql(test_ticket.description)
    end

    it 'description should return ticket attachments' do
      attachment = create_helpdesk_ticket_attachment(test_ticket.id)
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.description.should include(test_ticket.description_html)
      td.description.should include(attachment.content_file_name)
    ensure
      attachment.destroy
    end

    it 'description should return requested item attachments' do
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
      attachment = create_requested_item_attachment(requested_item.id)
      td = ::Ticket::TicketDrop.new(service_request)
      td.description.should include(service_request.description_html)
      td.description.should include(attachment.content_file_name)
    ensure
      requested_item.destroy
      attachment.destroy
    end

    it 'encode_id should return encode_display_id' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.encode_id.should eql(test_ticket.encode_display_id)
    end

    it 'agent should return responder' do
      test_ticket.responder = @account.agents.first.user
      test_ticket.save!
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.agent.should eql(test_ticket.responder)
    end

    it 'status should return status_name' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.status.should eql(test_ticket.status_name)
    end

    it 'status_id should return status' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.status_id.should eql(test_ticket.status)
    end

    it 'created_on should return created_at' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.created_on.should eql(test_ticket.created_at)
    end

    it 'modified_on should return updated_at' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.modified_on.should eql(test_ticket.updated_at)
    end

    it 'test priority' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.priority.should eql(TicketConstants.priority_list[test_ticket.priority])
    end

    it 'test problem' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.problem.should eql(test_ticket.problem)
    end

    it 'test claz_name' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.claz_name.should eql(test_ticket.class.name.demodulize)
    end

    it 'test current_portal_url' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      (td.current_portal_url.include?@account.full_domain).should be true
    end

    it 'test latest_public_comment' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      (td.latest_public_comment == test_ticket.latest_public_comment).should be true
    end

    it 'test department' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.department.should eql(test_ticket.department)
    end

    it 'test ticket_cc_list' do
      ticket = create_ticket(cc_emails: [Faker::Internet.email])
      td = ::Ticket::TicketDrop.new(ticket)
      (td.ticket_cc_list.size == ticket.cc_emails.size).should be true
    end

    it 'test ticket_sharer list' do
      ticket = create_ticket
      td = ::Ticket::TicketDrop.new(ticket)
      (td.ticket_sharers_list.size == ticket.cc_emails.size).should be true
    end

    it 'test support_ticket_view_tab_url' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      (td.support_ticket_view_tab_url.include?'?tab_type=related_tickets').should be true
    end

    it 'test planned effort' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      td.planned_effort.should eql(test_ticket.planned_effort)
    end

    it 'test full domain' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      (td.full_domain_url.include?@account.full_domain).should be true
    end

    it 'test portal url' do
      td = ::Ticket::TicketDrop.new(test_ticket)
      (td.portal_url.include?@account.full_domain).should be true
    end

    it 'test parent_change' do
      change = create_change
      ticket = create_ticket
      # ticket.itil_ticket.update(change_id: change.id)
      map_itil_records(ticket, change.id, :change, :link)
      td = ::Ticket::TicketDrop.new(ticket)
      td.parent_change.should eql(ticket.list_changes(skip_multiple: true))
      change.destroy
      ticket.destroy
    end

    it 'test tags' do
      ticket = create_ticket
      ticket.tags += [@account.tags.new(name: 'test_tag')]
      td = ::Ticket::TicketDrop.new(ticket)
      td.tags.should eql('test_tag')
      td.tags.should eql(ticket.tag_names.join(', '))
      ticket.destroy
    end

    it 'test parent_ticket' do
      parent_ticket = create_ticket
      child_ticket = create_ticket
      association = parent_ticket.minor_tickets_association.build(minor_ticket_id: child_ticket.id)
      association.save!
      td = ::Ticket::TicketDrop.new(child_ticket)
      td.parent_ticket.should eql(child_ticket.major_ticket)
      child_ticket.destroy
      parent_ticket.destroy
    end

    %I(category sub_category item_category).each do |ticket_field|
      it "test #{ticket_field}" do
        ticket = create_ticket
        td = ::Ticket::TicketDrop.new(ticket)
        td.send("#{ticket_field}_def").should eql ticket.send(ticket_field)
        ticket.destroy
      end
    end

    describe '#associated_service_ids' do
      let(:service) { FactoryBot.create(:cmdb_config_item) }
      before do
        test_ticket.cmdb_impacted_services.create(item_id: service.id)
      end

      it 'returns service_ids associated to the ticket' do
        td = ::Ticket::TicketDrop.new(test_ticket)
        expect(td.associated_service_ids).to eq(test_ticket.config_service_items.pluck(:display_id).join(','))
      end
    end

    describe '#associated_service_names' do
      let(:service) { FactoryBot.create(:cmdb_config_item) }
      before do
        test_ticket.cmdb_impacted_services.create(item_id: service.id)
      end

      it 'returns service_names associated to the ticket' do
        td = ::Ticket::TicketDrop.new(test_ticket)
        expect(td.associated_service_names).to eq(test_ticket.config_service_items.pluck(:name).join(','))
      end
    end

    describe '#mttd' do
      let(:alert) { sample_alert }

      context 'when ticket is MI ticket' do
        before do
          unless @account.features.major_incident?
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
          end
        end

        context 'when value is present' do
          it 'should return mean_time_to_detect' do
            Current::MajorIncident.mim_event!
            test_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
            allow(test_ticket).to receive(:primary_alert).and_return(Ams::Alert.new(alert))
            td = ::Ticket::TicketDrop.new(test_ticket)
            expect(td.mttd).to eq(formatted_time_diff(test_ticket.mean_time_to_detect.to_i))
          end
        end

        context 'when value is nil' do
          let(:test_ticket) do
            Current::MajorIncident.mim_event!
            create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
          end

          it 'should return mean_time_to_detect' do
            td = ::Ticket::TicketDrop.new(test_ticket)
            expect(td.mttd).to be_blank
          end
        end
      end

      context 'when ticket is not an MI ticket' do
        it 'returns nil' do
          td = ::Ticket::TicketDrop.new(test_ticket)
          expect(td.mttd).to be_blank
        end
      end
    end

    describe '#mtta' do
      let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
      before do
        unless @account.features.major_incident?
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            @account.features.major_incident.create
          end
        end
      end
      before_all { @account.features.oncall_scheduling.create }

      context 'when ticket is an MI ticket' do
        let(:ocs_ticket) do
          Current::MajorIncident.mim_event!
          create_ticket({ status: 2, subject: 'ocs ticket', ticket_type: TicketConstants::MAJOR_INCIDENT }, ocs_group)
        end

        context 'when value is present' do
          it 'returns mean_time_to_acknowledge' do
            ocs_ticket.acknowledged_by = @agent
            ocs_ticket.save
            td = ::Ticket::TicketDrop.new(ocs_ticket)
            expect(td.mtta).to eq(formatted_time_diff(ocs_ticket.mean_time_to_acknowledge.to_i))
          end
        end

        context 'when value is nil' do
          it 'returns mean_time_to_acknowledge' do
            td = ::Ticket::TicketDrop.new(ocs_ticket)
            expect(td.mtta).to be_blank
          end
        end
      end

      context 'when ticket is not an MI ticket' do
        let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }

        it 'returns nil' do
          td = ::Ticket::TicketDrop.new(ocs_ticket)
          expect(td.mtta).to be_blank
        end
      end
    end

    describe '#mttr' do
      context 'when ticket is an MI ticket' do
        before do
          unless @account.features.major_incident?
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
          end
        end

        it 'returns mean_time_to_resolve' do
          Current::MajorIncident.mim_event!
          ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts], status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample)
          td = ::Ticket::TicketDrop.new(ticket)
          expect(td.mttr).to eq(formatted_time_diff(ticket.mean_time_to_resolve.to_i))
        end
      end

      context 'when ticket is not an MI ticket' do
        let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample) }

        it 'returns nil' do
          td = ::Ticket::TicketDrop.new(ticket)
          expect(td.mttr).to be_blank
        end
      end
    end

    describe '#duration' do
      context 'when ticket is an MI ticket' do
        before do
          unless @account.features.major_incident?
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
          end
        end

        it 'returns duration' do
          Current::MajorIncident.mim_event!
          ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample)
          td = ::Ticket::TicketDrop.new(ticket)
          expect(td.duration).to eq(formatted_time_diff(ticket.duration.to_i))
        end
      end

      context 'when ticket is not an MI ticket' do
        let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample) }

        it 'returns nil' do
          td = ::Ticket::TicketDrop.new(ticket)
          expect(td.duration).to be_blank
        end
      end
    end
  end

  context 'Test timezone related fields - ' do

    before do
      @account.reload
      log_in(@agent)
    end

    let(:ticket) { create_ticket }

    { due_by: :due_by, fr_due_by: :frDueBy }.each do |drop_field, ticket_field|
      it "test #{drop_field}_time" do
        td = ::Ticket::TicketDrop.new(ticket)
        td.send("#{drop_field}_time").should eql(ticket.send(ticket_field).in_time_zone(User.current.time_zone).strftime(@account.date_type(:short_day_with_time_and_zone)))
      end

      it "test #{drop_field}_hrs" do
        td = ::Ticket::TicketDrop.new(ticket)
        td.send("#{drop_field}_hrs").should eql(ticket.send(ticket_field).in_time_zone(User.current.time_zone).strftime('%I:%M %p'))
      end
    end

    describe '#resolved_at' do
      let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample) }

      it 'returns resolved_at' do
        td = ::Ticket::TicketDrop.new(ticket)
        expect(td.resolved_at).to eq(ticket.resolved_at.in_time_zone(User.current.time_zone).strftime(@account.date_type(:short_day_with_time_and_zone)))
      end
    end

    describe '#wlm fields' do
      let(:test_ticket) { create_ticket({status: 2, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now}) }

      it 'test planned start date' do
        td = ::Ticket::TicketDrop.new(test_ticket)
        expect(td.planned_start_date).to eq(test_ticket.planned_start_date.in_time_zone(User.current.time_zone).strftime(@account.date_type(:short_day_with_time_and_zone)))
      end

      it 'test planned end date' do
        td = ::Ticket::TicketDrop.new(test_ticket)
        expect(td.planned_end_date).to eq(test_ticket.planned_end_date.in_time_zone(User.current.time_zone).strftime(@account.date_type(:short_day_with_time_and_zone)))
      end

      it 'should returns planned start date in IS0 8601 format' do
        td = ::Ticket::TicketDrop.new(test_ticket)
        expect(td.planned_start_date_iso).to eq(test_ticket.planned_start_date.utc.iso8601(3))
      end

      it 'should returns create at in IS0 8601 format' do
        td = ::Ticket::TicketDrop.new(test_ticket)
        expect(td.created_at_iso).to eq(test_ticket.created_at.utc.iso8601(3))
      end

      it 'should returns planned end end in IS0 8601 format' do
        td = ::Ticket::TicketDrop.new(test_ticket)
        expect(td.planned_end_date_iso).to eq(test_ticket.planned_end_date.utc.iso8601(3))
      end
      it 'should returns due by time in IS0 8601 format' do
        td = ::Ticket::TicketDrop.new(test_ticket)
        expect(td.due_by_time_iso).to eq(test_ticket.due_by.utc.iso8601(3))
      end
    end

    describe '#acknowledged_at' do
      let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
      let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
      before_all do
        @account.features.oncall_scheduling.create
      end

      it 'returns acknowledged_at' do
        ocs_ticket.update(acknowledged_by: User.current)
        td = ::Ticket::TicketDrop.new(ocs_ticket)
        expect(td.acknowledged_at).to eq(ocs_ticket.acknowledged_at.in_time_zone(User.current.time_zone).strftime(@account.date_type(:short_day_with_time_and_zone)))
      end
    end

    describe '#closed_at' do
      let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::CLOSED) }

      it 'returns closed_at' do
        td = ::Ticket::TicketDrop.new(ticket)
        expect(td.closed_at).to eq(ticket.closed_at.in_time_zone(User.current.time_zone).strftime(@account.date_type(:short_day_with_time_and_zone)))
      end
    end

    describe '#resolved_at_iso' do
      let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample) }

      it 'returns resolved_at in IS0 8601 format' do
        td = ::Ticket::TicketDrop.new(ticket)
        expect(td.resolved_at_iso).to eq(ticket.resolved_at.utc.iso8601(3))
      end
    end

    describe '#acknowledged_at_iso' do
      let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
      let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
      before_all do
        @account.features.oncall_scheduling.create
      end

      it 'returns acknowledged_at in IS0 8601 format' do
        ocs_ticket.update(acknowledged_by: User.current)
        td = ::Ticket::TicketDrop.new(ocs_ticket)
        expect(td.acknowledged_at_iso).to eq(ocs_ticket.acknowledged_at.utc.iso8601(3))
      end
    end

    describe '#closed_at_iso' do
      let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::CLOSED) }

      it 'returns closed_at in IS0 8601 format' do
        td = ::Ticket::TicketDrop.new(ticket)
        expect(td.closed_at_iso).to eq(ticket.closed_at.utc.iso8601(3))
      end
    end

    it 'should render custom date field in global workspace' do
      allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
      workspace = create_workspace
      field = create_custom_field(Faker::Lorem.characters(number: 7), 'date', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      ticket = create_ticket({ workspace_id: workspace.display_id, custom_field: { field.name => Time.zone.now } })
      string = "{{ ticket.#{field.field_display_name}_iso }}"
      expect(Liquid::Template.parse(string).render('ticket' => ::Ticket::TicketDrop.new(ticket))).to eq(ticket.send(field.name).utc.iso8601(3))
    end
  end

  context 'service request ticket drop properties - ' do

    let(:act_on) { create_service_request_ticket_with_custom_fields }

    before(:each) do
      log_in(@agent)
    end

    context 'basic properties - ' do
      before(:each) do
        @catalog_item = item
        @req_item = create_catalog_requested_item(service_request.id, @catalog_item.id, 1)
        @service_req = @req_item.service_request
      end

      it 'should load service_request_item_details' do
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        sr_item_details = sr_drop.service_request_item_details
        (sr_item_details.include? "Name: #{@catalog_item.name}").should be true
        (sr_item_details.include? ", Category: #{@catalog_item.category.name}").should be true
      end

      it 'should load service_request_item_details' do
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        sr_item_details = sr_drop.service_request_item_details
        (sr_item_details.include? "Name: #{@catalog_item.name}").should be true
        (sr_item_details.include? ", Category: #{@catalog_item.category.name}").should be true
      end

      it 'should not load service_request_item_details' do
        td = ::Ticket::TicketDrop.new(test_ticket)
        sr_item_details = td.service_request_item_details
        expect(sr_item_details).to eq(nil)
      end

      it 'should load with custom fields service_request_item_details' do
        act_on.reload
        sr_drop = ::Ticket::TicketDrop.new(act_on)
        sr_item_details = sr_drop.service_request_item_details
        (sr_item_details.include? "Name: #{act_on.catalog_items[0].name}").should be true
        (sr_item_details.include? ", Category: #{act_on.catalog_items[0].category.name}").should be true
      end

      it 'should load service_item_fields fields' do
        sr_drop = ::Ticket::TicketDrop.new(act_on)
        service_item_fields = sr_drop.service_item_fields
        (service_item_fields.is_a? String).should be true
        (service_item_fields.include? '<table ').should be true
        (service_item_fields.include? "#{act_on.catalog_items[0].name}").should be true
        (service_item_fields.include? "#{act_on.catalog_items[0].category.name}").should be true
      end

      it 'should load with custom fields formatted_service_item_fields' do
        context = Liquid::Context.new
        context.registers[:content_type] = Va::Webhook::Constants::JAVASCRIPT_OBJECT_NOTATION
        sr_drop = ::Ticket::TicketDrop.new(act_on)
        sr_drop.context = context
        formatted_catalog_item_fields = JSON.parse(sr_drop.formatted_service_item_fields)
        (formatted_catalog_item_fields.is_a? Array).should be true
        item_fields = formatted_catalog_item_fields.detect { |sr_item| sr_item['id'] == act_on.catalog_items.ids.first.to_i }
        item_fields.should_not be_nil
      end

      it 'should load formatted_service_item_fields' do
        context = Liquid::Context.new
        context.registers[:content_type] = Va::Webhook::Constants::JAVASCRIPT_OBJECT_NOTATION
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        sr_drop.context = context
        formatted_catalog_item_fields = JSON.parse(sr_drop.formatted_service_item_fields)
        (formatted_catalog_item_fields.is_a? Array).should be true
        item_fields = formatted_catalog_item_fields.detect { |sr_item| sr_item['id'] == @catalog_item.id }
        item_fields.should_not be_nil
        item_fields['name'].should eql(@catalog_item.name)
        item_fields['category'].should eql(@catalog_item.category.name)
      end

      it 'should load URL_ENCODED formatted_service_item_fields' do
        context = Liquid::Context.new
        context.registers[:content_type] = Va::Webhook::Constants::URL_ENCODED
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        sr_drop.context = context
        formatted_catalog_item_fields = sr_drop.formatted_service_item_fields
        (formatted_catalog_item_fields.is_a? Array).should be true
        item_fields = formatted_catalog_item_fields.detect { |sr_item| sr_item['id'] == @catalog_item.id }
        item_fields.should_not be_nil
        item_fields['name'].should eql(@catalog_item.name)
        item_fields['category'].should eql(@catalog_item.category.name)
      end

      it 'should load XML formatted_service_item_fields' do
        context = Liquid::Context.new
        context.registers[:content_type] = Va::Webhook::Constants::XML
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        sr_drop.context = context
        formatted_catalog_item_fields = Nokogiri::XML(sr_drop.formatted_service_item_fields)
        (formatted_catalog_item_fields.is_a? Array).should be false
      end

      it 'should not load give service request instead ticket formatted_service_item_fields' do
        context = Liquid::Context.new
        context.registers[:content_type] = Va::Webhook::Constants::JAVASCRIPT_OBJECT_NOTATION
        sr_drop = ::Ticket::TicketDrop.new(test_ticket)
        sr_drop.context = context
        formatted_catalog_item_fields = sr_drop.formatted_service_item_fields
        expect(formatted_catalog_item_fields.is_a?(Array)).to be false
      end

      it 'should load formatted_visible_service_item_fields' do
        context = Liquid::Context.new
        context.registers[:content_type] = Va::Webhook::Constants::JAVASCRIPT_OBJECT_NOTATION
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        sr_drop.context = context
        formatted_catalog_item_fields = JSON.parse(sr_drop.formatted_visible_service_item_fields)
        (formatted_catalog_item_fields.is_a? Array).should be true
        item_fields = formatted_catalog_item_fields.detect { |sr_item| sr_item['id'] == @catalog_item.id }
        item_fields.should_not be_nil
        item_fields['name'].should eql(@catalog_item.name)
        item_fields['category'].should eql(@catalog_item.category.name)
      end

      it 'should not load give service request instead ticket formatted_visible_service_item_fields' do
        context = Liquid::Context.new
        context.registers[:content_type] = Va::Webhook::Constants::JAVASCRIPT_OBJECT_NOTATION
        sr_drop = ::Ticket::TicketDrop.new(test_ticket)
        sr_drop.context = context
        formatted_catalog_item_fields = sr_drop.formatted_visible_service_item_fields
        expect(formatted_catalog_item_fields.is_a?(Array)).to be false
      end

      it 'test service_request_cost' do
        sr_drop = ::Ticket::TicketDrop.new(act_on)
        sr_drop.service_request_cost.should eql("#{act_on.account.currency_symbol} #{"%.2f" % act_on.catalog_items.first.cost}")
      end

      it 'test total_time_spent' do
        sr_drop = ::Ticket::TicketDrop.new(act_on)
        sr_drop.total_time_spent.should eql('00:00')
      end

      it 'test request_summary' do
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        (sr_drop.request_summary.include? '<table ').should be true
        (sr_drop.request_summary.include? @catalog_item.name).should be true
      end

      it 'test service_requested_for' do
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        (sr_drop.service_requested_for.include? @agent.deactivated_name).should be true
      end

      it 'test service_request_item_names' do
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        sr_drop.service_request_item_names.should eql(@catalog_item.name)
      end
    end

    it 'should load service_item_fields custom fields' do
      Sidekiq::Testing.inline! do
        @catalog_item = item
        @req_item = requested_item_value(@catalog_item, service_request)
        @service_req = @req_item.service_request
        SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        service_item_fields = sr_drop.service_item_fields
        (service_item_fields.is_a? String).should be true
        (service_item_fields.include? '<table ').should be true
        (service_item_fields.include? @catalog_item.name).should be true
        (service_item_fields.include? @catalog_item.category.name).should be true
        (service_item_fields.include? @req_item.requested_item_value.string_ri_01).should be true
      end
    end

    it 'should not load service_item_fields custom fields' do
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
        sr_drop = ::Ticket::TicketDrop.new(test_ticket)
        service_item_fields = sr_drop.service_item_fields
        expect(service_item_fields).to be_nil
      end
    end

    it 'should load visible_service_item_fields custom fields' do
      Sidekiq::Testing.inline! do
        @catalog_item = item
        @req_item = requested_item_value(@catalog_item, service_request)
        @service_req = @req_item.service_request
        SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        service_item_fields = sr_drop.visible_service_item_fields
        (service_item_fields.is_a? String).should be true
        (service_item_fields.include? '<table ').should be true
        (service_item_fields.include? @catalog_item.name).should be true
        (service_item_fields.include? @catalog_item.category.name).should be true
        (service_item_fields.include? @req_item.requested_item_value.string_ri_01).should be true
      end
    end

    it 'should load visible_service_item_fields custom fields without current user' do
      Sidekiq::Testing.inline! do
        allow(User).to receive(:current).and_return(nil)
        @catalog_item = item
        @req_item = requested_item_value(@catalog_item, service_request)
        @service_req = @req_item.service_request
        SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
        rule_data = {'action_data': {'action': [{'name': @catalog_item.fields.collect(&:name), 'property': 'hide'}]},
                     'condition_data': {"all": [{'name': 'first_name', 'value': @service_req.requester.name, 'operator': 'is', 'field_type': 'default_first_name', 'evaluate_on': 'requester' }]}}
        business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1, module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request])
        business_rule.name = Faker::Name.name
        business_rule.item_id = item.id
        business_rule.workspace_id = Workspace.primary_workspace_display_id
        business_rule.save(validate: false)
        sr_drop = ::Ticket::TicketDrop.new(@service_req)
        service_item_fields = sr_drop.visible_service_item_fields
        (service_item_fields.is_a? String).should be true
        (service_item_fields.include? '<table ').should be true
        (service_item_fields.include? @catalog_item.name).should be true
        (service_item_fields.include? @catalog_item.category.name).should be true
        (service_item_fields.include?(@catalog_item.fields.collect(&:name).first)).should be false
      end
    end

    it 'should not load visible_service_item_fields custom fields' do
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: item.id, to_db: true})
        sr_drop = ::Ticket::TicketDrop.new(test_ticket)
        service_item_fields = sr_drop.visible_service_item_fields
        expect(service_item_fields).to be_nil
      end
    end
  end

  context 'TimeEntryPlaceholdersHelper' do
    before(:each) do
      log_in(@agent)
    end

    context 'with advanced_time_tracking enabled' do
      before(:each) do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      end

      it 'should return proper value for the total_billable_hrs method' do
        test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]})
        ticket_drop = ::Ticket::TicketDrop.new(test_ticket)
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_itsm_time_entry_index(test_ticket, nil, @account.agents.first, {billable: true, timer_running: true, time_spent: 7200}))
        expect(ticket_drop.total_billable_hrs).to eq(2.0)
      end

      it 'should return proper value for the total_non_billable_hrs method' do
        test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]})
        ticket_drop = ::Ticket::TicketDrop.new(test_ticket)
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_itsm_time_entry_index(test_ticket, nil, @account.agents.first, {billable: false, timer_running: true, time_spent: 7200}))
        expect(ticket_drop.total_non_billable_hrs).to eq(2.0)
      end

      it 'should not throw error when no response is returned from the service' do
        test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]})
        ticket_drop = ::Ticket::TicketDrop.new(test_ticket)
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(nil)
        expect(ticket_drop.total_non_billable_hrs).to eq(0.0)
        expect(ticket_drop.total_billable_hrs).to eq(0.0)
      end

      it 'should return proper values for the total_billable_hrs when there is no billable time entries' do
        test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]})
        ticket_drop = ::Ticket::TicketDrop.new(test_ticket)
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_itsm_time_entry_index(test_ticket, nil, @account.agents.first, {billable: false, timer_running: true, time_spent: 7200}))
        expect(ticket_drop.total_billable_hrs).to eq(0.0)
      end

      it 'should return proper values for the total_non_billable_hrs when there is billable time entries' do
        test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]})
        ticket_drop = ::Ticket::TicketDrop.new(test_ticket)
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_itsm_time_entry_index(test_ticket, nil, @account.agents.first, {billable: true, timer_running: true, time_spent: 7200}))
        expect(ticket_drop.total_non_billable_hrs).to eq(0.0)
      end
    end

    describe '#associated_journey' do
      context 'when ticket is associated with a journey' do
        it 'should properly resolve the journey placeholder' do
          associated_journey_response = associated_journey_data(200)
          allow_any_instance_of(JourneyService::Client).to receive(:associated_journey).and_return(associated_journey_response)
          workspace = create_workspace
          ticket = create_ticket({ workspace_id: workspace.display_id })
          sr_drop = ::Ticket::TicketDrop.new(ticket)
          expected_response = associated_journey_response.dig(:journey_data).as_json
          expect(sr_drop.before_method('journey_data')).to eq(expected_response)
        end

        it 'should not resolve non journey placeholder' do
          associated_journey_response = associated_journey_data(200)
          allow_any_instance_of(JourneyService::Client).to receive(:associated_journey).and_return(associated_journey_response)
          workspace = create_workspace
          ticket = create_ticket({ workspace_id: workspace.display_id })
          sr_drop = ::Ticket::TicketDrop.new(ticket)
          expect(sr_drop.before_method('journey_dat')).to be(nil)
        end
      end
    end

  end

  context 'URLs placeholder rendering across account modes' do
    def setup_portal_assumptions
      allow(Rails.env).to receive(:staging?).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(false)
    end

    def create_portal
      setup_portal_assumptions
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
      portal.save!
      portal.reload
    end

    let(:portal) { create_portal }
    let(:workspace1) { create_workspace }

    it 'should render the workspace portal host in the URL' do
      ticket_drop = ::Ticket::TicketDrop.new(test_ticket)
      portal_url = ticket_drop.portal_url
      expect(portal_url).to_not(be_nil)
      expect(portal_url.include?("#{Account.current.full_domain}")).to be_truthy
    end

    it 'should render the workspace portal host in the URL with custom domain' do
      dept_id = @account.departments.first.id
      @new_user = add_agent(@account, role_ids: [ @account.roles.account_admin_role.id ], active: 1)
      @new_user.department_users.create(department_id: dept_id)
      portal.department_id = dept_id
      portal.save!
      portal.reload
      test_ticket.department_id = dept_id
      test_ticket.save!
      ticket_drop = ::Ticket::TicketDrop.new(test_ticket)
      portal_url = ticket_drop.portal_url
      public_url = ticket_drop.public_url
      expect(portal_url).to_not(be_nil)
      expect(portal_url.include?("#{portal.host}")).to be_truthy
      expected_public_url = Rails.application.routes.url_helpers.public_ticket_url(test_ticket.access_token, host: portal.host, protocol: test_ticket.url_protocol)
      expect(public_url).to eql(expected_public_url)
    end

    context 'MSP mode', account_mode: :msp do
      it 'should render portal URL correctly' do
        portal.workspace_ids = [ workspace1.display_id ]
        portal.save!
        portal.reload
        ticket = create_ticket({ workspace_id: workspace1.display_id })
        ticket_drop = ::Ticket::TicketDrop.new(ticket)
        portal_url = ticket_drop.portal_url
        public_url = ticket_drop.public_url
        expected_host = ticket.workspace.portal.host
        expect(portal_url).to_not(be_nil)
        expect(portal_url.include?("#{expected_host}")).to be_truthy
        expected_public_url = Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: expected_host, protocol: ticket.url_protocol)
        expect(public_url).to eql(expected_public_url)
      end

      it 'should return account full domain when no portal is associated to the client' do
        allow(test_ticket).to receive(:workspace).and_return(nil)
        ticket_drop = ::Ticket::TicketDrop.new(test_ticket)
        portal_url = ticket_drop.portal_url
        expect(portal_url).to include(Account.current.full_domain)
      end
    end
  end

end
