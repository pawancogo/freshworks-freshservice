# frozen_string_literal: true
require 'spec_helper'

RSpec.describe PerformScheduleByTimeZone do
  setup :activate_authlogic

  it { is_expected.to be_processed_in :scheduler }

  describe 'execute scheduler' do
    before_all do
      log_in(@agent)
      Itil::Schedule.destroy_all
    end

    before(:each) do
      PerformSchedule.clear
      @ticket_subject = Faker::Lorem.sentence(word_count: 10)
      @test_schedule = @account.schedules.new({ name: Faker::Lorem.sentence(word_count: 5),
                                                status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending],
                                                frequency: '3',
                                                period_attributes: { schedule_data: { on_date: '', one_time_schedule_date: Time.zone.now.time, hour: Time.zone.now.hour, min: Time.zone.now.min , months:['march'], schedule_ends: '2'},
                                                                   schedule_ends_on:'', max_no_of_occurrences:''},
                                                handler_attributes:
                                                   { handler_data:
                                                        { helpdesk_ticket:
                                                             { email: @agent.email, requester_id: '',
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
      @test_schedule.save
    end

    it 'should enqueue kairos jobs' do
      expect(Scheduler::KairosScheduler.jobs.size).to be(1)
      PerformScheduleByTimeZone.new.perform({schedule_id: @test_schedule.id, current_user_id: @agent.id, hour: '19'})
      # runs for test shard and sandbox shard
      expect(Scheduler::KairosScheduler.jobs.size).to be(3)
    end

  end
end
