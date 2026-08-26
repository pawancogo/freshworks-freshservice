require 'spec_helper'

describe Itil::SchedulesController do
  include Catalog::ItemHelper
	include Itil::RouteHelper
	include WorkspaceHelper
	include AccountHelper
	include TicketHelper
	include Cmdb::CmdbTestHelper
	include RolesHelper
	include WorkspacesHelper
	include Cmdb::ProductHelper
	include Itil::SchedulesHelper

	setup :activate_authlogic

	before(:each) do
		login_admin
	end

	before_all do
		@account.features.scheduler.create
		@agent.make_current
		sd_agent_role = Role.find_by(name: "IT Agent")
		@sd_agent = add_agent(@account, {
																	ticket_permission: 3,
																	role_ids: [sd_agent_role.id] })
	end

	let(:schedule) { create_itil_schedule }

	describe "#index" do

		it "should go to the Index page" do
			4.times { create_itil_schedule }
			get :index, format: 'html'
			expect(response).to be_successful
			@account.schedules.where({status: [Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:running],
				Itil::Schedule::STATUS_KEYS_BY_TOKEN[:on_hold]]}).each do |schedule|
				response.body.should =~ /#{schedule.name}/
			end
		end

		it "should not allow sd agents to view schedule tickets" do
			log_in(create_dummy_customer)
			get :index, format: :html
			expect(response).to redirect_to "/support/login"
		end

	end

	describe "#show" do

		it "should Show an Expense" do
			get :show, format: 'html', params: { id: schedule.id }
			response.should redirect_to '/ws/2/admin/schedules'
		end

	end

	describe "#new" do

		it "should go to the New page" do
			get :new, format: 'html'
			expect(response).to be_successful
			response.body.should =~ /Ticket Details/
			response.should render_template "itil/schedules/new"
		end

		it "should not allow sd agents to add new schedule" do
			log_in(create_dummy_customer)
			get :new, format: :html
			expect(response).to redirect_to "/support/login"
		end

	end

	describe "#create" do

		context "it should create a schedule"  do

			let(:name) { Faker::Lorem.characters(number: 30) }

				it "should Create a New Schedule - Repeat: Monthly, Ends: Never" do
					post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
								period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", months: %w(january june july august), schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends]}" },
								schedule_ends_on: '', max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
								email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
					created_schedule = Itil::Schedule.last
					expect(created_schedule.name).to eq(name)
					expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly])
					expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends])
				end

			it "should Create a New Schedule - Repeat: Monthly, Ends: Never New" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", months: %w(january june july august), schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends])
			end

			it "should Create a New Schedule - Repeat: Monthly, Ends: Never New with y day of x week" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", repeat_monthly_day:"2", repeat_monthly_week:"3", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends])
				expect(created_schedule.period.schedule_data[:repeat_monthly_day]).to eq("2")
				expect(created_schedule.period.schedule_data[:repeat_monthly_week]).to eq("3")
			end

			it "should Create a New Schedule - Repeat: Monthly, Ends: On New with y day of x week" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", repeat_monthly_day:"2", repeat_monthly_week:"3", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
																																											schedule_ends_on: "#{Random.rand(2.years).seconds.from_now.strftime("%d-%m-%Y")}", max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on])
				expect(created_schedule.period.schedule_data[:repeat_monthly_day]).to eq("2")
				expect(created_schedule.period.schedule_data[:repeat_monthly_week]).to eq("3")
				expect(created_schedule.period.schedule_data[:every]).to eq("1")
			end

			it "should Create a New Schedule - Repeat: Monthly, Ends: On New with every 0 " do
					post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
																																	 period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", months: %w(january june july august), schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
																																												schedule_ends_on: "#{Random.rand(2.years).seconds.from_now.strftime("%d-%m-%Y")}", max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
							email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
					created_schedule = Itil::Schedule.last
					expect(created_schedule.name).to eq(name)
					expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly])
					expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on])

			end

			it "should Create a New Schedule - Repeat: Monthly, Ends: after n occurences New with y day of x week" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", repeat_monthly_day:"2", repeat_monthly_week:"3", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '3' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences])
				expect(created_schedule.period.schedule_data[:repeat_monthly_day]).to eq("2")
				expect(created_schedule.period.schedule_data[:repeat_monthly_week]).to eq("3")
				expect(created_schedule.period.schedule_data[:every]).to eq("1")
				expect(created_schedule.max_no_of_occurrences).to eq(3)
			end

			it "should Create a New Schedule - Repeat: Monthly, Ends: after n occurences New with every 0" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
																																 period_attributes: { schedule_data: { start_date: "#{Time.zone.today.strftime("%d-%m-%Y")}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", months: %w(january june july august), schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '3' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences])
			end

				it "should Create a New Schedule - Repeat: Weekly, Ends: On" do
					post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly]}",
								period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", days: %w(monday wednesday), one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
								schedule_ends_on: "#{Random.rand(2.years).seconds.from_now.strftime("%d-%m-%Y")}", max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
   				email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
					created_schedule = Itil::Schedule.last
					expect(created_schedule.name).to eq(name)
					expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly])

				end

			it "should Create a New Schedule - Repeat: Weekly, Ends: On Flag Enabled" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", days: %w(monday wednesday), one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
																																											schedule_ends_on: "#{Random.rand(4.years).seconds.from_now.strftime("%d-%m-%Y")}", max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on])
				expect(created_schedule.period.schedule_data[:every]).to eq("1")
			end

			it "should Create a New Schedule - Repeat: Weekly, Ends: After Flag Enabled" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", days: %w(monday wednesday), one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '2' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences])
				expect(created_schedule.period.schedule_data[:every]).to eq("1")
				expect(created_schedule.max_no_of_occurrences).to eq(2)
			end

			it "should Create a New Schedule - Repeat: Weekly, Ends: Never Flag Enabled" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", days: %w(monday wednesday), one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends])
				expect(created_schedule.period.schedule_data[:every]).to eq("1")
			end

			it "should Create a New Schedule - Repeat: Daily, Ends: Never" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:daily]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", days:'', one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:daily])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends])
				expect(created_schedule.period.schedule_data[:every]).to eq("1")
			end

			it "should Create a New Schedule - Repeat: Daily, Ends: After" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:daily]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", days:'', one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '2' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:daily])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences])
				expect(created_schedule.period.schedule_data[:every]).to eq("1")
				expect(created_schedule.max_no_of_occurrences).to eq(2)
			end

			it "should Create a New Schedule - Repeat: Daily, Ends: On" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:daily]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", days:'', one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
																																											schedule_ends_on: "#{Random.rand(4.years).seconds.from_now.strftime("%d-%m-%Y")}", max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:daily])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on])
				expect(created_schedule.period.schedule_data[:every]).to eq("1")
			end

			it "should Create a New Schedule - Repeat: Yearly, Ends: Never" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:yearly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", days:'', one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:yearly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends])
			end

			it "should Create a New Schedule - Repeat: Yearly, Ends: After" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:yearly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", days:'', one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences]}" },
																																											schedule_ends_on: '', max_no_of_occurrences: '2' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:yearly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences])
				expect(created_schedule.max_no_of_occurrences).to eq(2)

			end

			it "should Create a New Schedule - Repeat: Yearly, Ends: On" do
				post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:yearly]}",
																																 period_attributes: { schedule_data: { start_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", days:'', one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", every:"1", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
																																											schedule_ends_on: "#{Random.rand(4.years).seconds.from_now.strftime("%d-%m-%Y")}", max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				created_schedule = Itil::Schedule.last
				expect(created_schedule.name).to eq(name)
				expect(created_schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:yearly])
				expect(created_schedule.period.schedule_data[:schedule_ends].to_i).to eq(Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on])
			end

				it "should Create a New Schedule - Repeat: Once" do
					post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule]}",
								period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", one_time_schedule_date:"#{Time.zone.today.strftime("%d-%m-%Y")}", hour: "#{rand(1..23)}", min: "#{rand(1..59)}", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
								schedule_ends_on: "", max_no_of_occurrences:"" }, handler_attributes: { handler_data: { helpdesk_ticket: {
								email: @account.user_emails.first.email, requester_id: "", subject: Faker::Lorem.sentence(word_count: 3), ticket_type: "Incident", source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: "", responder_id: "", department_id: "", cmdb_requests_attributes: { item_ids: "" } }, cc_emails: "" }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				end

				it "should Create a New Schedule for a Service Request - Ends: After" do
					create_multiselect_dropdown_field
					post :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
								period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", months: %w(january june july august), schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences]}" },
								schedule_ends_on: '', max_no_of_occurrences: "#{rand(1..10)}" }, handler_attributes: { handler_data: { helpdesk_ticket: {
								email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: "Service Request", source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				end

			after(:each) do
				@account.schedules.find_by(name: name).should be_an_instance_of Itil::Schedule
					msg = I18n.t("itil.schedule.created", name: schedule.name)
					flash[:notice].should =~/#{msg}/
				response.should redirect_to '/ws/2/admin/schedules'
			end
		end

		context 'it should not create a schedule' do

			let(:name) {  }

				it "should not create a schedule when name is blank" do
					put :create, format: 'html', params: { itil_schedule: { name: name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
								period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", months: %w(january june july august), schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences]}" },
								schedule_ends_on: '', max_no_of_occurrences: "#{rand(1..10)}" }, handler_attributes: { handler_data: { helpdesk_ticket: {
								email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: "Service Request", source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
				end

			after(:each) do
				response.should render_template "itil/schedules/new"
			end
		end

		context 'it should not allow to create new schedule' do
		end
	end

	describe "#edit" do

		it "should go to the Edit page" do
			get :edit, format: 'html', params: { id: schedule.id }
			expect(response).to be_successful
			response.should render_template "itil/schedules/edit"
			response.body.should =~ /Edit Schedule/
		end

  end

	describe "#clone" do

		it "should go to the clone page" do
			get :clone_rule, format: 'html', params: { id: schedule.id }
			expect(response).to be_successful
			response.should render_template "itil/schedules/edit"
			response.body.should =~ /Scheduler - Clone/
		end

	end

	describe "#update" do

		it "should Update a Schedule" do
			edited_name = Faker::Lorem.characters(number: 30)
			post :update, format: 'html', params: { id: schedule.id, itil_schedule: { name: edited_name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule]}",
						period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", one_time_schedule_date: "#{Time.zone.today.strftime("%d-%m-%Y")}", hour: "#{rand(1..23)}", min: "#{rand(1..59)}", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
						schedule_ends_on: "", max_no_of_occurrences: "" }, handler_attributes: {handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: "", subject: Faker::Lorem.sentence(word_count: 3), ticket_type: "Incident", source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: "", responder_id: "", department_id: "", cmdb_requests_attributes: { item_ids: "" } }, cc_emails: "" }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
			flash_msg = I18n.t("itil.schedule.updated", :name => "")
			flash[:notice].should =~/#{flash_msg}/
			response.should redirect_to '/ws/2/admin/schedules'
		end

		it "should Update a Schedule" do
 			edited_name = Faker::Lorem.characters(number: 30)

 			post :update, format: 'html', params: { id: schedule.id, itil_schedule: { name: edited_name, frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule]}",
 						period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", one_time_schedule_date: "#{Time.zone.today.strftime("%d-%m-%Y")}", hour: "#{rand(1..23)}", min: "#{rand(1..59)}", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
 						schedule_ends_on: "", max_no_of_occurrences: "" }, handler_attributes: { handler_data: { helpdesk_ticket: { custom_field: {today_date: "01/01/2020"},
 						email: @account.user_emails.first.email, requester_id: "", subject: Faker::Lorem.sentence(word_count: 3), ticket_type: "Incident", source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: "", responder_id: "", department_id: "", cmdb_requests_attributes: { item_ids: "" } }, cc_emails: "" }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
 			flash = I18n.t("itil.schedule.updated", :name => "")
 			session[:flash]["flashes"]["notice"].should =~/#{flash}/
 			response.should redirect_to '/ws/2/admin/schedules'
 		end

		it "should not Update a Schedule" do
			post :update, format: 'html', params: { id: schedule.id, itil_schedule: { name: "", frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule]}",
						period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", one_time_schedule_date: "#{Time.zone.today.strftime("%d-%m-%Y")}", hour: "#{rand(1..23)}", min: "#{rand(1..59)}", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" },
						schedule_ends_on: "", max_no_of_occurrences: "" }, handler_attributes: { handler_data: { helpdesk_ticket: {
						email: @account.user_emails.first.email, requester_id: "", subject: Faker::Lorem.sentence(word_count: 3), ticket_type: "Incident", source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: "", responder_id: "", department_id: "", cmdb_requests_attributes: { item_ids: "" } }, cc_emails: "" }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
			response.should render_template "itil/schedules/new"
		end

		it "should update the schedule frequency from monthly to one_time_schedule" do
			schedule = Itil::Schedule.create!( name: Faker::Lorem.characters(number: 30), frequency: Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly],
				period_attributes: { schedule_data: { on_date: rand(1..29), one_time_schedule_date: '', hour: rand(1..23), min: rand(1..59), months: %w(january june july august), schedule_ends: Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends] }, schedule_ends_on: '', max_no_of_occurrences: '' },
				handler_attributes: { handler_data: { helpdesk_ticket: { email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal], status: Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample, priority: Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample, group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  })

			expect(schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly])

			schedule.update!(
				frequency: Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule]
			)
			schedule.reload
			expect(schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule])
		end

		it "should update the schedule frequency from weekly to one_time_schedule" do
			schedule = Itil::Schedule.create!(name: Faker::Lorem.characters(number: 30), frequency: Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly],
																				period_attributes: { schedule_data: { on_date: rand(1..29), days: %w[monday wednesday], one_time_schedule_date: '', hour: rand(1..23), min: rand(1..59), schedule_ends: Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on] }, schedule_ends_on: '', max_no_of_occurrences: '' },
																				handler_attributes: { handler_data: { helpdesk_ticket: { email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal], status: Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample, priority: Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample, group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>" })

			expect(schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:weekly])

			schedule.update!(
				frequency: Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule]
			)
			schedule.reload
			expect(schedule.frequency).to eq(Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule])
		end

	end

	describe "#delete" do

		it "should delete a Schedule" do
			delete :destroy, params: { id: schedule.id }
			# Delete check can also be done this way - expect { schedule.reload }.to raise_error ActiveRecord::RecordNotFound
			@account.schedules.find_by(id: schedule.id).should be_nil
			flash_msg = I18n.t("itil.schedule.deleted", name: schedule.name)
			flash[:notice].should =~/#{flash_msg}/
			response.should redirect_to '/ws/2/admin/schedules'
		end

		it "should not delete a nil Schedule" do
			allow_any_instance_of(Itil::Schedule).to receive(:destroy).and_return(false)
			delete :destroy, params: { id: schedule.id }
			# Delete check can also be done this way - expect { schedule.reload }.to raise_error ActiveRecord::RecordNotFound
			@account.schedules.find_by(id: schedule.id).should_not be_nil
			expect(response).to be_successful
		end

	end

	describe "#update_status" do

		# it "should update the status of a Schedule from On Hold to Running" do
		# 	new_schedule = create_itil_schedule(Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold])
		# 	post :update_status, :id => new_schedule.id, :value => "true"
		# 	expect(response).to be_successful
		# 	new_schedule.reload.status.should == Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:running]
		# end

		it "should update the status of a Schedule from Running to On Hold" do
			new_schedule = create_itil_schedule(Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:running])
			post :update_status, params: { id: new_schedule.id, value: "false" }
			expect(response).to be_successful
			new_schedule.reload.status.should == Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
		end

	end

	describe "#ESM schedules cases" do

		it "should create schedules of current workspace" do

      it_ws = Workspace.primary_workspace
			allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
			allow_any_instance_of(Itil::SchedulesController).to receive(:esm_allowed?).and_return(true)
			post :create, format: 'html', params: { itil_schedule: { name: Faker::Lorem.characters(number: 30), frequency: "#{Itil::Schedule::FREQUENCY_KEYS_BY_TOKEN[:monthly]}",
							period_attributes: { schedule_data: { on_date: "#{rand(1..29)}", one_time_schedule_date: '', hour: "#{rand(1..23)}", min: "#{rand(1..59)}", months: %w(january june july august), schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:never_ends]}" },
							schedule_ends_on: '', max_no_of_occurrences: '' }, handler_attributes: { handler_data: { helpdesk_ticket: {
							email: @account.user_emails.first.email, requester_id: '', subject: Faker::Lorem.sentence(word_count: 3), ticket_type: 'Incident', source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: "#{Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample}", priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: '', responder_id: '', department_id: '', cmdb_requests_attributes: { item_ids: '' } }, cc_emails: '' }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>"  } } }
      Workspace.reset_current
			it_ws.destroy

		end

	end

	describe '#accessible_permit_keys' do
		it 'returns the correct permit keys' do
			keys = controller.send(:accessible_permit_keys)
			period_data_keys = keys.find { |element| element.is_a?(Hash) && element.key?(:period_attributes) }[:period_attributes]
			scheduled_data_keys = period_data_keys.find { |element| element.is_a?(Hash) && element.key?(:schedule_data) }[:schedule_data]
			handler_attr_keys = keys.find { |element| element.is_a?(Hash) && element.key?(:handler_attributes) }[:handler_attributes]
			handler_data_keys = handler_attr_keys.find { |element| element.is_a?(Hash) && element.key?(:handler_data) }[:handler_data]
			ticket_data_keys = handler_data_keys.find { |element| element.is_a?(Hash) && element.key?(:helpdesk_ticket) }[:helpdesk_ticket]

			expected_scheduler_keys = [
        :start_date,
        :repeat_monthly_week,
        :repeat_monthly_day,
        :every,
        :monthly_schedule_type
      ]
			expected_data_keys = %w(description due_by email_config_id fr_due_by group_id priority email phone requester_id
				name assets impacted_services associate_problem_id urgency impact category sub_category item_category responder_id
				source status subject type department_id tags cc_emails attachments custom_fields workspace_id planned_start_date_date
				planned_start_date_time planned_end_date_date planned_end_date_time planned_effort sync_wlm)

			expect(scheduled_data_keys).to include(*expected_scheduler_keys)
      expect(ticket_data_keys).to include(*expected_data_keys)
		end

		it 'should not return WLM attributes, when WLM disabled' do
			allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
			keys = controller.send(:accessible_permit_keys)
			handler_attr_keys = keys.find { |element| element.is_a?(Hash) && element.key?(:handler_attributes) }[:handler_attributes]
			handler_data_keys = handler_attr_keys.find { |element| element.is_a?(Hash) && element.key?(:handler_data) }[:handler_data]
			ticket_data_keys = handler_data_keys.find { |element| element.is_a?(Hash) && element.key?(:helpdesk_ticket) }[:helpdesk_ticket]
			wlm_keys = %w(planned_start_date_date planned_start_date_time planned_end_date_date planned_end_date_time planned_effort sync_wlm)

      expect(ticket_data_keys & wlm_keys).not_to match_array(wlm_keys)
		end
	end

	context 'WLM field values' do

		before(:each) do
			start_date = Time.current
			@formatted_date = start_date.strftime("%d-%m-%Y")
			@formatted_time = start_date.strftime("%I:%M%P")
			@ticket_data_hash = OpenStruct.new(planned_start_date_date: @formatted_date, planned_start_date_time: @formatted_time)
			@field = @account.ticket_fields.find_by(field_type: 'default_planned_start_date')
			@schedule = @account.schedules.first
		end

		it 'should return correct WLM field values' do
			result = default_ticket_field(@field, @ticket_data_hash, @schedule)
			expect(result.strftime("%d-%m-%Y")).to eq(@formatted_date)
			expect(result.strftime("%I:%M%P")).to eq(@formatted_time)
		end

		it 'should return nil if planned_start_date_date is nil' do
			@ticket_data_hash.planned_start_date_date = nil
			result = default_ticket_field(@field, @ticket_data_hash, @schedule)
			expect(result).to be_nil
		end

		it 'should return nil if planned_start_date_time is nil' do
			@ticket_data_hash.planned_start_date_time = nil
			result = default_ticket_field(@field, @ticket_data_hash, @schedule)
			expect(result.strftime("%d-%m-%Y")).to eq(@ticket_data_hash.planned_start_date_date)
			expect(result.strftime("%I:%M%P")).to eq('12:00am')
		end
	end

	describe '#validation' do
		context 'it should do validation for accessible assets before creating schedule' do
			before_all do
				@account = Account.fetch_by_id(@account.id)
				@account.make_current
				@current_agent_context = @agent
				@ci_role = create_role({ privilege_list: [:view_ci, :schedule_tickets] })
				@secondary_workspace = create_workspaces
				ws_info = {
					workspace_info: [
						{
							workspace_id: @secondary_workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: @ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]
						}
					]
				}

				@test_agent = add_test_esm_agent(@account, ws_info)

				@primary_ws_cmdb_item = create_config_item(ci_type_id: @account.ci_types.hardware, workspace_id: Workspace.primary_workspace.display_id)
				@secondary_ws_cmdb_item = create_config_item(ci_type_id: @account.ci_types.hardware, workspace_id: @secondary_workspace.display_id)
			end

			after(:all) do
				@current_agent_context.make_current
				RoleDeleteService.new({role_obj: @ci_role}).call
			end

			before(:each) do
				log_in(@test_agent)
			end

		end
	end

	describe '#parse_dates' do
		let(:params) do
			{
				itil_schedule: {
					period_attributes: {
						schedule_data: {
							one_time_schedule_date: '2025-02-25',
							start_date: '2025-01-25'
						},
						schedule_ends_on: '2025-03-25'
					},
					handler_attributes: {
						handler_data: {
							helpdesk_ticket: {
								custom_field: {
									some_date: '2025-04-25'
								}
							}
						}
					}
				}
			}
		end

		before do
			allow(controller).to receive(:params).and_return(ActionController::Parameters.new(params))
		end

		it 'parses date strings into default format' do
			controller.send(:parse_dates)
			period_dates = controller.params[:itil_schedule][:period_attributes]
			handler_dates = controller.params[:itil_schedule][:handler_attributes][:handler_data][:helpdesk_ticket][:custom_field]
			expect(period_dates[:schedule_data][:one_time_schedule_date]).to eq('2025-02-25')
			expect(period_dates[:schedule_ends_on]).to eq('2025-03-25')
			expect(period_dates[:schedule_data][:start_date]).to eq('2025-01-25')
			expect(handler_dates[:some_date]).to eq('2025-04-25')
		end
	end
end
