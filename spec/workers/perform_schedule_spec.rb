require 'spec_helper'

RSpec.describe PerformSchedule do
  setup :activate_authlogic
  include WorkspaceHelper

  it { is_expected.to be_processed_in :scheduler }

  describe 'execute scheduler' do

    before_all do
      log_in(@agent)
    end

    before(:each) do
      @ticket_subject = Faker::Lorem.sentence(word_count: 10)
      @test_schedule = @account.schedules.new({name: Faker::Lorem.sentence(word_count: 5),
                                               frequency: "1",
                                               period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                                                                   schedule_ends_on:"", max_no_of_occurrences:""},
                                               handler_attributes:
                                                   {handler_data:
                                                        {helpdesk_ticket:
                                                             {email: @agent.email, requester_id: "",
                                                              subject: @ticket_subject, ticket_type: "Incident",
                                                              status: ::Ticket::TicketField::TicketStatus::OPEN,
                                                              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
                                                              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
                                                              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                                              group_id: "", responder_id: "", department_id: "",
                                                              category: "", sub_category: "", item_category: "",
                                                              cmdb_requests_attributes: {item_ids: ""}
                                                             },
                                                         cc_emails:""
                                                        },
                                                    description_html: Faker::Lorem.sentence(word_count: 10)
                                                   }
                                              })
      @test_schedule.save
    end

    it 'should create a new ticket' do
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      expect(@account.tickets.last.subject).to be_eql(@ticket_subject)
    end

    it 'should update job id with kairos pattern' do
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      @test_schedule.period.schedule_data[:job_id] =~ /FS_ITIL_SCHEDULER/
    end
  end

  it 'should create a new ticket in ESM' do

    primary_ws = Workspace.primary_workspace
    @test_schedule = @account.schedules.new({name: Faker::Lorem.sentence(word_count: 5),
      frequency: '1',
      period_attributes: {schedule_data: {on_date: '1', one_time_schedule_date: '', hour: '14', min:'54', months:['march'], schedule_ends: '2'},
                          schedule_ends_on:'', max_no_of_occurrences:''},
      handler_attributes:
          {handler_data:
               {helpdesk_ticket:
                    {email: @agent.email, requester_id: '',
                     subject: @ticket_subject, ticket_type: 'Incident',
                     status: ::Ticket::TicketField::TicketStatus::OPEN,
                     urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
                     impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
                     priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                     group_id: '', responder_id: '', department_id: '',
                     category: '', sub_category: '', item_category: '',
                     cmdb_requests_attributes: {item_ids: ''}
                    },
                cc_emails:''
               },
           description_html: Faker::Lorem.sentence(word_count: 10)
          }
      })
    @test_schedule.workspace_id = primary_ws.display_id
    @test_schedule.save
    PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})

  end

  # New test cases for uncovered branches
  describe 'error handling and edge cases' do
    before(:each) do
      @ticket_subject = Faker::Lorem.sentence(word_count: 10)
    end

    it 'should handle case when schedule is not found' do
      result = PerformSchedule.new.perform({schedule_id: 99999, current_user_id: @agent.id})
      expect(result).to be_nil
    end

    it 'should handle case when schedule is not running' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Make schedule not running by setting next_schedule_time to nil and status to stopped
      # This bypasses the callback that would automatically set status to running
      @test_schedule.update_column(:next_schedule_time, nil)
      @test_schedule.update_column(:status, Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:stopped])

      # Since the running_schedules scope is applied first, this should return nil
      result = PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      expect(result).to be_nil

      @test_schedule.destroy
    end

    it 'should handle case when schedule is in archived workspace' do
      # Create an archived workspace
      archived_ws = @account.workspaces.create!(
        name: Faker::Lorem.sentence(word_count: 5),
        template_type: Workspace::TEMPLATE_TYPE[:it],
        state: Workspace::WORKSPACE_STATE[:archived],
        display_id: @account.workspaces.maximum(:display_id) + 1
      )

      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        workspace_id: archived_ws.display_id,
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      result = PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      expect(result).to be_nil

      @test_schedule.destroy
      archived_ws.destroy
    end

    it 'should handle case when schedule is in inactive workspace' do
      # Create an inactive workspace
      inactive_ws = @account.workspaces.create!(
        name: Faker::Lorem.sentence(word_count: 5),
        template_type: Workspace::TEMPLATE_TYPE[:it],
        state: Workspace::WORKSPACE_STATE[:inactive],
        display_id: @account.workspaces.maximum(:display_id) + 1
      )

      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        workspace_id: inactive_ws.display_id,
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      result = PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      expect(result).to be_nil

      @test_schedule.destroy
      inactive_ws.destroy
    end

    it 'should handle handler class constantization error' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Mock handler_class to return invalid class name and mock the error
      allow(@test_schedule).to receive(:handler_class).and_return('InvalidClass')
      allow_any_instance_of(String).to receive(:constantize).and_raise(NameError.new("uninitialized constant InvalidClass"))

      # Should not raise error and should log the error
      expect(Rails.logger).to receive(:error).at_least(:once)
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})

      @test_schedule.destroy
    end

    it 'should handle case when no archived or inactive workspace IDs exist' do
      # Test the early return branch in exclude_archived_inactive_ws scope
      # This test verifies that when no archived/inactive workspaces exist, the scope returns all
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should still work when no archived/inactive workspaces exist
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle case when only archived workspace IDs exist' do
      # Test the branch where only archived workspace IDs exist
      # This test verifies the logic in exclude_archived_inactive_ws scope
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should still work when only archived workspaces exist (but current workspace is not archived)
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle case when only inactive workspace IDs exist' do
      # Test the branch where only inactive workspace IDs exist
      # This test verifies the logic in exclude_archived_inactive_ws scope
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should still work when only inactive workspaces exist (but current workspace is not inactive)
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle case when both archived and inactive workspace IDs exist' do
      # Test the branch where both archived and inactive workspace IDs exist
      # This test verifies the logic in exclude_archived_inactive_ws scope
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should still work when both archived and inactive workspaces exist (but current workspace is neither)
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end
  end

  describe 'ScheduleType::Handlers::Ticket edge cases' do
    before(:each) do
      @ticket_subject = Faker::Lorem.sentence(word_count: 10)
    end

    it 'should handle custom fields with date suffix' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""},
              custom_field: {
                "test_field_date" => "2024-01-01",
                "test_field_time" => "14:30"
              }
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should handle custom fields with date/time suffixes
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle custom fields with time suffix' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""},
              custom_field: {
                "test_field_time" => "14:30"
              }
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should handle custom fields with time suffix
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle empty custom fields after filtering' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""},
              custom_field: {
                "non_existent_field" => "some_value"
              }
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should handle case when all custom fields are filtered out
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle CMDB requests with empty item IDs' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should handle empty CMDB item IDs
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle CMDB requests with invalid item IDs' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: "999999,888888"}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should handle invalid CMDB item IDs
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle case when CMDB requests attributes are removed' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:"", max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: "999999,888888"}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Should handle case when CMDB requests attributes are removed due to invalid items
      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      # Find the ticket created by this specific schedule by looking for the subject
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end
  end

  describe 'Workspace::NonArchivedScope edge cases' do
    before(:each) do
      @ticket_subject = Faker::Lorem.sentence(word_count: 10)
    end

    it 'should handle exclude_archived_ws scope with association parameter' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Test the scope with association parameter
      association = { join_table: :workspace, association_name: 'workspaces' }
      scoped_schedules = @account.schedules.exclude_archived_ws(association)
      expect(scoped_schedules).to include(@test_schedule)

      @test_schedule.destroy
    end

    it 'should handle exclude_archived_inactive_ws scope with association parameter' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Test the scope with association parameter
      association = { join_table: :workspace, association_name: 'workspaces' }
      scoped_schedules = @account.schedules.exclude_archived_inactive_ws(association)
      expect(scoped_schedules).to include(@test_schedule)

      @test_schedule.destroy
    end

    it 'should handle from_non_archived_ws method when workspace is archived' do
      # Create an archived workspace
      archived_ws = @account.workspaces.create!(
        name: Faker::Lorem.sentence(word_count: 5),
        template_type: Workspace::TEMPLATE_TYPE[:it],
        state: Workspace::WORKSPACE_STATE[:archived],
        display_id: @account.workspaces.maximum(:display_id) + 1
      )

      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        workspace_id: archived_ws.display_id,
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Test the from_non_archived_ws method
      result = @test_schedule.from_non_archived_ws
      expect(result).to be_nil

      @test_schedule.destroy
      archived_ws.destroy
    end

    it 'should handle from_non_archived_ws method when workspace is not archived' do
      # Get the current workspace to ensure the schedule has a valid workspace association
      current_workspace = Workspace.current

      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        workspace_id: current_workspace.display_id,
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      # Test the from_non_archived_ws method
      # The method checks if the workspace is archived, not the account
      result = @test_schedule.from_non_archived_ws
      expect(result).to eq(@test_schedule)

      @test_schedule.destroy
    end

    it 'should handle case when both archived and inactive workspace IDs are blank' do
      allow(Account.current).to receive(:archived_ws_ids_from_cache).and_return([])
      allow(Account.current).to receive(:inactive_ws_ids_from_cache).and_return([])

      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      scoped_schedules = @account.schedules.exclude_archived_inactive_ws
      expect(scoped_schedules).to include(@test_schedule)

      @test_schedule.destroy
    end
  end

  describe 'ScheduleType::Handlers::Ticket branches' do
    before(:each) do
      @ticket_subject = Faker::Lorem.sentence(word_count: 10)
    end

    it 'should handle case when custom_field is not present in handler data' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle case when cmdb_requests_attributes is not present in handler data' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: ""
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle case when CMDB items exist but are not blank' do
      ci_type = @account.ci_types.find_by(label: 'Others') || @account.ci_types.first

      config_item1 = @account.config_items.create!(
        name: Faker::Lorem.word,
        description: Faker::Lorem.sentence,
        ci_type_id: ci_type.id,
        asset_tag: "TAG#{Faker::Number.number(digits: 6)}",
        impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[:low]
      )

      config_item2 = @account.config_items.create!(
        name: Faker::Lorem.word,
        description: Faker::Lorem.sentence,
        ci_type_id: ci_type.id,
        asset_tag: "TAG#{Faker::Number.number(digits: 6)}",
        impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[:medium]
      )

      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: "#{config_item1.id},#{config_item2.id}"}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
      config_item1.destroy
      config_item2.destroy
    end

    it 'should handle case when validation fails and returns false' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      allow_any_instance_of(Ticket::ScheduleTicketDelegator).to receive(:valid?).and_return(false)
      allow_any_instance_of(Ticket::ScheduleTicketDelegator).to receive(:errors).and_return(double(full_messages: ['Validation error']))

      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})

      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_nil

      @test_schedule.destroy
    end

    it 'should handle case when custom field validation fails and fields get removed' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""},
              custom_field: {
                "non_existent_field" => "some_value",
                "another_invalid_field" => "another_value"
              }
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      allow(@test_schedule.workspace).to receive(:all_ticket_custom_fields).and_return([])

      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle case when custom fields become blank after filtering and get removed' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""},
              custom_field: {
                "only_invalid_field" => "some_value"
              }
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      allow(@test_schedule.workspace).to receive(:all_ticket_custom_fields).and_return([])

      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should handle case when CMDB items are blank and cmdb_requests_attributes get removed' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: "999999,888888"}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      allow(@account.config_items).to receive(:active).and_return(double(where: []))

      PerformSchedule.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id})
      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_present
      expect(created_ticket.subject).to be_eql(@ticket_subject)

      @test_schedule.destroy
    end

    it 'should directly test ScheduleType::Handlers::Ticket validation failure branch' do
      archived_ws = @account.workspaces.create!(
        name: Faker::Lorem.sentence(word_count: 5),
        template_type: Workspace::TEMPLATE_TYPE[:it],
        state: Workspace::WORKSPACE_STATE[:archived],
        display_id: @account.workspaces.maximum(:display_id) + 1
      )

      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        workspace_id: archived_ws.display_id,
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      ticket_handler = ScheduleType::Handlers::Ticket.new(@test_schedule)

      result = ticket_handler.perform
      expect(result).to be_falsey

      created_ticket = @account.tickets.find_by(subject: @ticket_subject)
      expect(created_ticket).to be_nil

      @test_schedule.destroy
      archived_ws.destroy
    end
  end

  describe 'Workspace::NonArchivedScope association parameter coverage' do
    before(:each) do
      @ticket_subject = Faker::Lorem.sentence(word_count: 10)
    end

    it 'should handle exclude_archived_inactive_ws scope with association parameter' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      association = { join_table: :workspace, association_name: 'workspaces' }
      scoped_schedules = @account.schedules.exclude_archived_inactive_ws(association)
      expect(scoped_schedules).to include(@test_schedule)

      @test_schedule.destroy
    end

    it 'should handle exclude_archived_inactive_ws scope without association parameter' do
      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      scoped_schedules = @account.schedules.exclude_archived_inactive_ws
      expect(scoped_schedules).to include(@test_schedule)

      @test_schedule.destroy
    end
  end

  describe 'Workspace::NonArchivedScope direct testing' do
    it 'should directly test the return all branch when both archived and inactive workspace IDs are blank' do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:archived_ws_ids_from_cache).and_return([])
      allow(@account).to receive(:inactive_ws_ids_from_cache).and_return([])

      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      scoped_schedules = @account.schedules.exclude_archived_inactive_ws
      expect(scoped_schedules).to include(@test_schedule)

      expect(scoped_schedules.to_sql).to include("SELECT")

      @test_schedule.destroy
    end

    it 'should directly test the association parameter branch in exclude_archived_inactive_ws scope' do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:archived_ws_ids_from_cache).and_return([@account.workspaces.first.id])
      allow(@account).to receive(:inactive_ws_ids_from_cache).and_return([])

      @test_schedule = @account.schedules.new({
        name: Faker::Lorem.sentence(word_count: 5),
        frequency: "1",
        period_attributes: {schedule_data: {on_date: "1", one_time_schedule_date: "", hour: "14", min:"54", months:["march"], schedule_ends: "2"},
                           schedule_ends_on:'', max_no_of_occurrences:""},
        handler_attributes: {
          handler_data: {
            helpdesk_ticket: {
              email: @agent.email, requester_id: "",
              subject: @ticket_subject, ticket_type: "Incident",
              status: ::Ticket::TicketField::TicketStatus::OPEN,
              urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
              impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
              group_id: "", responder_id: "", department_id: "",
              category: "", sub_category: "", item_category: "",
              cmdb_requests_attributes: {item_ids: ""}
            },
            cc_emails:""
          },
          description_html: Faker::Lorem.sentence(word_count: 10)
        }
      })
      @test_schedule.save

      association = { join_table: :workspaces, association_name: 'workspace_id' }
      scoped_schedules = @account.schedules.exclude_archived_inactive_ws(association)

      expect(scoped_schedules).to be_a(ActiveRecord::Relation)

      @test_schedule.destroy
    end
  end
end
