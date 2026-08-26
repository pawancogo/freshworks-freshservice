require_relative '../../spec_helper'

describe ::Ticket::TicketBlueprint do
    include TicketHelper
    include Itil::ItilModuleHelper
    include Itil::ProblemHelper
    include Itil::ChangeHelper
    include Cmdb::CmdbTestHelper
    include AttachmentHelper
    include WorkspaceHelper
    include TimeTrackingServiceHelper
    include GroupHelper
    include BusinessCalendarsHelper

    before do
      @account.reload
        stub_attachment_virus_check
        stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        @test_ticket = create_ticket({status: 3, requester_id: @agent.id, attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
        } })
        ci_type = @account.ci_types.presence&.sample
        if ci_type.present?
          @test_config_item = ci_type.config_items.create(name: Faker::Name.name)
          @test_ticket.update({ 'cmdb_requests_attributes' => { 'item_ids' => @test_config_item.id.to_s } })
        else
          @test_config_item = nil
        end
        @test_child_ticket = create_ticket({status: 3, requester_id: @agent.id})
        @itil_ticket = @test_ticket.build_itil_ticket(requested_for: @test_ticket.requester_id)
        @itil_ticket.save!
        @test_problem = create_problem({ requester_id: @account.requesters.first.id })
        @test_change = create_change({ requester_id: @account.requesters.first.id })
        @test_change_cause = create_change({ requester_id: @account.requesters.first.id })
        @association = @test_ticket.minor_tickets_association.build(minor_ticket_id: @test_child_ticket.id)
        @association.save!
        Itil::MultiAssociationService.call(base_item: @test_ticket, associated_items: @test_problem.id, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :link)
        Itil::MultiAssociationService.call(base_item: @test_ticket, associated_items: @test_change.id, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change], action: :link)
        Itil::MultiAssociationService.call(base_item: @test_ticket, associated_items: @test_change_cause.id, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change_cause], action: :link)
    end

    it "should render basic fields" do
        expected_keys = %w(id)
        json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :basic)
        (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it "should render skeleton fields" do
        expected_keys = %w(subject group_id department_id category sub_category item_category requester_id responder_id due_by fr_escalated deleted spam email_config_id fwd_emails reply_cc_emails cc_emails is_escalated fr_due_by id created_at updated_at ticket_type display_id human_display_id to_email requester_name status source priority urgency impact responder_email sla_policy department_name responder_name group_name)
        json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :skeleton)
        (json.keys & expected_keys).should be_eql(expected_keys)
        skeleton_value_check(json)
    end

    it "should render associated skeleton fields" do
        expected_keys = %w(subject group_id department_id category sub_category item_category requester_id responder_id due_by fr_escalated deleted spam email_config_id fwd_emails reply_cc_emails cc_emails is_escalated fr_due_by id created_at updated_at ticket_type display_id human_display_id to_email requester_name status source priority urgency impact)
        json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :associated_skeleton)
        (json.keys & expected_keys).should be_eql(expected_keys)
        associated_skeleton_value_check(json)
    end

    it "should render central heavy fields" do
        global_ws = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
        workspace = create_workspaces
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:workspace).and_return(workspace))
        create_priority_matrix = PriorityMatrix.create(priority_values: {'3_3' => '4', '2_3' => '3'}, enabled: true, workspace_id: workspace.display_id)
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        test_ticket = create_ticket({status: 3, requester_id: @agent.id, attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
        }, workspace_id: workspace.display_id})
        expected_keys = %w(description description_html watchers agent_notifiers group_agent_ids tags custom_fields first_response_time resolved_at closed_at assigned_at avg_response_time_chrs avg_response_time_bhrs first_resp_time_bhrs avg_response_time_bhrs_in_ms avg_response_time_chrs_in_ms acknowledged_at approval_status is_merged_ticket resolution_time_taken requester_update_count)
        json = ::Ticket::TicketBlueprint.render_as_json(test_ticket, view: :central_heavy_fields)
        (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
        central_heavy_fields_value_check(json)
    ensure
        global_ws.destroy
        workspace.destroy
        create_priority_matrix.destroy
    end


    it 'should render note count fields' do
      expected_keys = %w(private_note_count public_note_count agent_reply_count customer_reply_count)
      json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :note_count)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render associated skeleton extended fields' do
      expected_keys = %w(private_note_count public_note_count agent_reply_count customer_reply_count subject group_id department_id category sub_category item_category requester_id responder_id due_by fr_escalated deleted spam email_config_id fwd_emails reply_cc_emails cc_emails is_escalated fr_due_by id created_at updated_at ticket_type display_id human_display_id to_email requester_name status source priority urgency impact inbound_count first_response_time resolved_at closed_at assigned_at avg_response_time_chrs avg_response_time_bhrs first_resp_time_bhrs avg_response_time_bhrs_in_ms avg_response_time_chrs_in_ms acknowledged_at is_merged_ticket)
      json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :associated_skeleton_extended)
      (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
      associated_skeleton_value_check(json)
    end

    it 'should render central skeleton fields' do
      expected_keys = %w(private_note_count public_note_count agent_reply_count customer_reply_count parent_ticket_id fcr_violation resolution_status first_response_status agent_reassigned_count group_reassigned_count child_tickets_count reopened_count associated_ci_count task_count total_cost total_qty_requested resolution_time_bhrs first_response_group_id first_response_department_id first_response_agent_id ticket_created_by approval_status)
      json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :central_skeleton)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render central skeleton lite fields' do
      expected_keys = %w(id display_id human_display_id)
      json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :central_skeleton_lite)
      (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
    end

    it 'should render central_ticket_state_fields' do
        expected_keys = %w(first_response_time resolved_at closed_at assigned_at avg_response_time_chrs avg_response_time_bhrs first_resp_time_bhrs avg_response_time_bhrs_in_ms avg_response_time_chrs_in_ms acknowledged_at promoted_at)
        json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :central_ticket_state_fields)
        (json.keys & expected_keys).should be_eql(expected_keys)
    end

    context 'when advanced_time_tracking is enabled (MSP)', account_mode: :msp do
      before do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
        allow_any_instance_of(Account).to receive(:advanced_time_tracking?).and_return(true)
      end

      it 'should not give total_time_spent and timer_active_agents when advanced_time_tracking enabled (MSP)' do
        @account.users.last.make_current
        json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :private_api_show)
        expect(json).to be_a(Hash)
        expect(json.keys).to include('total_time_spent', 'timer_active_agents', 'subject', 'id', 'display_id', 'status', 'created_at', 'updated_at')
        expect(json.keys.size).to be > 50
      end

      it 'should not error our when the time tracking service is not available' do
        allow_any_instance_of(Account).to receive(:advanced_time_tracking?).and_return(true)
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(nil)
        @account.users.last.make_current
        json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :private_api_show)
        expect(json).to be_a(Hash)
        expect(json.keys).to include('total_time_spent', 'timer_active_agents', 'subject', 'id', 'display_id', 'status', 'created_at', 'updated_at')
        expect(json.keys.size).to be > 50
      end
    end

    it 'should render irp suggestion in private table view' do
      expected_keys = %w(id display_id human_display_id route_iq_agent_suggestion_not_applied)
      @account.users.last.make_current
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :table_ui_private)
      (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
    end

    describe 'assets association in :public_show view' do
        quantity = Faker::Number.number(digits: 2)
        let(:cmdb_request_double) do
            double('CmdbRequest').tap do |dbl|
            allow(dbl).to receive(Cmdb::Request.quantity_field.to_sym).and_return(quantity)
            end
        end
        let(:ticket) { create_ticket(ticket_type: 'Service Request') }
        let(:asset) do
            create_config_item(
            name: 'Logitech Mouse',
            ci_type_id: @account.ci_types.consumable.id,
            level_field_attributes: {
                "quantity_#{@account.ci_types.consumable.id}" => quantity
            }
            )
        end

        before do
            Cmdb::Request.create!(requestable_id: ticket.id, item_id: asset.id, Cmdb::Request.quantity_field => quantity)
        end

        context 'when ticket is NOT a loaner service request' do
            it 'returns config_items with correct quantity' do
                allow(ticket).to receive(:loaner_service_request?).and_return(false)
                allow(ticket).to receive_message_chain(:config_items, :exclude_archived_ws).and_return([asset])
                allow(ticket).to receive(:cmdb_requests).and_return(double(find_by: cmdb_request_double))

                json = ::Ticket::TicketBlueprint.render_as_json(ticket, view: :public_show, sideload_options: ['assets'])
                expect(json['assets'].first['quantity']).to eq(quantity)
            end
        end

        it 'returns empty array if no assets' do
            allow(ticket).to receive(:loaner_service_request?).and_return(false)
            allow(ticket).to receive_message_chain(:config_items, :exclude_archived_ws).and_return([])
            allow(ticket).to receive(:cmdb_requests).and_return(double(find_by: nil))

            json = ::Ticket::TicketBlueprint.render_as_json(ticket, view: :public_show, sideload_options: ['assets'])
            expect(json['assets']).to eq([])
        end
    end

    context 'status_page_details' do
        let(:expected_keys) { %w(status_page_ref_id) }

        context 'when status page feature is enabled' do
            before_all do
                @account.features.status_page.create
            end

            context 'when ticket type is incident' do
                it 'should render the field' do
                    json = described_class.render_as_json(@test_ticket, view: :status_page_details)
                    (json.keys & expected_keys).should be_eql(expected_keys)
                end
            end

            context 'when ticket type is major incident' do
                before do
                    @test_ticket.update(ticket_type: TicketConstants::MAJOR_INCIDENT)
                end
                it 'should render the field' do
                    json = described_class.render_as_json(@test_ticket, view: :status_page_details)
                    (json.keys & expected_keys).should be_eql(expected_keys)
                end
            end

            context 'when ticket type is other than incident or major incident' do
                before do
                    @test_ticket.update(ticket_type: TicketConstants::SERVICE_REQUEST)
                end
                it 'should not render the field' do
                    json = described_class.render_as_json(@test_ticket, view: :status_page_details)
                    expect(json).to be_blank
                end
            end
        end

        context 'when status page feature is disabled' do
            before_all do
                @account.features.status_page.destroy
            end

            it 'should not render the field' do
                json = described_class.render_as_json(@test_ticket, view: :status_page_details)
                expect(json).to be_blank
            end
        end
    end

    context 'Central - Route Iq' do
        it 'should push required properties' do
            json = described_class.render_as_json(@test_ticket, view: :associated_skeleton)
            expect(json.keys).to include(*route_iq_expected_fields)
        end

        def route_iq_expected_fields
            %w(id workspace_id workspace_type sla_in_business_hour business_calendar_id group_id responder_id)
        end
    end

    context 'Public transactional APIs' do
        it 'should render parent ticket details when ticket is a child ticket' do
            expected_keys = %w(related_tickets)
            expected_fields = %w(parent_id)
            @associate_ticket = create_ticket({status: 3, requester_id: @agent.id})
            association = @test_ticket.minor_tickets_association.build(minor_ticket_id: @associate_ticket.id)
            association.save!
            json = described_class.render_as_json(@associate_ticket.reload, view: :public_show, sideload_options: expected_keys)
            (json.keys & expected_keys).should be_eql(expected_keys)
            (json['related_tickets'].keys).should be_eql(expected_fields)
            (json['related_tickets']['parent_id']).should be_eql(@test_ticket.display_id)
        end
        it 'should render public show fields with related tickets' do
            expected_keys = %w(related_tickets)
            expected_fields = %w(id subject status priority agent requester)
            @associate_ticket = create_ticket({status: 3, requester_id: @agent.id})
            association = @test_ticket.minor_tickets_association.build(minor_ticket_id: @associate_ticket.id)
            association.save!
            json = described_class.render_as_json(@test_ticket.reload, view: :public_show, sideload_options: expected_keys)
            (json.keys & expected_keys).should be_eql(expected_keys)
            (json['related_tickets']['child_tickets_details'][0].keys).should be_eql(expected_fields)
        end

        it 'should render public show fields with related archived tickets' do
            expected_keys = %w(related_tickets)
            expected_fields = %w(id subject status priority agent requester)
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            # Create regular child tickets first
            regular_child_ticket = create_ticket({status: 3, requester_id: @agent.id})
            association = @test_ticket.minor_tickets_association.build(minor_ticket_id: regular_child_ticket.id)
            association.save!
            # Create child ticket that will be archived
            test_child_ticket = create_ticket({status: 3, requester_id: @agent.id})
            archived_child_ticket = @test_ticket.reload.minor_archived_tickets.create!(ticket_id: test_child_ticket.reload.id, lego_uuid: Faker::Lorem.characters(number: 6), status: 3)
            archived_child_ticket.save!
            archived_child_ticket = archived_child_ticket.reload
            json = described_class.render_as_json(@test_ticket.reload, view: :public_show, sideload_options: expected_keys)
            (json.keys & expected_keys).should be_eql(expected_keys)
            # Should include both regular and archived child tickets
            expect(json['related_tickets']['child_ids']).to include(regular_child_ticket.display_id)
            expect(json['related_tickets']['child_ids']).to include(archived_child_ticket.display_id)
            (json['related_tickets']['child_tickets_details'][0].keys).should be_eql(expected_fields)
        end

        it 'should not include archived child tickets when MAX_CHILD_TICKETS_COUNT is reached' do
            expected_keys = %w(related_tickets)
            expected_fields = %w(id subject status priority agent requester)
            allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
            @test_ticket.minor_tickets_association.destroy_all
            @test_ticket.minor_archived_tickets.destroy_all
            # Create regular child tickets first
            regular_child_ticket = create_ticket({status: 3, requester_id: @agent.id})
            association = @test_ticket.minor_tickets_association.build(minor_ticket_id: regular_child_ticket.id)
            association.save!
            # Create child ticket that will be archived
            test_child_ticket = create_ticket({status: 3, requester_id: @agent.id})
            archived_child_ticket = @test_ticket.reload.minor_archived_tickets.create!(ticket_id: test_child_ticket.reload.id, lego_uuid: Faker::Lorem.characters(number: 6), status: 3)
            archived_child_ticket.save!
            ::Ticket::BlueprintHelpers::Ticket::MAX_CHILD_TICKETS_COUNT = 1
            json = described_class.render_as_json(@test_ticket.reload, view: :public_show, sideload_options: expected_keys)
            (json.keys & expected_keys).should be_eql(expected_keys)
            expect(json['related_tickets']['child_ids']).to include(regular_child_ticket.display_id)
            expect(json['related_tickets']['child_ids']).not_to include(archived_child_ticket.display_id)
            (json['related_tickets']['child_tickets_details'][0].keys).should be_eql(expected_fields)
        end
    end

    # journey_data tests moved to ticket_blueprint_journey_data_spec.rb

    def skeleton_value_check(json)
        expect(json['sla_policy'].symbolize_keys).to eq(@test_ticket.sla_policy_hash)
        expect(json['status'].symbolize_keys).to eq(@test_ticket.status_hash)
        expect(json['source'].symbolize_keys).to eq(@test_ticket.source_hash)
        expect(json['priority'].symbolize_keys).to eq(@test_ticket.priority_hash)
        expect(json['urgency'].symbolize_keys).to eq(@test_ticket.urgency_hash)
        expect(json['impact'].symbolize_keys).to eq(@test_ticket.impact_hash)
    end

    def associated_skeleton_value_check(json)
        expect(json['status'].symbolize_keys).to eq(@test_ticket.status_hash)
        expect(json['source'].symbolize_keys).to eq(@test_ticket.source_hash)
        expect(json['priority'].symbolize_keys).to eq(@test_ticket.priority_hash)
        expect(json['urgency'].symbolize_keys).to eq(@test_ticket.urgency_hash)
        expect(json['impact'].symbolize_keys).to eq(@test_ticket.impact_hash)
    end

    def central_heavy_fields_value_check(json)
        expect(json['custom_fields'].map(&:symbolize_keys)).to eq(@test_ticket.custom_field_hash_v2)
    end

    def central_associations_requester_value_check(json)
        expect(json['requester']['active']).to eq(@test_ticket.requester.active)
        expect(json['requester']['address']).to eq(@test_ticket.requester.address)
        expect(json['requester']['deleted']).to eq(@test_ticket.requester.deleted)
        expect(json['requester']['deleted_at']).to eq(@test_ticket.requester.deleted_at)
        expect(json['requester']['email']).to eq(@test_ticket.requester.email)
        expect(json['requester']['helpdesk_agent']).to eq(@test_ticket.requester.helpdesk_agent)
        expect(json['requester']['id']).to eq(@test_ticket.requester.id)
        expect(json['requester']['import_id']).to eq(@test_ticket.requester.import_id)
        expect(json['requester']['job_title']).to eq(@test_ticket.requester.job_title)
        expect(json['requester']['language']).to eq(@test_ticket.requester.language)
        expect(json['requester']['location_id']).to eq(@test_ticket.requester.location_id)
        expect(json['requester']['name']).to eq(@test_ticket.requester.name)
        expect(json['requester']['phone']).to eq(@test_ticket.requester.phone)
        expect(json['requester']['time_format']).to eq(@test_ticket.requester.time_format)
        expect(json['requester']['time_zone']).to eq(@test_ticket.requester.time_zone)
        expect(json['requester']['user_role']).to eq(@test_ticket.requester.user_role)
        expect(json['requester']['whitelisted']).to eq(@test_ticket.requester.whitelisted)
    end

    def central_associations_problem_value_check(json)
        expect(json['problem']['id']).to eq(@test_ticket.problems_attribute_for_getter)
        expect(json['problem']['subject']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :subject))
        expect(json['problem']['display_id']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :display_id))
        expect(json['problem']['human_display_id']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :human_display_id))
        expect(json['problem']['requester_id']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :requester_id))
        expect(json['problem']['owner_id']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :owner_id))
        expect(json['problem']['group_id']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :group_id))
        allow_any_instance_of(Account).to receive(:ember_problem?).and_return(true)
        expect(json['problem']['change_id']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :changes_attribute_for_getter).first)
        expect(json['problem']['deleted']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :deleted))
        expect(json['problem']['email_config_id']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :email_config_id))
        expect(json['problem']['import_id']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :import_id))
        expect(json['problem']['known_error']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :known_error))
        expect(json['problem']['department_id']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :department_id))
        expect(json['problem']['category']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :category))
        expect(json['problem']['sub_category']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :sub_category))
        expect(json['problem']['item_category']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :item_category))
        expect(json['problem']['status'].symbolize_keys).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :status_hash))
        expect(json['problem']['impact'].symbolize_keys).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :impact_hash))
        expect(json['problem']['priority'].symbolize_keys).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :priority_hash))
        expect(json['problem']['associated_ci_count']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :associated_assets).count)
        expect(json['problem']['associated_ticket_count']).to eq(@test_ticket.problems_attribute_for_getter(attribute_type: :list_incidents).visible.count)
    end

    def central_associations_change_value_check(json)
        expect(json['change']['id']).to eq(@test_ticket.changes_attribute_for_getter.first)
        expect(json['change']['requester_id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :requester_id)&.first)
        expect(json['change']['owner_id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :owner_id)&.first)
        expect(json['change']['group_id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :group_id)&.first)
        expect(json['change']['release_id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :release_id)&.first)
        expect(json['change']['department_id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :department_id)&.first)
        expect(json['change']['project_id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :project_id)&.first)
        expect(json['change']['display_id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :display_id)&.first)
        expect(json['change']['human_display_id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :human_display_id)&.first)
        expect(json['change']['subject']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :subject)&.first)
        expect(json['change']['deleted']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :deleted)&.first)
        expect(json['change']['category']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :category)&.first)
        expect(json['change']['sub_category']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :sub_category)&.first)
        expect(json['change']['item_category']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :item_category)&.first)
        expect(json['change']['import_id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :import_id)&.first)
        expect(json['change']['requester_name']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :requester_name)&.first)
        expect(json['change']['status'].symbolize_keys).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :status_hash)&.first)
        expect(json['change']['priority'].symbolize_keys).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :priority_hash)&.first)
        expect(json['change']['impact'].symbolize_keys).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :impact_hash)&.first)
        expect(json['change']['risk'].symbolize_keys).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :risk_hash)&.first)
        expect(json['change']['change_type'].symbolize_keys).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :change_type_hash)&.first)
        expect(json['change']['approval_status']['id']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :approval_status)&.first)
        expect(json['change']['approval_status']['name']).to eq(Itil::Approval.translate_status_by_key(@test_ticket.changes_attribute_for_getter(attribute_type: :approval_status)&.first))
        expect(json['change']['associated_problem_count']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :list_problems)&.first&.count)
        expect(json['change']['associated_incident_count']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :list_incidents)&.first.count)
        expect(json['change']['associated_change_caused_count']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :list_incidents_caused)&.first.count)
        expect(json['change']['associated_ci_count']).to eq(@test_ticket.changes_attribute_for_getter(attribute_type: :associated_assets)&.first&.count)
    end

    def central_associations_change_cause_value_check(json)
        expect(json['change_cause']['id']).to eq(@test_ticket.change_causes_attribute_for_getter.first)
        expect(json['change_cause']['requester_id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :requester_id)&.first)
        expect(json['change_cause']['owner_id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :owner_id)&.first)
        expect(json['change_cause']['group_id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :group_id)&.first)
        expect(json['change_cause']['release_id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :release_id)&.first)
        expect(json['change_cause']['department_id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :department_id)&.first)
        expect(json['change_cause']['project_id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :project_id)&.first)
        expect(json['change_cause']['display_id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :display_id)&.first)
        expect(json['change_cause']['human_display_id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :human_display_id)&.first)
        expect(json['change_cause']['subject']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :subject)&.first)
        expect(json['change_cause']['deleted']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :deleted)&.first)
        expect(json['change_cause']['category']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :category)&.first)
        expect(json['change_cause']['sub_category']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :sub_category)&.first)
        expect(json['change_cause']['item_category']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :item_category)&.first)
        expect(json['change_cause']['import_id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :import_id)&.first)
        expect(json['change_cause']['requester_name']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :requester_name)&.first)
        expect(json['change_cause']['status'].symbolize_keys).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :status_hash)&.first)
        expect(json['change_cause']['priority'].symbolize_keys).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :priority_hash)&.first)
        expect(json['change_cause']['impact'].symbolize_keys).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :impact_hash)&.first)
expect(json['change_cause']['risk'].symbolize_keys).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :risk_hash)&.first)
        expect(json['change_cause']['approval_status']['id']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :approval_status)&.first)
        expect(json['change_cause']['approval_status']['name']).to eq(Itil::Approval.translate_status_by_key(@test_ticket.change_causes_attribute_for_getter(attribute_type: :approval_status)&.first))
expect(json['change_cause']['associated_problem_count']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :list_problems)&.first&.count)
        expect(json['change_cause']['associated_incident_count']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :list_incidents)&.first&.count)
expect(json['change_cause']['associated_change_caused_count']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :list_incidents_caused)&.first&.count)
        expect(json['change_cause']['associated_ci_count']).to eq(@test_ticket.change_causes_attribute_for_getter(attribute_type: :associated_assets)&.first&.count)
    end

    def central_associations_assets_value_check(json)
        expect(json['assets'].first['id']).to eq(@test_ticket.config_items.first.id)
        expect(json['assets'].first['display_id']).to eq(@test_ticket.config_items.first.display_id)
        expect(json['assets'].first['name']).to eq(@test_ticket.config_items.first.name)
        expect(json['assets'].first['impact']['id']).to eq(@test_ticket.config_items.first.impact)
        expect(json['assets'].first['impact']['name']).to eq(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[@test_ticket.config_items.first.impact])
        expect(json['assets'].first['quantity']).to eq(@test_ticket.config_items.first.quantity)
    end

    def central_associations_attachments_cause_value_check(json)
        expect(json['attachments'].first['id']).to eq(@test_ticket.attachments.first.id)
        expect(json['attachments'].first['description']).to eq(@test_ticket.attachments.first.description)
expect(json['attachments'].first['attachable_id']).to eq(@test_ticket.attachments.first.attachable_id)
        expect(json['attachments'].first['attachable_type']).to eq(@test_ticket.attachments.first.attachable_type)
expect(json['attachments'].first['name']).to eq(@test_ticket.attachments.first.content_file_name)
        expect(json['attachments'].first['content_type']).to eq(@test_ticket.attachments.first.content_content_type)
        expect(json['attachments'].first['size']).to eq(@test_ticket.attachments.first.content_file_size)
    end

    describe ':route_agent_suggest view' do
        let(:workspace) { create_workspaces }
        let(:business_calendar) { BusinessCalendar.where(account_id: @account.id).first || BusinessCalendar.create!(account_id: @account.id, name: 'Test Calendar', time_zone: 'UTC') }
        let(:ticket) do
            create_ticket(
                status: 3,
                requester_id: @agent.id,
                workspace_id: workspace.display_id,
                responder_id: @agent.id,
                group_id: @account.groups.first.id,
                business_calendar_id: business_calendar.id
            )
        end

        it 'renders all required fields' do
            expected_keys = %w(group_id workspace_id business_calendar_id status workspace_type task_id agent_id sla_in_business_hour task_type deleted sla_paused active created_at updated_at)
            json = described_class.render_as_json(ticket, view: :route_agent_suggest)
            expect(json.keys.sort).to eq(expected_keys.sort)
        end

        it 'renders basic fields correctly' do
            json = described_class.render_as_json(ticket, view: :route_agent_suggest)

            expect(json['group_id']).to eq(ticket.group_id)
            expect(json['workspace_id']).to eq(ticket.workspace_id)
            expect(json['business_calendar_id']).to eq(ticket.business_calendar_id)
            expect(json['status']).to eq(ticket.status)
        end

        it 'maps id to task_id' do
            json = described_class.render_as_json(ticket, view: :route_agent_suggest)
            expect(json['task_id']).to eq(ticket.id)
            expect(json['id']).to be_nil
        end

        it 'maps responder_id to agent_id' do
            json = described_class.render_as_json(ticket, view: :route_agent_suggest)
            expect(json['agent_id']).to eq(ticket.responder_id)
            expect(json['responder_id']).to be_nil
        end

        it 'renders workspace_type from workspace category_name' do
            json = described_class.render_as_json(ticket, view: :route_agent_suggest)
            expect(json['workspace_type']).to eq(ticket.workspace.category_name)
        end

        it 'renders task_type as ticket class name' do
            json = described_class.render_as_json(ticket, view: :route_agent_suggest)
            expect(json['task_type']).to eq(ticket.class.name)
        end

        describe 'date formatting' do
            it 'renders created_at as UTC ISO8601 string' do
                json = described_class.render_as_json(ticket, view: :route_agent_suggest)
                expect(json['created_at']).to eq(ticket.created_at.utc.iso8601)
                expect(json['created_at']).to match(/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z/)
            end

            it 'renders updated_at as UTC ISO8601 string' do
                json = described_class.render_as_json(ticket, view: :route_agent_suggest)
                expect(json['updated_at']).to eq(ticket.updated_at.utc.iso8601)
                expect(json['updated_at']).to match(/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z/)
            end
        end

        describe 'sla_in_business_hour field' do
            it 'delegates to BusinessCalendar.sla_in_business_hours?' do
                expect(BusinessCalendar).to receive(:sla_in_business_hours?).with(ticket).and_return(true)
                json = described_class.render_as_json(ticket, view: :route_agent_suggest)
                expect(json['sla_in_business_hour']).to eq(true)
            end

            it 'returns false when BusinessCalendar returns false' do
                allow(BusinessCalendar).to receive(:sla_in_business_hours?).with(ticket).and_return(false)
                json = described_class.render_as_json(ticket, view: :route_agent_suggest)
                expect(json['sla_in_business_hour']).to eq(false)
            end
        end

        describe 'skill_id field' do
            let(:skill_id) { 123 }

            context 'when itsm_irp_agent_skills feature is enabled' do
                before do
                    allow(Account.current).to receive(:itsm_irp_agent_skills?).and_return(true)
                end

                it 'includes skill_id in the response when ticket has skill_id' do
                    ticket.update(skill_id: skill_id)
                    json = described_class.render_as_json(ticket, view: :route_agent_suggest)
                    expect(json['skill_id']).to eq(skill_id)
                end

                it 'includes skill_id as nil when ticket has no skill_id' do
                    ticket.update(skill_id: nil)
                    json = described_class.render_as_json(ticket, view: :route_agent_suggest)
                    expect(json).to have_key('skill_id')
                    expect(json['skill_id']).to be_nil
                end
            end

            context 'when itsm_irp_agent_skills feature is disabled' do
                before do
                    allow(Account.current).to receive(:itsm_irp_agent_skills?).and_return(false)
                end

                it 'does not include skill_id in the response' do
                    ticket.update(skill_id: skill_id)
                    json = described_class.render_as_json(ticket, view: :route_agent_suggest)
                    expect(json).not_to have_key('skill_id')
                end
            end
        end

        describe 'with nil values' do
            let(:ticket_with_nils) do
                create_ticket(
                    status: 3,
                    requester_id: @agent.id,
                    workspace_id: workspace.display_id,
                    responder_id: nil,
                    group_id: nil,
                    business_calendar_id: nil
                )
            end

            it 'handles nil group_id' do
                json = described_class.render_as_json(ticket_with_nils, view: :route_agent_suggest)
                expect(json['group_id']).to be_nil
            end

            it 'handles nil responder_id (agent_id)' do
                json = described_class.render_as_json(ticket_with_nils, view: :route_agent_suggest)
                expect(json['agent_id']).to be_nil
            end

            it 'handles nil business_calendar_id' do
                json = described_class.render_as_json(ticket_with_nils, view: :route_agent_suggest)
                expect(json['business_calendar_id']).to eq(ticket_with_nils.business_calendar_id)
            end
        end

        describe 'complete payload structure' do
            it 'produces a valid payload for intelligent assignment service' do
                allow(Account.current).to receive(:itsm_irp_agent_skills?).and_return(true)
                ticket.update(skill_id: 42)
                json = described_class.render_as_json(ticket, view: :route_agent_suggest)
                expect(json).to include(
                    'task_id' => ticket.id,
                    'workspace_id' => ticket.workspace_id,
                    'workspace_type' => ticket.workspace.category_name,
                    'group_id' => ticket.group_id,
                    'agent_id' => ticket.responder_id,
                    'status' => ticket.status,
                    'business_calendar_id' => ticket.business_calendar_id,
                    'task_type' => ticket.class.name,
                    'skill_id' => 42
                )
                expect(json['created_at']).to be_a(String)
                expect(json['updated_at']).to be_a(String)
                expect(json).to have_key('sla_in_business_hour')
                expect([true, false]).to include(json['sla_in_business_hour'])
            end
        end
    end
end

# Coverage test for ApplicationBlueprint configure method (outside main describe to avoid setup)
describe 'ApplicationBlueprint configuration coverage' do
  it 'covers configure method without block (line 10 in application_blueprint.rb)' do
    result = ::Ticket::TicketBlueprint.configure
    expect(result).to be_a(OpenStruct)
  end

  it 'covers configure method with block - ensures block is called' do
    block_called = false
    received_config = nil

    result = ::Ticket::TicketBlueprint.configure do |config|
      block_called = true
      received_config = config
      config.test_setting = 'test_value'
    end

    expect(block_called).to be true
    expect(received_config).to be_a(OpenStruct)
    expect(result).to be_a(OpenStruct)
    expect(result.test_setting).to eq('test_value')
  end
end
