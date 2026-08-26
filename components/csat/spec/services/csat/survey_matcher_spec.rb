# frozen_string_literal: true

require 'rails_helper'

module Csat
  RSpec.describe SurveyMatcher, type: :service do
    include ::Ticket::TicketsTestHelper
    include Ticket::TicketFieldsTestHelper
    include TicketHelper
    include ApiV2Helper
    include WorkspaceHelper
    include UsersHelper
    include Catalog::ItemHelper
    include Ticket::TicketFieldsSpecHelper
    include Itil::BoLegoHelper
    include NoteHelper

    let(:ticket) { create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id) }
    let(:mi_ticket) { create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: Workspace.primary_workspace.display_id) }
    let(:survey_id) { '12345' }
    let(:channels) { [{'id' => '67890', 'type' => 'EMAIL'}, {'id' => '54321', 'type' => 'SLACK'}, {'id' => '54321', 'type' => 'PORTAL'}] }
    let(:params) { { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'status' => [2, 3] } } }
    let(:action) { 'fetch_matched_survey' }
    let(:service) { described_class.new(action: action, params: params) }
    let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, channels: channels) }
    let(:user) { add_test_agent(@account) }

    before do
      @agent.make_current
      Current::MajorIncident.mim_event!
      # Ensure the survey trigger exists and deactivate all other surveys
      @account.survey_triggers.update(active: false) # Deactivating all other surveys
      survey_trigger.update(active: true)  # Making sure the relevant survey is active
    end

    describe '#call' do
      subject { service.call }
      context 'when action is fetch_matched_survey' do
        let(:action) { 'fetch_matched_survey' }
        let(:params) do
          {
            entity_id: ticket.id,
            workspace_id: ticket.workspace_id,
            changes: { 'status' => [2, 3] } # Simulating a status change from 2 to 3
          }
        end

        before do
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
          allow(service).to receive(:fetch_survey_data).and_return(true)
          allow_any_instance_of(described_class).to receive(:process_channel)
          allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
          allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        end

        it 'calls the fetch_matched_survey method' do
          expect(service).to receive(:fetch_matched_survey)
          ticket.survey_trigger_info = { survey_id: Time.now.to_i }
          ticket.schema_less_ticket.update_columns(text_tc05: ticket.schema_less_ticket.text_tc05)
          subject
          expect(ticket.reload.schema_less_ticket.survey_trigger_info.present?).to be_falsey
        end

        it 'should not calls the fetch_matched_survey method - when invalid ticket is sent' do
          request_params = params.merge({ entity_id: Time.now.to_i })
          service = described_class.new(action: action, params: request_params)
          expect(service).not_to receive(:fetch_matched_survey)
          expect(service.call).to be_nil
        end

        it 'matches with the correct survey trigger and calls execute_adhoc_trigger' do
          survey_trigger.update({ event: {'name':'status', 'from':2, 'to':3} })
          survey_trigger.update({ config: {'condition_data':{} }})
          allow(service).to receive(:execute_adhoc_trigger)
          subject
          expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
        end

        it 'verify ticket survey trigger map when audience is requester if portal collector is present' do
          survey_trigger.update({ event: {'name':'status', 'from':2, 'to':3} })
          survey_trigger.update({ config: {'condition_data':{} }})
          survey_trigger.channels = [{ 'id' => Faker::Lorem.word, 'type' => Csat::Constants::PORTAL_CHANNEL }]
          survey_trigger.save(validate: false)
          subject
          expect(ticket.reload.schema_less_ticket.survey_trigger_info.present?).to be_truthy
        end

        it 'verify ticket survey trigger map when audience is requester if portal collector is not present' do
          survey_trigger.update({ event: {'name':'status', 'from':2, 'to':3} })
          survey_trigger.update({ config: {'condition_data':{} }})
          survey_trigger.channels = [{ 'id' => Faker::Lorem.word, 'type' => Csat::Constants::EMAIL_CHANNEL }]
          survey_trigger.save(validate: false)
          subject
          expect(ticket.reload.schema_less_ticket.survey_trigger_info.present?).to be_falsey
        end

        it 'verify ticket survey trigger map when audience is requested_for' do
          survey_trigger.update({ event: {'name':'status', 'from':2, 'to':3} })
          survey_trigger.update({ config: {'condition_data':{} }})
          survey_trigger.channels = [{ 'id' => Faker::Lorem.word, 'type' => Csat::Constants::PORTAL_CHANNEL }]
          survey_trigger.audience = ['requested_for']
          survey_trigger.save(validate: false)
          subject
          expect(ticket.reload.schema_less_ticket.survey_trigger_info.present?).to be_falsey
        end

        it 'matches the first matched survey trigger ordered by position within same workspace' do
          second_survey = FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, channels: channels)
          [survey_trigger, second_survey].each do |trigger|
            trigger.update({ event: {'name':'status', 'from':2, 'to':3} })
            trigger.update({ config: {'condition_data':{} }})
          end
          allow(service).to receive(:execute_adhoc_trigger)
          subject
          expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
        ensure
          second_survey&.destroy
        end

        it 'should match with global survey if no ws level triggers matches' do
          global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
          global_survey = FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, channels: channels, workspace_id: global_ws.display_id)
          survey_trigger.update({ event: {'name':'status', 'from':2, 'to':1} })
          global_survey.update({ event: {'name':'status', 'from':2, 'to':3} })
          global_survey.update({ config: {'condition_data':{} }})
          allow(service).to receive(:execute_adhoc_trigger)
          subject
          expect(service).to have_received(:execute_adhoc_trigger).with(global_survey)
        ensure
          global_survey&.destroy
        end

        it 'should match with first matched global survey ordered by position if no ws level triggers matches' do
          global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
          first_global_survey = FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, channels: channels, workspace_id: global_ws.display_id)
          second_global_survey = FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, channels: channels, workspace_id: global_ws.display_id)
          survey_trigger.update({ event: {'name':'status', 'from':2, 'to':1} })
          [first_global_survey, second_global_survey].each do |trigger|
            trigger.update({ event: {'name':'status', 'from':2, 'to':3} })
            trigger.update({ config: {'condition_data':{} }})
          end
          allow(service).to receive(:execute_adhoc_trigger)
          subject
          expect(service).to have_received(:execute_adhoc_trigger).with(first_global_survey)
        ensure
          global_ws&.destroy
        end

        it 'should call adhoc trigger for each audience' do
          survey_trigger.update({
            audience: %w(requester requested_for),
            event: { 'name': 'status', 'from': 2, 'to': 3 },
            config: { 'condition_data': {} }
          })
          allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_for).and_return(User.last.id)
          allow(service).to receive(:process_channel)
          subject
          survey_trigger_channels.each do |channel|
            expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], ticket.requester.id)
            expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], User.last.id)
          end
        end

        it 'should call for each lookedup user' do
          req_lookup_field = create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters] })
          agent_lookup_field = create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents] })
          all_users_lookup_field = create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users] })

          # Store values in ticket additional data
          ticket.ticket_additional_data[req_lookup_field.prefered_ff_col] = @account.requesters.first.id
          ticket.ticket_additional_data[agent_lookup_field.prefered_ff_col] = @account.agents.first.id
          ticket.ticket_additional_data[all_users_lookup_field.prefered_ff_col] = @account.requesters.last.id
          ticket.ticket_additional_data.save
          ticket.ticket_additional_data.reload

          # Build the audience list
          audience_list = [req_lookup_field, agent_lookup_field, all_users_lookup_field].map { |field| "cf_#{field.api_name}" }
          audience_list << %w(requester requested_for)

          # Update survey trigger
          survey_trigger.update({ audience: audience_list.flatten })

          # Stub the service call
          allow(service).to receive(:process_channel)

          survey_trigger.update({ event: {'name':'status', 'from':2, 'to':3}, config: {'condition_data':{}} })
          # Run the subject
          subject

          # Define expected values
          ids_to_check = [
            ticket.requester.id,
            ticket.requested_for,
            @account.requesters.first.id,
            @account.agents.first.id,
            @account.requesters.last.id
          ]

          # Iterate over channels and check expectations
          survey_trigger_channels.each do |channel|
            ids_to_check.each do |expected_id|
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], expected_id)
            end
          end
        end

        it 'should call unique audience per trigger' do
          req_lookup_field = create_ticket_lookup_field({ data_source: 2 })
          agent_lookup_field = create_ticket_lookup_field({ data_source: 3 })
          all_users_lookup_field = create_ticket_lookup_field({ data_source: 5 })

          # Assign lookup field values to ticket additional data
          ticket.ticket_additional_data[req_lookup_field.prefered_ff_col] = @account.requesters.first.id
          ticket.ticket_additional_data[agent_lookup_field.prefered_ff_col] = @account.agents.first.id
          ticket.ticket_additional_data[all_users_lookup_field.prefered_ff_col] = @account.requesters.first.id
          ticket.ticket_additional_data.save
          ticket.ticket_additional_data.reload

          # Build the audience list
          audience_list = [req_lookup_field, agent_lookup_field, all_users_lookup_field].map { |field| "cf_#{field.api_name}" }
          audience_list << %w(requester requested_for)

          # Update survey trigger
          survey_trigger.update({ audience: audience_list.flatten })

          # Stub the service call
          allow(service).to receive(:process_channel)

          # Run the subject
          survey_trigger.update({ event: {'name':'status', 'from':2, 'to':3}, config: {'condition_data':{}} })
          subject

          # Define expected values
          ids_to_check = [
            ticket.requester.id,
            ticket.requested_for,
            @account.requesters.first.id,
            @account.agents.first.id
          ]

          # Iterate over channels and check expectations
          survey_trigger_channels.each do |channel|
            ids_to_check.each do |expected_id|
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], expected_id)
            end
          end
        end

        context 'event matches' do

          context '#type change' do
            let(:params) do
              {
                entity_id: ticket.id,
                workspace_id: ticket.workspace_id,
                changes: { 'ticket_type' => ['Incident', 'Major Incident'] }
              }
            end

            it 'should match trigger with event for type change' do
              survey_trigger.update({ event: {'name':'ticket_type', 'from': Helpdesk::TicketField.find_by(field_type: 'default_ticket_type').picklist_values.detect { |picklist| picklist.value == 'Incident' }.id, 'to': Helpdesk::TicketField.find_by(field_type: 'default_ticket_type').picklist_values.detect { |picklist| picklist.value == 'Major Incident' }.id }, config: {'condition_data':{}} })
              allow(service).to receive(:execute_adhoc_trigger)
              subject
              expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end
          end

          context '#major incident type change' do
            let(:params) do
              {
                entity_id: mi_ticket.id,
                workspace_id: mi_ticket.workspace_id,
                changes: { Workspace.current.memoized_all_ticket_fields_by_name["major_incident_type_#{@account.id}"].flexifield_def_entry.flexifield_name => ['Partial outage', 'Full outage'] }
              }
            end

            it 'should match trigger with event for type change' do
              survey_trigger.update({ event: { 'name':'cf_major_incident_type', 'from': 'Partial outage', 'to': 'Full outage' }, config: {'condition_data':{}} })
              allow(service).to receive(:execute_adhoc_trigger)
              subject
              expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end

            it 'should handle nil mi_type_field gracefully' do
              allow(SurveyTriggerConditionHelper).to receive(:fetch_custom_field).and_return(nil)
              survey_trigger.update({ event: { 'name':'cf_major_incident_type', 'from': 'Partial outage', 'to': 'Full outage' }, config: {'condition_data':{}} })
              allow(service).to receive(:execute_adhoc_trigger)
              subject
              expect(service).not_to have_received(:execute_adhoc_trigger)
            end

            it 'should handle nil flexifield for mi type field gracefully' do
              allow_any_instance_of(Helpdesk::TicketField).to receive(:prefered_col_name).and_return(nil)
              survey_trigger.update({ event: { 'name':'cf_major_incident_type', 'from': 'Partial outage', 'to': 'Full outage' }, config: {'condition_data':{}} })
              allow(service).to receive(:execute_adhoc_trigger)
              subject
              expect(service).not_to have_received(:execute_adhoc_trigger)
            end
          end

          context '#agent change' do
            let(:agent1) { @account.agents.first }
            let(:agent2) { add_test_agent(@account) }
            let(:params) do
              {
                entity_id: ticket.id,
                workspace_id: ticket.workspace_id,
                changes: { 'responder_id' => [agent1.id, agent2.id] }
              }
            end

            it 'should match trigger with event for agent change' do
              survey_trigger.update({ event: {'name':'agent', 'from': agent1.id, 'to': agent2.id }, config: {'condition_data':{}} })
              allow(service).to receive(:execute_adhoc_trigger)
              subject
              expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end
          end

          context '#group change' do
            let(:params) do
              {
                entity_id: ticket.id,
                workspace_id: ticket.workspace_id,
                changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }
              }
            end

            it 'should match trigger with event for mi type change' do
              survey_trigger.update({ event: {'name':'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id}, config: {'condition_data':{}} })
              allow(service).to receive(:execute_adhoc_trigger)
              subject
              expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end
          end

          context '#approval status change' do
            let(:params) do
              {
                entity_id: ticket.id,
                workspace_id: ticket.workspace_id,
                changes: { 'approval_status' => [1, 2] }
              }
            end

            it 'should match trigger with event for approval_status change' do
              survey_trigger.update({ event: {'name':'approval_status', 'from': 1, 'to': 2}, config: {'condition_data':{}} })
              allow(service).to receive(:execute_adhoc_trigger)
              subject
              expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end
          end

          context '#when no event matches' do
            let(:params) do
              {
                entity_id: ticket.id,
                workspace_id: ticket.workspace_id,
                changes: { 'approval_status' => [1, 2] }
              }
            end

            it 'should match trigger with event for approval_status change' do
              survey_trigger.update({ event: {'name':'agent', 'from': 1, 'to': 2}, config: {'condition_data':{}} })
              allow(service).to receive(:execute_adhoc_trigger)
              subject
              expect(service).not_to have_received(:execute_adhoc_trigger)
            end
          end
        end

        context '#condition_data' do

          before_all do
            add_test_agent
          end

          context 'with default fields & custom fields' do
            let(:params) do
              {
                entity_id: ticket.id,
                workspace_id: ticket.workspace_id,
                changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }
              }
            end

            let(:survey_matcher_custom_text) { create_custom_field_ticket("survey_matcher_custom_text_#{Time.now.to_i}", :text, { workspace_id: Workspace.current.display_id }) }
            let(:survey_matcher_custom_para) { create_custom_field_ticket("survey_matcher_custom_para_#{Time.now.to_i}", :paragraph, { workspace_id: Workspace.current.display_id }) }
            let(:survey_matcher_custom_number) { create_custom_field_ticket("survey_matcher_custom_number_#{Time.now.to_i}", :number, { workspace_id: Workspace.current.display_id }) }
            let(:survey_matcher_custom_decimal) { create_custom_field_ticket("survey_matcher_custom_decimal_#{Time.now.to_i}", :decimal, { workspace_id: Workspace.current.display_id }) }
            let(:survey_matcher_custom_checkbox) { create_custom_field_ticket("survey_matcher_custom_checkbox_#{Time.now.to_i}", :checkbox, { workspace_id: Workspace.current.display_id }) }
            let(:survey_matcher_single_dd) { create_dropdown_field({ field_alias: "survey_matcher_single_dd_#{@account.id}", choices: %w[choice1 choice2], workspace_id: Workspace.current.display_id }) }

            let(:field_mappings) do
              {
                'ticket_type' => [1, 'Major Incident'], 'major_incident_type' => ['Full outage', 'Partial Outage'], 'status' => [2, 3],
                'major_incident_type' => ['Full Outage', 'Partial Outage'],
                'impacted_locations' => %w(India Asia),
                'impact' => [1, 2], 'source' => [2, 1], 'priority' => [1, 2], 'urgency' => [1, 2],
                'group' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id],
                'agent' => [@account.agents_from_cache.first.id, @account.agents_from_cache.second.id],
                'department' => [@account.departments.first.id, @account.departments.second.id],
                'category' => ['Hardware', nil], 'sub_category' => ['Computer', nil], 'item_category' => ['Mac', nil],
                'no_of_customers_impacted' => %w[10 20],
                'business_impact' => %w[light heavy],
                'resolution_notes_data' => ['test', nil],
                'requested_parent_catalog_item' => [{ id: Catalog::Item.first.id, value: Catalog::Item.first.name }, { id: Catalog::Item.second.id, value: Catalog::Item.second.name }],
                'requested_parent_catalog_category' => [{ id: Catalog::Category.first.id, value: Catalog::Category.first.name }, { id: Catalog::Category.second.id, value: Catalog::Category.second.name }],
                'custom_text' => %w(test demo),
                'custom_para' => %w(test demo),
                'custom_number' => [10, nil],
                'custom_decimal' => [10.10, nil],
                'custom_checkbox' => [true, false],
                'survey_matcher_single_dd' => ['choice1', nil]
              }
            end

            describe 'custom fields in global workspace' do
              before do
                Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
              end

              after(:all) do
                Workspace.primary_workspace.make_current
              end

              let(:global_survey_matcher_custom_text) { create_custom_field_ticket("global_survey_matcher_custom_text_#{Time.now.to_i}", :text, { workspace_id: Workspace.current.display_id }) }
              let(:global_survey_matcher_custom_para) { create_custom_field_ticket("global_survey_matcher_custom_para_#{Time.now.to_i}", :paragraph, { workspace_id: Workspace.current.display_id }) }
              let(:global_survey_matcher_custom_number) { create_custom_field_ticket("global_survey_matcher_custom_number_#{Time.now.to_i}", :number, { workspace_id: Workspace.current.display_id }) }
              let(:global_survey_matcher_custom_decimal) { create_custom_field_ticket("global_survey_matcher_custom_decimal_#{Time.now.to_i}", :decimal, { workspace_id: Workspace.current.display_id }) }
              let(:global_survey_matcher_custom_checkbox) { create_custom_field_ticket("global_survey_matcher_custom_checkbox_#{Time.now.to_i}", :checkbox, { workspace_id: Workspace.current.display_id }) }
              let(:global_survey_matcher_single_dd) { create_dropdown_field({ field_alias: "global_survey_matcher_single_dd_#{@account.id}", choices: %w[choice1 choice2], workspace_id: Workspace.current.display_id }) }

              %w(selected not_selected).each do |operator|
                it "test_custom_checkbox_with_operator_#{operator}_in_global_workspace" do
                  field = 'custom_checkbox'
                  ticket_custom_field = get_global_custom_field_for(field)
                  allow_any_instance_of(Flexifield).to receive(:set_flexifield_value)

                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: "cf_#{ticket_custom_field.name.gsub(/_\d+$/, '')}", operator: 'is', value: operator }
                      ]
                    }}
                  })

                  field_value = operator.eql?('selected') ? field_mappings[field].first : field_mappings[field].second
                  ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => field_value })
                  service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                  allow_any_instance_of(Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({ticket_custom_field.name => ticket_custom_field})
                  allow_any_instance_of(Helpdesk::Ticket).to receive(ticket_custom_field.name).and_return(field_value)
                  allow(service).to receive(:execute_adhoc_trigger)
                  service.call
                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end

              %w(custom_text custom_para).each do |field|
                %w(is is_not includes does_not_include contains does_not_contain is_empty is_not_empty).each do |operator|
                  it "test_#{field}_with_operator_#{operator}_in_global_workspace" do
                    ticket_custom_field = get_global_custom_field_for(field)
                    allow_any_instance_of(Flexifield).to receive(:set_flexifield_value)

                    survey_trigger.update({
                      event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                      config: { 'condition_data': {
                        any: [
                          { name: "cf_#{ticket_custom_field.name.gsub(/_\d+$/, '')}", operator: operator, value: %w(includes does_not_include).include?(operator) ? [field_mappings[field].first] : field_mappings[field].first }
                        ]
                      }}
                    })

                    field_value =
                    case operator
                    when 'is', 'includes', 'contains', 'is_not_empty'
                      field_mappings[field].first
                    when 'is_not', 'does_not_include', 'does_not_contain'
                      field_mappings[field].second
                    when 'is_empty'
                      nil
                    end

                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => field_value })
                    service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                    allow_any_instance_of(Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({ticket_custom_field.name => ticket_custom_field})
                    allow_any_instance_of(Helpdesk::Ticket).to receive(ticket_custom_field.name).and_return(field_value)
                    allow(service).to receive(:execute_adhoc_trigger)
                    service.call
                    expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                  end
                end
              end

              %w(custom_number custom_decimal).each do |field|
                %w(is is_not greater_than less_than greater_than_or_eql less_than_or_eql is_empty is_not_empty).each do |operator|
                  it "test_global_#{field}_with_operator_#{operator}" do
                    ticket_custom_field = get_global_custom_field_for(field)
                    allow_any_instance_of(Flexifield).to receive(:set_flexifield_value)

                    survey_trigger.update({
                      event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                      config: { 'condition_data': {
                        any: [
                          { name: "cf_#{ticket_custom_field.name.gsub(/_\d+$/, '')}", operator: operator, value: field_mappings[field].first }
                        ]
                      }}
                    })

                    field_value =
                    case operator
                    when 'is', 'is_not_empty'
                      field_mappings[field].first
                    when 'is_not'
                      field_mappings[field].second
                    when 'greater_than', 'greater_than_or_eql'
                      field_mappings[field].first + 1
                    when 'less_than', 'less_than_or_eql'
                      field_mappings[field].first - 1
                    when 'is_empty'
                      nil
                    end

                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => field_value })
                    service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                    allow_any_instance_of(Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({ticket_custom_field.name => ticket_custom_field})
                    allow_any_instance_of(Helpdesk::Ticket).to receive(ticket_custom_field.name).and_return(field_value)
                    allow(service).to receive(:execute_adhoc_trigger)
                    service.call
                    expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                  end
                end
              end

              %w(is is_not includes does_not_include is_empty is_not_empty).each do |operator|
                it "test_global_dd_with_operator_#{operator}" do
                  field = 'survey_matcher_single_dd'
                  allow_any_instance_of(Flexifield).to receive(:set_flexifield_value)
                  ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id)
                  custom_fields = { global_survey_matcher_single_dd.name => field_mappings[field].first }
                  ticket.custom_field = custom_fields
                  ticket.save
                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: "cf_#{global_survey_matcher_single_dd.name.gsub(/_\d+$/, '')}", operator: operator, value: %w(includes does_not_include).include?(operator) ? [field_mappings[field].first] : field_mappings[field].first }
                      ]
                    }}
                  })

                  field_value =
                  case operator
                  when 'is', 'includes', 'is_not_empty'
                    field_mappings[field].first
                  when 'is_not', 'does_not_include'
                    field_mappings[field].second
                  when 'is_empty'
                    nil
                  end
                  custom_fields = { global_survey_matcher_single_dd.name => field_value}
                  ticket.custom_field = custom_fields
                  ticket.save

                  service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                  allow_any_instance_of(Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({global_survey_matcher_single_dd.name => global_survey_matcher_single_dd})
                  allow_any_instance_of(Helpdesk::Ticket).to receive(global_survey_matcher_single_dd.name).and_return(field_value)
                  allow(service).to receive(:execute_adhoc_trigger)
                  service.call
                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end
            end

            %w(ticket_type status impact priority urgency source).each do |field|
              %w(is is_not includes does_not_include is_empty is_not_empty).each do |operator|
                it "test_#{field}_with_operator_#{operator}" do
                  ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id)

                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: field, operator: operator, value: %w(includes does_not_include).include?(operator) ? [field_mappings[field].first] : field_mappings[field].first }
                      ]
                    }}
                  })

                  Current::MajorIncident.mim_event!
                  case operator
                  when 'is', 'includes', 'is_not_empty'
                    ticket.update(field => field_mappings[field].first)
                  when 'is_not', 'does_not_include'
                    ticket.update(field => field_mappings[field].second)
                  end

                  service = described_class.new(
                    action: action,
                    params: {
                      entity_id: ticket.id,
                      workspace_id: ticket.workspace_id,
                      changes: {
                        'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id]
                      }})
                  allow(service).to receive(:execute_adhoc_trigger)

                  service.call

                  if operator.eql?('is_empty') # ticket_type cannot be nil
                    expect(service).not_to have_received(:execute_adhoc_trigger)
                  else
                    expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                  end
                end
              end
            end

            %w(category sub_category item_category).each do |field|
              %w(is is_not includes does_not_include is_empty is_not_empty).each do |operator|
                it "test_#{field}_with_operator_#{operator}" do
                  ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id)

                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: field, operator: operator, value: %w(includes does_not_include).include?(operator) ? [field_mappings[field].first] : field_mappings[field].first }
                      ]
                    }}
                  })

                  case operator
                  when 'is', 'includes', 'is_not_empty'
                    ticket.update(field => field_mappings[field].first)
                  when 'is_not', 'does_not_include'
                    ticket.update(field => field_mappings[field].second)
                  when 'is_empty'
                    ticket.update(field => nil)
                  end

                  service = described_class.new(
                    action: action,
                    params: {
                      entity_id: ticket.id,
                      workspace_id: ticket.workspace_id,
                      changes: {
                        'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id]
                      }})
                  allow(service).to receive(:execute_adhoc_trigger)

                  service.call

                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end
            end

            %w(group agent department).each do |field|
              %w(is is_not includes does_not_include is_empty is_not_empty).each do |operator|
                it "test_#{field}_with_operator_#{operator}" do
                  ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id)
                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: field, operator: operator, value: %w(includes does_not_include).include?(operator) ? [field_mappings[field].first] : field_mappings[field].first }
                      ]
                    }}
                  })
                  if %w(is_not does_not_include).include?(operator)
                    key = 'agent'.eql?(field) ? 'responder_id' : "#{field}_id"
                    ticket[key] = field_mappings[field].second
                    ticket.save
                  elsif %w(is includes is_not_empty).include?(operator)
                    key = 'agent'.eql?(field) ? 'responder_id' : "#{field}_id"
                    ticket[key] = field_mappings[field].first
                    ticket.save
                  end
                  service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                  allow(service).to receive(:execute_adhoc_trigger)
                  service.call
                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end
            end

            %w(major_incident_type impacted_locations no_of_customers_impacted business_impact).each do |field|
              %w(is is_not includes does_not_include is_empty is_not_empty).each do |operator|
                it "test_#{field}_with_operator_#{operator}" do
                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: "cf_#{field}", operator: operator, value: %w(includes does_not_include).include?(operator) ? [field_mappings[field].first] : field_mappings[field].first }
                      ]
                    }}
                  })

                  Current::MajorIncident.mim_event!
                  case operator
                  when 'is', 'includes', 'contains', 'is_not_empty'
                    ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { "#{field}_#{@account.id}" => field_mappings[field].first })
                  when 'is_not', 'does_not_include', 'does_not_contain'
                    ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { "#{field}_#{@account.id}" => field_mappings[field].second })
                  when 'is_empty'
                    ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { "#{field}_#{@account.id}" => nil })
                  end

                  service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                  allow(service).to receive(:execute_adhoc_trigger)
                  service.call
                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end
            end

            %w(selected not_selected).each do |operator|
              it "test_custom_checkbox_with_operator_#{operator}" do
                field = 'custom_checkbox'
                ticket_custom_field = get_custom_field_for(field)
                survey_trigger.update({
                  event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                  config: { 'condition_data': {
                    any: [
                      { name: "cf_#{ticket_custom_field.name.gsub(/_\d+$/, '')}", operator: 'is', value: operator }
                    ]
                  }}
                })
                custom_fields = {
                  ticket_custom_field.name => operator.eql?('selected') ? field_mappings[field].first : field_mappings[field].second
                }
                ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: custom_fields)
                service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                allow(service).to receive(:execute_adhoc_trigger)
                service.call
                expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
              end
            end

            %w(is is_not includes does_not_include contains does_not_contain is_empty is_not_empty).each do |operator|
              it "test_resolution_notes_with_operator_#{operator}" do
                field = 'resolution_notes_data'

                survey_trigger.update({
                  event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                  config: { 'condition_data': {
                    any: [
                      { name: field, operator: operator, value: %w(includes does_not_include).include?(operator) ? [field_mappings[field].first] : field_mappings[field].first }
                    ]
                  }}
                })

                case operator
                when 'is', 'includes', 'contains', 'is_not_empty'
                  ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, resolution_notes: field_mappings[field].first )
                when 'is_not', 'does_not_include', 'does_not_contain'
                  ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, resolution: false)
                when 'is_empty'
                  ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, resolution: false)
                end

                service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                allow(service).to receive(:execute_adhoc_trigger)
                service.call
                expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
              end
            end

            %w(custom_text custom_para).each do |field|
              %w(is is_not includes does_not_include contains does_not_contain is_empty is_not_empty).each do |operator|
                it "test_#{field}_with_operator_#{operator}" do
                  ticket_custom_field = get_custom_field_for(field)

                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: "cf_#{ticket_custom_field.name.gsub(/_\d+$/, '')}", operator: operator, value: %w(includes does_not_include).include?(operator) ? [field_mappings[field].first] : field_mappings[field].first }
                      ]
                    }}
                  })

                  case operator
                  when 'is', 'includes', 'contains', 'is_not_empty'
                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => field_mappings[field].first })
                  when 'is_not', 'does_not_include', 'does_not_contain'
                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => field_mappings[field].second })
                  when 'is_empty'
                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => nil })
                  end

                  service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                  allow(service).to receive(:execute_adhoc_trigger)
                  service.call
                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end
            end

            %w(custom_number custom_decimal).each do |field|
              %w(is is_not greater_than less_than greater_than_or_eql less_than_or_eql is_empty is_not_empty).each do |operator|
                it "test_#{field}_with_operator_#{operator}" do
                  ticket_custom_field = get_custom_field_for(field)
                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: "cf_#{ticket_custom_field.name.gsub(/_\d+$/, '')}", operator: operator, value: field_mappings[field].first }
                      ]
                    }}
                  })

                  case operator
                  when 'is', 'is_not_empty'
                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => field_mappings[field].first })
                  when 'is_not'
                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => field_mappings[field].second })
                  when 'greater_than', 'greater_than_or_eql'
                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => field_mappings[field].first + 1 })
                  when 'less_than', 'less_than_or_eql'
                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => field_mappings[field].first - 1 })
                  when 'is_empty'
                    ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { ticket_custom_field.name => nil })
                  end
                  ticket.save

                  service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                  allow(service).to receive(:execute_adhoc_trigger)

                  service.call
                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end
            end

            # %w(requested_parent_catalog_item requested_parent_catalog_category).each do |field|
            %w(requested_parent_catalog_category).each do |field|
              %w(includes does_not_include).each do |operator|
                it "test_#{field}_with_operator_#{operator}" do
                  ticket = create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST)
                  create_catalog_requested_item(ticket.id, Catalog::Item.first.id, 1, quantity: 1)
                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: field, operator: operator, value: %w(includes).include?(operator) ? [field_mappings[field].first] : [field_mappings[field].second] }
                      ]
                    }}
                  })
                  service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                  allow(service).to receive(:execute_adhoc_trigger)
                  service.call
                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end
            end

            %w(is is_not includes does_not_include is_empty is_not_empty).each do |operator|
              it "test_single_dd_with_operator_#{operator}" do
                field = 'survey_matcher_single_dd'
                ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id)
                custom_fields = { survey_matcher_single_dd.name => field_mappings[field].first }
                ticket.custom_field = custom_fields
                ticket.save
                survey_trigger.update({
                  event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                  config: { 'condition_data': {
                    any: [
                      { name: "cf_#{survey_matcher_single_dd.name.gsub(/_\d+$/, '')}", operator: operator, value: %w(includes does_not_include).include?(operator) ? [field_mappings[field].first] : field_mappings[field].first }
                    ]
                  }}
                })
                if %w(is_not does_not_include).include?(operator)
                  custom_fields = { survey_matcher_single_dd.name => field_mappings[field].second }
                  ticket.custom_field = custom_fields
                  ticket.save
                end
                if 'is_empty'.eql?(operator)
                  custom_fields = { survey_matcher_single_dd.name => nil}
                  ticket.custom_field = custom_fields
                  ticket.save
                end
                service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                allow(service).to receive(:execute_adhoc_trigger)
                service.call
                expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
              end
            end

            # multi select normal
            %w(includes does_not_include).each do |operator|
              it "test_multi_dd_with_operator_#{operator}" do
                cws_ms_field = TicketHelper.instance_method(:create_multiselect_dropdown_field).bind(self).call({ choices: [{'value' => 'India'}, {'value' => 'Australia'}, {'value' => 'England'}]})
                if %w(does_not_include).include?(operator)
                  ticket = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id })
                else
                  ticket = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id, custom_field: {  "#{cws_ms_field.name}" => cws_ms_field.picklist_values.pluck(:display_id)} })
                end
                survey_trigger.update({
                  event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                  config: { 'condition_data': {
                    any: [
                      { name: "cf_#{cws_ms_field.name.gsub(/_\d+$/, '')}", operator: operator, value: ['India'] }
                    ]
                  }}
                })
                service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                allow(service).to receive(:execute_adhoc_trigger)
                service.call
                expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
              end

              it "test_multi_dd_with_operator_#{operator}_if_no_matches_found" do
                cws_ms_field1 = TicketHelper.instance_method(:create_multiselect_dropdown_field).bind(self).call({ choices: [{'value' => 'India1'}, {'value' => 'Australia1'}, {'value' => 'England1'}]})
                if %w(does_not_include).include?(operator)
                  ticket = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id, custom_field: {  "#{cws_ms_field1.name}" => cws_ms_field1.picklist_values.pluck(:display_id)} })
                else
                  ticket = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id, custom_field: {  "#{cws_ms_field1.name}" => [cws_ms_field1.picklist_values.pluck(:display_id).last] } })
                end
                survey_trigger.update({
                  event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                  config: { 'condition_data': {
                    any: [
                      { name: "cf_#{cws_ms_field1.name.gsub(/_\d+$/, '')}", operator: operator, value: ['Australia1'] }
                    ]
                  }}
                })
                service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                allow(service).to receive(:execute_adhoc_trigger)
                service.call
                expect(service).not_to have_received(:execute_adhoc_trigger)
              end
            end

            # single select lookup
            %w(requesters agents assets all_users departments).each do |lookup_entity|
              %w(is is_not includes does_not_include is_empty is_not_empty).each do |operator|
                it "test_single_dd_#{lookup_entity}_with_operator_#{operator}" do
                  lookup_field = create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[lookup_entity.to_sym] - 1 })
                  lookup_entity_association = case lookup_entity
                  when 'assets'
                    'config_items'
                  when 'all_users'
                    'users'
                  else
                    lookup_entity
                  end
                  entity_field = @account.send(lookup_entity_association).first
                  if %w(is_not does_not_include is_empty).include?(operator)
                    ticket = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id })
                  else
                    ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id })
                    ticket.ticket_additional_data[lookup_field.prefered_ff_col] = entity_field.id
                    ticket.ticket_additional_data.save
                  end
                  value = { id: entity_field.id, value: entity_field.name }
                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: "cf_#{lookup_field.name.gsub(/_\d+$/, '')}", operator: operator, value: %w(includes does_not_include).include?(operator) ? [value] : value }
                      ]
                    }}
                  })
                  service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                  allow(service).to receive(:execute_adhoc_trigger)
                  service.call
                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end
            end

            # multi select lookup
            %w(requesters agents assets all_users departments).each do |lookup_entity|
              %w(includes does_not_include is_empty is_not_empty).each do |operator|
                it "test_multi_lookup_dd_for_source_#{lookup_entity}_with_operator_#{operator}" do
                  lookup_field = TicketHelper.instance_method(:create_multi_lookup_field).bind(self).call({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[lookup_entity.to_sym] - 1 })
                  lookup_entity_association = case lookup_entity
                  when 'assets'
                    'config_items'
                  when 'all_users'
                    'users'
                  else
                    lookup_entity
                  end
                  entity_field = @account.send(lookup_entity_association).first
                  ticket = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id, custom_field: { "#{lookup_field.name}" => "#{entity_field.id}" } })
                  ticket.instance_variable_set(:@multi_select_fields, nil)
                  survey_trigger.update({
                    event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                    config: { 'condition_data': {
                      any: [
                        { name: "cf_#{lookup_field.name.gsub(/_\d+$/, '')}", operator: operator, value: [{ id: entity_field.id, value: entity_field.name }] }
                      ]
                    }}
                  })
                  ticket = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id }) if %w(is_empty does_not_include).include?(operator)
                  service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
                  allow(service).to receive(:execute_adhoc_trigger)
                  service.call
                  expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
                end
              end
            end
          end

          context 'with deleted custom fields' do
            it 'should not match survey trigger with all match condition' do
              Workspace.primary_workspace.make_current
              new_survey_matcher_custom_text = create_custom_field_ticket("survey_matcher_custom_text_#{Time.now.to_i}", :text, { workspace_id: Workspace.current.display_id })
              allow_any_instance_of(Flexifield).to receive(:set_flexifield_value)
              survey_trigger.update({
                event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                config: { 'condition_data': {
                  all: [
                    { name: "cf_#{new_survey_matcher_custom_text.name.gsub(/_\d+$/, '')}", operator: 'contains', value: 'test' }
                  ]
                }}
              })
              new_survey_matcher_custom_text.destroy
              ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id, custom_field: { new_survey_matcher_custom_text.name => 'test' })
              service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id, changes: { 'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id] }})
              allow_any_instance_of(Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({})
              allow(service).to receive(:execute_adhoc_trigger)
              service.call
              expect(service).not_to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end
          end

          context 'when condition is all' do
            it 'matches the condition if all conditions are satisfied' do
              survey_trigger.update({
                event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id },
                config: { 'condition_data': {
                  all: [
                    { name: 'priority', operator: 'is', value: 1 },
                    { name: 'impact', operator: 'is', value: 1 }
                  ]
                }}
              })

              ticket.update({ priority: 1, impact: 1 })

              service = described_class.new(
                action: action,
                params: {
                  entity_id: ticket.id,
                  workspace_id: ticket.workspace_id,
                  changes: {
                    'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id]
              }})

              allow(service).to receive(:execute_adhoc_trigger)
              service.call
              expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end
          end

          context 'with nil in condition name' do
            it 'it should not call adhoc trigger for single condition with any match type' do
              survey_trigger.update({event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id }})
              survey_trigger.update_columns(config: { 'condition_data': { any: [{ name: nil, operator: 'is', value: 1 }]}})
              ticket.update({ priority: 1, impact: 1 })

              service = described_class.new(
                action: action,
                params: {
                  entity_id: ticket.id,
                  workspace_id: ticket.workspace_id,
                  changes: {
                    'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id]
              }})

              allow(service).to receive(:execute_adhoc_trigger)
              service.call
              expect(service).not_to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end

            it 'it should call adhoc trigger for multi condition with any match type' do
              survey_trigger.update({event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id }})
              survey_trigger.update_columns(config: { 'condition_data': { any: [{ name: nil, operator: 'is', value: 1 }, { name: 'priority', operator: 'is', value: 1 }]}})
              ticket.update({ priority: 1, impact: 1 })

              service = described_class.new(
                action: action,
                params: {
                  entity_id: ticket.id,
                  workspace_id: ticket.workspace_id,
                  changes: {
                    'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id]
              }})

              allow(service).to receive(:execute_adhoc_trigger)
              service.call
              expect(service).to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end

            it 'it should not call adhoc trigger for single condition with all match type' do
              survey_trigger.update({event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id }})
              survey_trigger.update_columns(config: { 'condition_data': { all: [{ name: nil, operator: 'is', value: 1 }]}})
              ticket.update({ priority: 1, impact: 1 })

              service = described_class.new(
                action: action,
                params: {
                  entity_id: ticket.id,
                  workspace_id: ticket.workspace_id,
                  changes: {
                    'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id]
              }})

              allow(service).to receive(:execute_adhoc_trigger)
              service.call
              expect(service).not_to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end

            it 'it should not call adhoc trigger for multi condition with all match type' do
              survey_trigger.update({event: { 'name': 'group', 'from': @account.groups_from_cache.first.id, 'to': @account.groups_from_cache.second.id }})
              survey_trigger.update_columns(config: { 'condition_data': { all: [{ name: nil, operator: 'is', value: 1 }, { name: 'priority', operator: 'is', value: 1 }]}})
              ticket.update({ priority: 1, impact: 1 })

              service = described_class.new(
                action: action,
                params: {
                  entity_id: ticket.id,
                  workspace_id: ticket.workspace_id,
                  changes: {
                    'group_id' => [@account.groups_from_cache.first.id, @account.groups_from_cache.second.id]
              }})

              allow(service).to receive(:execute_adhoc_trigger)
              service.call
              expect(service).not_to have_received(:execute_adhoc_trigger).with(survey_trigger)
            end
          end
        end

        context '#trigger with user regulation' do
          before do
            survey_trigger.update({ event: { 'name':'status', 'from':2, 'to':3 } })
            allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_for).and_return(User.last.id)
            allow(service).to receive(:execute_adhoc_trigger).and_call_original
            allow(service).to receive(:process_channel)
          end

          it 'should call process_channel for each audience if regulate is not set' do
            survey_trigger.update(config: survey_trigger.config.merge('regulate' => {}, 'condition_data' => {}), audience: %w(requester requested_for))

            subject
            survey_trigger_channels.each do |channel|
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], ticket.requester.id)
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], User.last.id)
            end

            subject
            survey_trigger_channels.each do |channel|
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], ticket.requester.id)
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], User.last.id)
            end
          end

          it 'should call process_channel as per the regulation for all audiences in the trigger' do
            allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: {}))
            survey_trigger.update(config: survey_trigger.config.merge('regulate' => { count: 2, expiry: 30 }, 'condition_data' => {}), audience: %w(requester))
            subject
            subject
            survey_trigger_channels.each do |channel|
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], ticket.requester.id).once
            end
          end

          it 'should call process_channel after regulation expiry as expected for each audience' do
            allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: {}))
            allow_any_instance_of(Helpdesk::Ticket).to receive(:requester).and_return(User.second)
            survey_trigger.update(config: survey_trigger.config.merge('regulate' => { count: 2, expiry: 30 }, 'condition_data' => {}), audience: %w(requester))
            subject
            survey_trigger_channels.each do |channel|
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], ticket.requester.id).once
            end
            # setting the redis key to nil
            redis_key = Redis::RedisKeys::REGULATE_SURVEY_TRIGGER_CONFIG % {account_id: @account.id, survey_trigger_id: survey_trigger.id, user_id: ticket.requester.id }
            BaseRedis.del(redis_key)

            subject
            survey_trigger_channels.each do |channel|
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], ticket.requester.id).once
            end
          end

          it 'should call process_channel for each agent as audience if agent_survey is set' do
            allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: {}))
            allow_any_instance_of(Account).to(receive(:agent_survey?).and_return(true))
            allow_any_instance_of(Helpdesk::Ticket).to receive(:requester).and_return(User.first)
            survey_trigger.update(config: survey_trigger.config.merge('regulate' => { count: 2, expiry: 30 }, 'condition_data' => {}), audience: %w(requester))
            subject

            survey_trigger_channels.each do |channel|
              expect(service).to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], ticket.requester.id).once
            end
          end

          it 'should not call process_channel for agent as audience if agent_survey is not set' do
            allow_any_instance_of(Account).to(receive(:agent_survey?).and_return(false))
            allow_any_instance_of(Helpdesk::Ticket).to receive(:requester).and_return(User.first)
            survey_trigger.update(config: survey_trigger.config.merge('regulate' => { count: 2, expiry: 30 }, 'condition_data' => {}), audience: %w(requester))
            subject

            survey_trigger_channels.each do |channel|
              expect(service).not_to have_received(:process_channel).with(survey_trigger.survey_id, channel['id'], channel['type'], ticket.requester.id)
            end
          end
        end

        context '#survey trigger regulation - migration support - verify' do
          let(:regulation_service) { described_class.new(action: action, params: params) }

          it 'when survey fetch - failure' do
            user_id = User.last.id
            redis_key = regulation_service.send(:regulate_survey_trigger_key, survey_trigger, user_id)
            expect(regulation_service.send(:regulate_migration_support, survey_trigger, redis_key, user_id)).to be_nil
          end

          it 'when survey fetch - success' do
            allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: {}))
            regulation_service.send(:fetch_survey_data, survey_trigger)
            user_id = User.last.id
            redis_key = regulation_service.send(:regulate_survey_trigger_key, survey_trigger, user_id)
            expect(regulation_service.send(:regulate_migration_support, survey_trigger, redis_key, user_id)).to be_nil
          end

          it 'when survey fetch - success - meta - survey id is present' do
            survey_id = Time.now.to_i
            meta = {
              'meta' => {
              'product_meta' =>  {
                  'survey_id' => survey_id
                }
              }
            }
            allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: meta))
            regulation_service.send(:fetch_survey_data, survey_trigger)
            user_id = User.last.id
            redis_key = regulation_service.send(:regulate_survey_trigger_key, survey_trigger, user_id)
            expect(regulation_service.send(:regulate_migration_support, survey_trigger, redis_key, user_id)).to be_nil
          end

          it 'when survey fetch - success - meta - survey id is present - regulate key is present' do
            survey_id = Time.now.to_i
            meta = {
              'meta' => {
              'product_meta' =>  {
                  'survey_id' => survey_id
                }
              }
            }
            allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: meta))
            regulation_service.send(:fetch_survey_data, survey_trigger)
            user_id = User.last.id
            BaseRedis.set_key(regulation_service.send(:regulate_survey_key, survey_id, user_id), 1)
            redis_key = regulation_service.send(:regulate_survey_trigger_key, survey_trigger, user_id)
            expect(regulation_service.send(:regulate_migration_support, survey_trigger, redis_key, user_id)).to eq('1')
          end

          it 'when survey fetch - failue - meta - survey id is present - regulate key is present' do
            survey_id = Time.now.to_i
            meta = {
              'meta' => {
              'product_meta' =>  {
                  'survey_id' => survey_id
                }
              }
            }
            allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: meta))
            regulation_service.send(:fetch_survey_data, survey_trigger)
            user_id = user.id
            redis_key = regulation_service.send(:regulate_survey_trigger_key, survey_trigger, user_id)
            allow(BaseRedis).to receive(:get_key).and_return(2)
            expect(regulation_service.send(:regulate_migration_support, survey_trigger, redis_key, user_id)).to eq(2)
          end

          it 'when survey fetch - success - meta - survey id is not present' do
            meta = { 'meta' => { 'product_meta' => {} } }
            allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: meta))
            regulation_service.send(:fetch_survey_data, survey_trigger)
            user_id = User.last.id
            redis_key = regulation_service.send(:regulate_survey_trigger_key, survey_trigger, user_id)
            expect(regulation_service.send(:regulate_migration_support, survey_trigger, redis_key, user_id)).to be_nil
          end
        end
      end

      context 'when action is fetch_matched_survey with send_while param' do
        let(:action) { 'fetch_matched_survey' }
        let(:params) do
          {
            entity_id: ticket.id,
            workspace_id: ticket.workspace_id,
            account_id: @account.id,
            changes: { 'status' => [2, 3] } # Simulating a status change from 2 to 3
          }
        end

        before do
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201))
        end

        it 'calls the fetch_matched_survey method for all replies option' do
          updated_params = params.deep_dup
          updated_params.merge!(send_while: SurveyTrigger::ANY_EMAIL_RESPONSE)
          survey_trigger.update({ audience: ['requester'], event: { 'name': Constants::ALL_REPLIES }, config: {'condition_data':{}}  })
          service_new = described_class.new(action: action, params: updated_params)
          expect(service_new.call[0]).to eq(survey_trigger)
        end

        it 'calls the fetch_matched_survey method for manually added option' do
          updated_params = params.deep_dup
          updated_params.merge!(send_while: SurveyTrigger::SPECIFIC_EMAIL_RESPONSE)
          survey_trigger.update({ audience: ['requester'], event: { 'name': Constants::MANUALLY_SELECTED }, config: {'condition_data':{}}  })
          service_new = described_class.new(action: action, params: updated_params)
          expect(service_new.call[0]).to eq(survey_trigger)
        end
      end
    end

    describe 'custom mailbox' do
      it 'should verify transaction email context' do
        allow_any_instance_of(EmailConfig).to receive(:smtp_mailbox).and_return(Time.now.to_i)
        result = service.send(:request_body, Csat::Constants::EMAIL_CHANNEL)
        email_config = ticket.reply_email_config
        expect(result['channel_context']).to eq({ 'custom_domain' => "#{ticket.url_protocol}://#{ticket.portal_host}", email: { 'from_name' => email_config.name, 'from_email' => email_config.reply_email, 'custom_smtp_config_id' => email_config.id.to_s }})
      end
    end

    describe '#satisfaction_survey_embed_content' do
      context 'when email embed code is blank' do
        before do
          allow(described_class).to receive(:survey_email_embed_code).with(ticket: ticket).and_return(nil)
        end

        it 'returns nil' do
          expect(described_class.satisfaction_survey_embed_content(ticket)).to be_nil
        end
      end

      context 'when email embed code is present' do
        let(:email_embed_code) { { 'email_embed_code' => Faker::Name.name } }

        before do
          allow(described_class).to receive(:survey_email_embed_code).with(ticket: ticket).and_return(email_embed_code)
        end

        it 'calls SurveyHelper.render_content_for_placeholder with correct params' do
          expect(SurveyHelper).to receive(:render_content_for_placeholder).with(
            {
              ticket: ticket,
              survey: nil,
              token: nil,
              surveymonkey_survey: nil,
              csat_survey_email_embed_content: email_embed_code
            }
          ).and_return('rendered_content')
          result = described_class.satisfaction_survey_embed_content(ticket)
          expect(result).to eq('rendered_content')
        end
      end

      describe 'survey_email_embed_code retry mechanism' do
        let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger, survey_id: '123', channels: [{'id' => '456', 'type' => 'EMAIL_EMBED'}]) }
        let(:contact) { ticket.requester }
        let(:transaction_id) { 'test_transaction_123' }

        before do
          allow(described_class).to receive(:fetch_placeholder_survey_trigger)
            .with(ticket, SurveyTrigger::PLACE_HOLDER)
            .and_return([survey_trigger, transaction_id])
          allow(described_class).to receive(:fetch_embed_request_body)
            .and_return({ 'transaction_id' => transaction_id })
          allow(Account).to receive(:current).and_return(@account)
          allow(ticket).to receive(:display_id).and_return('TST-001')
        end

        context 'when SurveyService raises retryable errors' do
          it 'retries Faraday::TimeoutError and eventually succeeds' do
            call_count = 0
            allow(::Csat::SurveyService).to receive(:call) do |_args|
              call_count += 1
              raise Faraday::TimeoutError.new('Connection timeout') if call_count <= 1
              { 'email_embed_code' => 'success_after_timeout_retry' }
            end
            expect(Rails.logger).to receive(:error).once.with(include('attempt 1/2'))
            result = described_class.survey_email_embed_code(ticket: ticket)
            expect(call_count).to eq(2) # 1 initial + 1 retry
            expect(result).to eq('success_after_timeout_retry')
          end

          it 'exhausts all retries and returns empty string' do
            call_count = 0
            allow(::Csat::SurveyService).to receive(:call) do |_args|
              call_count += 1
              raise Faraday::TimeoutError.new('Always fails')
            end
            result = described_class.survey_email_embed_code(ticket: ticket)
            expect(call_count).to eq(3) # 1 initial + 2 retries (max_attempts)
            expect(result).to eq('')
          end
        end

        context 'when SurveyService raises non-retryable errors' do
          it 'does not retry ArgumentError' do
            call_count = 0
            allow(::Csat::SurveyService).to receive(:call) do |_args|
              call_count += 1
              raise ArgumentError.new('Invalid survey parameters')
            end
            result = described_class.survey_email_embed_code(ticket: ticket)
            expect(call_count).to eq(1) # No retries
            expect(result).to eq('')
          end
        end

        context 'when survey_trigger is not found' do
          it 'returns nil without attempting retries' do
            allow(described_class).to receive(:fetch_placeholder_survey_trigger)
              .and_return([nil, nil])
            expect(::Csat::SurveyService).not_to receive(:call)
            expect(Rails.logger).not_to receive(:error)
            result = described_class.survey_email_embed_code(ticket: ticket)
            expect(result).to be_nil
          end
        end

        context 'when email_embed_collector is not present' do
          it 'returns nil without attempting retries' do
            survey_trigger_without_collector = FactoryBot.create(:csat_survey_trigger, survey_id: '123', channels: [])
            allow(survey_trigger_without_collector).to receive(:email_embed_collector).and_return(nil)
            allow(described_class).to receive(:fetch_placeholder_survey_trigger)
              .and_return([survey_trigger_without_collector, transaction_id])
            expect(::Csat::SurveyService).not_to receive(:call)
            expect(Rails.logger).not_to receive(:error)
            result = described_class.survey_email_embed_code(ticket: ticket)
            expect(result).to be_nil
          end
        end

        context 'when SurveyService returns success response' do
          it 'returns empty string when response has success key' do
            allow(::Csat::SurveyService).to receive(:call) do
              { success: false, error: 'Some error' } # Response with :success key
            end
            result = described_class.survey_email_embed_code(ticket: ticket)
            expect(result).to eq('')
          end

          it 'logs success and returns email_embed_code when successful' do
            allow(::Csat::SurveyService).to receive(:call) do
              { 'email_embed_code' => '<div>Success embed code</div>' }
            end
            expect(Rails.logger).to receive(:info).with(
              include('Survey Serv Email Embed Adhoc trigger invoked')
            )
            result = described_class.survey_email_embed_code(ticket: ticket)
            expect(result).to eq('<div>Success embed code</div>')
          end
        end
      end
    end

    describe '#fetch_user_ids' do
      it 'should return audience requested_for for service request' do
        sr = create_service_request
        request_params = params.merge({ entity_id: sr.id })
        service = described_class.new(action: action, params: request_params)
        expect(service.send(:fetch_user_ids, 'requested_for')).to eq([sr.requested_for])
      end

      it 'returns [] when multi_select_values is nil' do
        ms_lookup_field = create_multi_lookup_field
        expect(service.send(:fetch_user_ids, ms_lookup_field.api_name)).to eq([])
      end

      it 'returns [] when multi_dropdown_data has nil value for the key' do
        ticket = instance_double(
          Helpdesk::Ticket,
          workspace: instance_double('Workspace', memoized_all_ticket_fields_by_name: {
            "msf_test_#{Account.current.id}" => { 'field_type' => 'custom_multi_lookup', 'prefered_ff_col' => 'mstf_01' }
          }),
          multi_select_values: instance_double('Helpdesk::TicketMsValue', multi_dropdown_data: nil)
        )
        allow(service).to receive(:ticket).and_return(ticket)
        expect(service.send(:fetch_user_ids, 'msf_test')).to eq([])
      end

      it 'returns value when multi_dropdown_data has array for the key' do
        ms_lookup_field = create_multi_lookup_field
        ticket = create_ticket({ custom_field: { "#{ms_lookup_field.name}" => [user.id] } })
        service = described_class.new(action: action, params: { entity_id: ticket.id, workspace_id: ticket.workspace_id })
        expect(service.send(:fetch_user_ids, ms_lookup_field.api_name)).to eq([user.id])
      end

      it 'should not return audience requested_for for ticket' do
        expect(service.send(:fetch_user_ids, 'requested_for')).to be_nil
      end

      it 'should not return audience - when invalid lookup field is sent' do
        expect(service.send(:fetch_user_ids, "cf_custom_#{Time.now.to_i}")).to be_nil
      end

      it 'should not return audience - when custom dropdown is sent' do
        ticket_custom_dropdown_field = create_custom_field_dropdown
        expect(service.send(:fetch_user_ids, ticket_custom_dropdown_field.api_name)).to eq([])
      end
    end

    describe '#process_channel' do
      it 'should call survey service for portal collector' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: {}))
        expect(service.send(:process_channel, survey_trigger.survey_id, survey_trigger.portal_collector['id'], Constants::PORTAL_CHANNEL, user.id)).to eq({})
      end
    end

    describe 'placeholder' do
      it 'should fetch matched trigger for survey placeholders' do
        updated_params = params.deep_dup
        updated_params.merge!(send_while: SurveyTrigger::PLACE_HOLDER)
        survey_trigger.update({ audience: ['requester'], event: { 'name': Constants::MANUALLY_SELECTED }, config: {'condition_data':{}}  })
        service_new = described_class.new(action: action, params: updated_params)
        expect(service_new.call[0]).to eq(survey_trigger)
      end
    end

    describe 'email embed content' do
      let(:email_embed_code) { { 'email_embed_code' => Faker::Name.name } }

      context 'trigger' do
        it 'should not fetch content if survey trigger is not present' do
          expect(described_class.survey_email_embed_code(ticket: ticket)).to be_nil
        end

        it 'should not fetch content if email embed collector is not present' do
          survey_trigger.update({ config: {'condition_data':{} }})
          allow_any_instance_of(SurveyTrigger).to receive(:email_embed_collector).and_return(nil)
          expect(described_class.survey_email_embed_code(ticket: ticket)).to be_nil
        end

        it 'should not fetch content if user is not allowed to embed content' do
          ticket.requester_id = @agent.id
          ticket.save
          expect(described_class.survey_email_embed_code(ticket: ticket)).to be_nil
        end

        it 'should fetch content if user is not allowed to embed content - agent surveys is enabled' do
          ticket.requester_id = @agent.id
          ticket.save
          allow_any_instance_of(Account).to receive(:agent_survey?).and_return(true)
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: email_embed_code ))
          survey_trigger.update({ config: {'condition_data':{} }})
          expect(described_class.survey_email_embed_code(ticket: ticket)).to eq(email_embed_code['email_embed_code'])
        end

        it 'should fetch content if user is not allowed to embed content - agent surveys is enabled when reply is enabled' do
          ticket.requester_id = @agent.id
          ticket.save
          allow_any_instance_of(Account).to receive(:agent_survey?).and_return(true)
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: email_embed_code ))
          survey_trigger.update({ config: {'condition_data':{} }})
          expect(described_class.survey_email_embed_code(ticket: ticket, reply: true)).to eq(email_embed_code['email_embed_code'])
        end

        it 'should not fetch content if survey serv platform request ails' do
          note = create_note({ source: ticket.source, ticket_id: ticket.id, body: Faker::Name.name, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email] })
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 400))
          survey_trigger.update({ config: {'condition_data':{} }})
          expect(described_class.survey_email_embed_code(ticket: ticket, note: note)).to eq('')
        end

        it 'should not fetch content if survey serv platform raise exception' do
          note = create_note({ source: ticket.source, ticket_id: ticket.id, body: Faker::Name.name, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email] })
          allow_any_instance_of(Proxy).to receive(:call).and_raise(StandardError)
          survey_trigger.update({ config: {'condition_data':{} }})
          expect(described_class.survey_email_embed_code(ticket: ticket, note: note)).to eq('')
        end
      end

      context 'preview' do
        it 'should not fetch content if survey trigger is not present' do
          expect(described_class.survey_embed_content(ticket)).to be_nil
        end

        it 'should not fetch content if email embed collector is not present' do
          survey_trigger.update({ config: {'condition_data':{} }})
          allow_any_instance_of(SurveyTrigger).to receive(:email_embed_collector).and_return(nil)
          expect(described_class.survey_embed_content(ticket)).to be_nil
        end

        it 'should not fetch content if survey serv platform request ails' do
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 400))
          survey_trigger.update({ config: {'condition_data':{} }})
          expect(described_class.survey_embed_content(ticket)).to be_nil
        end

        it 'should not fetch content if survey serv platform raise exception' do
          allow_any_instance_of(Proxy).to receive(:call).and_raise(StandardError)
          survey_trigger.update({ config: {'condition_data':{} }})
          expect(described_class.survey_embed_content(ticket)).to be_nil
        end

        it 'should fetch content if user is not allowed to embed content - agent surveys is enabled' do
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: email_embed_code ))
          survey_trigger.update({ config: {'condition_data':{} }})
          expect(described_class.survey_embed_content(ticket)).to be_present
        end
      end
    end

    describe '#user_complies_with_regulation?' do
      let(:user_id) { user.id }

      context 'when regulate count is 0' do
        it 'returns true immediately' do
          allow(survey_trigger).to receive(:regulate).and_return({ 'count' => 0 })
          expect(service.send(:user_complies_with_regulation?, survey_trigger, user_id)).to be_truthy
        end
      end

      context 'when regulate count is 1' do
        it 'returns true immediately (special case)' do
          allow(survey_trigger).to receive(:regulate).and_return({ 'count' => 1 })
          expect(service.send(:user_complies_with_regulation?, survey_trigger, user_id)).to be_truthy
        end
      end

      context 'when redis value is present and count is 3' do
        it 'returns true only when redis counter modulo count is 0' do
          allow(survey_trigger).to receive(:regulate).and_return({ 'count' => 3, 'expiry' => 1 })
          allow(service).to receive(:regulate_survey_trigger_key).and_return('some_key')
          allow(service).to receive(:regulate_migration_support).and_return(5)
          allow(BaseRedis).to receive(:incr_key).with('some_key').and_return(6)
          expect(service.send(:user_complies_with_regulation?, survey_trigger, user_id)).to be_truthy
        end

        it 'returns false when redis counter modulo count is not 0' do
          allow(survey_trigger).to receive(:regulate).and_return({ 'count' => 3, 'expiry' => 1 })
          allow(service).to receive(:regulate_survey_trigger_key).and_return('some_key')
          allow(service).to receive(:regulate_migration_support).and_return(2)
          allow(BaseRedis).to receive(:incr_key).with('some_key').and_return(4)
          expect(service.send(:user_complies_with_regulation?, survey_trigger, user_id)).to be_falsey
        end
      end
    end

    private

    def survey_trigger_channels
      survey_trigger.channels.reject { |channel| [Constants::EMAIL_EMBED_CHANNEL].include?(channel['type']) }
    end

    def get_custom_field_for(field_type)
      @custom_fields ||= {}
      @custom_fields[field_type] ||= begin
        {
          'custom_text' => survey_matcher_custom_text,
          'custom_para' => survey_matcher_custom_para,
          'custom_number' => survey_matcher_custom_number,
          'custom_decimal' => survey_matcher_custom_decimal,
          'custom_checkbox' => survey_matcher_custom_checkbox
        }[field_type]
      end
    end

    def get_global_custom_field_for(field_type)
      @global_custom_fields ||= {}
      @global_custom_fields[field_type] ||= {
        'custom_text' => global_survey_matcher_custom_text,
        'custom_para' => global_survey_matcher_custom_para,
        'custom_number' => global_survey_matcher_custom_number,
        'custom_decimal' => global_survey_matcher_custom_decimal,
        'custom_checkbox' => global_survey_matcher_custom_checkbox
      }[field_type]
    end
  end
end
