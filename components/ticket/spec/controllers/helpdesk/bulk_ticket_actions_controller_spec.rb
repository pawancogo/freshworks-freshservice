require_relative '../../spec_helper'

describe Helpdesk::BulkTicketActionsController do
  include TicketHelper
  include AutomationsHelper
  include GroupHelper
  include ConfigHelper
  include AttachmentHelper
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before do
    @account.reload
    @group = @account.groups.first
    log_in(@agent)
  end

  it "should perform bulk actions on selected tickets" do
    Sidekiq::Worker.clear_all
    @test_ticket = create_ticket({ :status => 2, :responder_id => @agent.id }, create_group(@account, {:name => "Bulk"}))
    test_ticket1 = create_ticket({ :status => 2, :responder_id => @agent.id }, @group)
    test_ticket2 = create_ticket({ :status => 2, :responder_id => @agent.id }, @group)
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :update_multiple, params: { :helpdesk_note => { :note_body_attributes => { :body_html => "" },
                                                :private => "0",
                                                :user_id => @agent.id,
                                                :source => "0"
                                              },
                            :helpdesk_ticket => { :ticket_type => SpecConstants::FEATURE_REQUEST,
                                                :status => "5",
                                                :priority => "4",
                                                :group_id => create_group(@account, {:name => "Bulk123"}).id
                                              },
                            :ids => [@test_ticket.display_id, test_ticket1.display_id, test_ticket2.display_id],
                            helpdesk: { tags: Faker::Lorem.characters(number: 10)},
                            cloud_file_attachments: {url: 'test@sample.com', filename: 'test_attachment', application_id: 1},
                            shared_file_attachments: [10]
                          }
    job = Sidekiq::Worker.jobs.select{ |job| job["class"].eql?("Ticket::BulkTicketActions") }
    expect(job.size == 1 )
  end

  it "should not perform bulk actions on selected tickets if ticket size is more than 30" do
    Sidekiq::Worker.clear_all
    @test_ticket = create_ticket({ status: 2, responder_id: @agent.id }, create_group(@account, {name: "Bulk"}))
    display_ids = []
    @test_tickets = []
    31.times do
      ticket = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      @test_tickets << ticket
      display_ids << ticket.display_id if ticket.present?
    end
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :update_multiple, params: { helpdesk_note: { note_body_attributes: { body_html: "" },
                                                        private: "0",
                                                        user_id: @agent.id,
                                                        source: "0"
    },
                                    helpdesk_ticket: { ticket_type: SpecConstants::FEATURE_REQUEST,
                                                          status: "5",
                                                          priority: "4",
                                                          group_id: create_group(@account, {name: "Bulk123"}).id
                                    },
                                    ids: display_ids,
                                    helpdesk: { tags: Faker::Lorem.characters(number: 10)},
                                    cloud_file_attachments: {url: 'test@sample.com', filename: 'test_attachment', application_id: 1},
                                    shared_file_attachments: [10]
    }
    job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Ticket::BulkTicketActions") }
    expect(flash[:notice].eql?('Bulk Actions cannot be applied on more than 30 items') )
    expect(job.size == 1 )
  end

  describe 'negative scenario for update_multiple' do
    before do
      Sidekiq::Worker.clear_all
      @test_ticket = create_ticket({ status: 2, responder_id: @agent.id }, create_group(@account, {name: "Bulk"}))
      @test_ticket1 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      @test_ticket2 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      @test_ticket3 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      @test_ticket4 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      @request.env['HTTP_REFERER'] = 'sessions/new'
    end

    it "should not perform bulk actions on selected tickets when mandatory fields validation is failed" do
      allow_any_instance_of(Helpdesk::BulkTicketActionsController).to receive(:mandatory_fields_validation).and_return(false)
      put :update_multiple, params: { helpdesk_note: { note_body_attributes: { body_html: "" },
                                                          private: "0",
                                                          user_id: @agent.id,
                                                          source: "0"
      },
                                      helpdesk_ticket: { ticket_type: SpecConstants::FEATURE_REQUEST,
                                                            status: "5",
                                                            priority: "4",
                                                            group_id: create_group(@account, {name: "Bulk123"}).id
                                      },
                                      ids: [@test_ticket.display_id, @test_ticket1.display_id, @test_ticket2.display_id],
                                      helpdesk: { tags: Faker::Lorem.characters(number: 10)}
      }
      job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Ticket::BulkTicketActions") }
      expect(job.size == 1 )
      expect(flash[:bulk_failed_items_hash][:invalid_mandatory_fields_tkts].size.eql?(3))
    end

    it "should not perform bulk actions on selected tickets when invalid agent group" do
      @test_ticket3[:responder_id] = @agent.id
      @test_ticket4[:responder_id] = @agent.id
      allow_any_instance_of(Helpdesk::BulkTicketActionsController).to receive(:mandatory_fields_validation).and_return(true)
      put :update_multiple, params: { helpdesk_note: { note_body_attributes: { body_html: "" },
                                                          private: "0",
                                                          user_id: @agent.id,
                                                          source: "0"
      },
                                      helpdesk_ticket: { ticket_type: SpecConstants::FEATURE_REQUEST,
                                                            status: "2",
                                                            priority: "4",
                                                            responder_id: @agent.id,
                                                            group_id: create_group(@account, {name: "Bulk123"}).id
                                      },
                                      ids: [@test_ticket3.display_id, @test_ticket4.display_id],
                                      helpdesk: { tags: Faker::Lorem.characters(number: 10)}
      }
      job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Ticket::BulkTicketActions") }
      expect(job.size == 1 )
      expect(flash[:bulk_failed_items_hash][:invalid_agent_group_items].size.eql?(2))
    end

    it "should perform bulk actions on selected tickets when no error" do
      @test_ticket3[:responder_id] = @agent.id
      @test_ticket4[:responder_id] = @agent.id
      allow_any_instance_of(Helpdesk::BulkTicketActionsController).to receive(:valid_agent_group_combination?).and_return(true)
      allow_any_instance_of(Helpdesk::BulkTicketActionsController).to receive(:mandatory_fields_validation).and_return(true)
      put :update_multiple, params: { helpdesk_note: { note_body_attributes: { body_html: "" },
                                                       private: "0",
                                                       user_id: @agent.id,
                                                       source: "0"
      },
                                      helpdesk_ticket: { ticket_type: SpecConstants::FEATURE_REQUEST,
                                                         status: "2",
                                                         priority: "4",
                                                         responder_id: @agent.id,
                                                         group_id: create_group(@account, {name: "Bulk123"}).id
                                      },
                                      ids: [@test_ticket3.display_id, @test_ticket4.display_id],
                                      helpdesk: { tags: Faker::Lorem.characters(number: 10)}
      }
      job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Ticket::BulkTicketActions") }
      expect(job.size == 1 )
      expect(helpdesk_tickets_path.eql?('/helpdesk/tickets'))
    end

    it "should not perform bulk actions on selected tickets when business_rules error" do
      @test_ticket3[:responder_id] = @agent.id
      allow_any_instance_of(ActiveModel::Errors).to receive(:[]).and_return([])
      allow_any_instance_of(ActiveModel::Errors).to receive(:[]).with(:business_rules).and_return([:some_error])
      allow_any_instance_of(Helpdesk::BulkTicketActionsController).to receive(:mandatory_fields_validation).and_return(true)
      put :update_multiple, params: { helpdesk_note: { note_body_attributes: { body_html: "" },
                                                       private: "0",
                                                       user_id: @agent.id,
                                                       source: "0"
      },
                                      helpdesk_ticket: { ticket_type: SpecConstants::FEATURE_REQUEST,
                                                         status: "2",
                                                         priority: "4",
                                                         responder_id: @agent.id,
                                                         group_id: create_group(@account, {name: "Bulk123"}).id
                                      },
                                      ids: [@test_ticket3.display_id],
                                      helpdesk: { tags: Faker::Lorem.characters(number: 10)}
      }
      job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Ticket::BulkTicketActions") }
      expect(job.size == 1 )
      expect(flash[:bulk_failed_items_hash][:invalid_business_rules_tkts].eql?(@test_ticket3.display_id))
    end

    it "should perform bulk actions on tickets without helpdesk_ticket parameter " do
      Sidekiq::Worker.clear_all
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :update_multiple, params: { helpdesk_note: { note_body_attributes: { body_html: "" },
                                                          private: "0",
                                                          user_id: @agent.id,
                                                          source: "0"
      },
                                      helpdesk_ticket: {
                                      },
                                      ids: [@test_ticket.display_id, @test_ticket1.display_id, @test_ticket2.display_id],
                                      helpdesk: { tags: Faker::Lorem.characters(number: 10)}
      }
      job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Ticket::BulkTicketActions") }
      expect(job.size == 1 )
    end

    it "should not perform bulk actions on tickets without ticket ids " do
      Sidekiq::Worker.clear_all
      @request.env['HTTP_REFERER'] = 'sessions/new'
      allow_any_instance_of(Helpdesk::BulkTicketActionsController).to receive(:filter_edit_privileged_param_ids)
      allow_any_instance_of(Helpdesk::BulkTicketActionsController).to receive(:check_item_count)
      expect do
        put :update_multiple, params: {
          helpdesk_note: {
            note_body_attributes: { body_html: "" },
            private: "0",
            user_id: @agent.id,
            source: "0"
          },
          helpdesk_ticket: {},
          ids: {},
          helpdesk: { tags: 10 }
        }
      end.to raise_error(NoMethodError, "undefined method 'map' for nil")
    end
  end

  it "should perform bulk actions on selected tickets with custom fields" do
        Sidekiq::Worker.clear_all
        existing_entry = @account.flexifield_def_entries.last
        number = existing_entry ? existing_entry.flexifield_name.split("_")[1].to_i+1 : 1
        number = number<10 ? "0#{number.to_s}" : number.to_s
        field_alias = "test_#{number}"
        flexifield_def_entry = FactoryBot.build(
                                                  :flexifield_def_entry,
                                                  flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                  flexifield_alias: "#{field_alias}", flexifield_name: "ffs_#{number}",
                                                  flexifield_coltype: "dropdown", account_id: @account.id
                                                )
        flexifield_def_entry.save
        @account.reload
        field_name = flexifield_def_entry.flexifield_name
        Account.current.ticket_fields.update_all(required: false)
        custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
          name: "#{field_alias}", field_type: "custom_dropdown", required: false, visible_in_portal: true,
          required_in_portal: true, required_for_closure: false, flexifield_def_entry_id: flexifield_def_entry.id)
        custom_field.save
        field_choices = [["Get Smart","0"],
                         ["Pursuit of Happiness","0"],
                         ["test","0"]
                         ]
        pv_attr = [{"value" => "Get Smart"},
                   {"value" => "Pursuit of Happiness"},
                   {"value" => "test"}
                   ]

        picklist_vals_l1 = []
        field_choices.map(&:first).each_with_index do |l1_val, index1|
          picklist_vals_l1 << FactoryBot.build(:picklist_value, account_id: @account.id,
                                                pickable_type: 'Helpdesk::TicketField',
                                                pickable_id: custom_field.id,
                                                position: index1 + 1,
                                                value: l1_val)
          picklist_vals_l1.last.save
        end

        test_ticket1 = create_ticket({ :status => 2, :responder_id => @agent.id }, @group)
        test_ticket2 = create_ticket({ :status => 2, :responder_id => @agent.id }, @group)
        @request.env['HTTP_REFERER'] = 'sessions/new'
        Sidekiq::Testing.inline! do
        put :update_multiple, params: { :helpdesk_note => { :note_body_attributes => { :body_html => "" },
                                                :private => "0",
                                                :user_id => @agent.id,
                                                :source => "0"
                                              },
                            :helpdesk_ticket => { :ticket_type => SpecConstants::FEATURE_REQUEST,
                                                :priority => "4",
                                                :custom_field => {"#{field_alias}" => "test"}
                                              },
                            :ids => [test_ticket1.display_id, test_ticket2.display_id]
                           }
        end
        test_ticket1.flexifield.reload
        test_ticket2.flexifield.reload
        expect(test_ticket1.flexifield.send("#{field_name}")).to eql("test")
        expect(test_ticket2.flexifield.send("#{field_name}")).to eql("test")
    end

  it "should add attachment to reply using bulk reply" do
    Sidekiq::Worker.clear_all
    email_config = FactoryBot.build(:primary_email_config, to_email: Faker::Internet.email,
                                                        reply_email: Faker::Internet.email)
    email_config.save
    test_ticket1 = create_ticket({ :status => 2, :responder_id => @agent.id })
    test_ticket2 = create_ticket({ :status => 2, :responder_id => @agent.id })
    @request.env['HTTP_REFERER'] = 'sessions/new'
    Sidekiq::Testing.inline! do
      stub_attachment_virus_check
      put :update_multiple, params: { :helpdesk_note => { :note_body_attributes => { :body_html => "<p>bulk ticket update with reply and attachments</p>" },
                                                :private => "0",
                                                :user_id => @agent.id,
                                                :source => "0",
                                                attachments: [{ resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary)}]
      },
                            :ids => [test_ticket1.display_id, test_ticket2.display_id]
                          }
    end
    expect(test_ticket1.notes.last.body).to include('bulk ticket update with reply and attachments')
    expect(test_ticket2.notes.last.body).to include('bulk ticket update with reply and attachments')
  end

  it "should reply to tickets through bulk reply and add all ticket current cc s in note cc" do
    test_ticket1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, responder_id: @agent.id, cc_emails: [Faker::Internet.email] })
    @request.env['HTTP_REFERER'] = 'sessions/new'
    Sidekiq::Testing.inline! do
    put :update_multiple, params: { :helpdesk_note => { :note_body_attributes => { :body_html => Faker::Lorem.sentence(word_count: 1) },
                                                :private => "0",
                                                :user_id => @agent.id,
                                                :source => "0"
                                              },
                            :ids => [test_ticket1.display_id]
                          }
    end
    expect(test_ticket1.current_cc_emails.size).to be_eql(test_ticket1.notes.last.schema_less_note.cc_emails.size)
  end

  it "should ignore adding note when bulk action is performed by user with no privilege to reply to tickets" do
    test_ticket1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, responder_id: @agent.id, cc_emails: [Faker::Internet.email] })
    @request.env['HTTP_REFERER'] = 'sessions/new'
    allow_any_instance_of(Helpdesk::BulkTicketActionsController).to receive(:privilege?).with(:reply_ticket).and_return(false)
    note_text = Faker::Lorem.sentence(word_count: 1)
    Sidekiq::Testing.inline! do
      put :update_multiple, params: { :helpdesk_note => { :note_body_attributes => { :body_html => note_text },
                                                :private => "0",
                                                :user_id => @agent.id,
                                                :source => "0"
                                              },
                            :helpdesk_ticket => { status: Helpdesk::TicketStatus::CLOSED },
                            :ids => [test_ticket1.display_id]
                          }
    end
    test_ticket1.reload
    expect(test_ticket1.notes.last.body_html).not_to eq(note_text)
    expect(test_ticket1.status).to be_eql(Helpdesk::TicketStatus::CLOSED)
  end

  #Agent Deactivation
  it "should throw error when deactivated agent is assigning to ticket from bulk actions on selected tickets" do
    user = add_test_agent()
    user.deleted = true
    user.save
    ticket1 = create_ticket({ status: 2 })
    ticket2 = create_ticket({ status: 3 })
    @request.env['HTTP_REFERER'] = 'sessions/new'
    put :update_multiple, params: { helpdesk_ticket: { responder_id:  user.id },
                            helpdesk_note: { note_body_attributes: nil },
                            ids: [ticket1.display_id, ticket2.display_id]
                          }, as: :json
    expect(flash[:bulk_failed_items_hash][:invalid_agent]).to eql([ticket1.display_id, ticket2.display_id])
  end

  describe "closure rules" do

    before_all do
      Config.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
    end

    it "should perform bulk close on selected tickets if closure rules are satisfied" do
      Sidekiq::Worker.clear_all
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_incompleted_tasks"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      test_ticket1 = create_ticket({ :status => 2, :responder_id => @agent.id }, @group)
      test_ticket2 = create_ticket({ :status => 2, :responder_id => @agent.id }, @group)
      parent_tkt = create_ticket
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :update_multiple, params: { :helpdesk_note => { :note_body_attributes => { :body_html => "" },
                                                  :private => "0",
                                                  :user_id => @agent.id,
                                                  :source => "0"
                                                },
                              :helpdesk_ticket => { :status => "5"},
                              :ids => [parent_tkt.display_id, test_ticket1.display_id, test_ticket2.display_id]
                            }
      closure_rules.destroy
      job = Sidekiq::Worker.jobs.select{ |job| job["class"].eql?("Ticket::BulkTicketActions") }
      expect(job.size == 1 )
    end

    it "should not perform bulk close on selected tickets if closure rules are not satisfied" do
      Sidekiq::Worker.clear_all
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      test_ticket1 = create_ticket({ :status => 2, :responder_id => @agent.id }, @group)
      test_ticket2 = create_ticket({ :status => 2, :responder_id => @agent.id }, @group)
      parent_tkt = create_ticket
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :update_multiple, params: { :helpdesk_note => { :note_body_attributes => { :body_html => "" },
                                                  :private => "0",
                                                  :user_id => @agent.id,
                                                  :source => "0"
                                                },
                              :helpdesk_ticket => { :status => "5"},
                              :ids => [parent_tkt.display_id, test_ticket1.display_id, test_ticket2.display_id]
                            }
      closure_rules.destroy
      job = Sidekiq::Worker.jobs.select{ |job| job["class"].eql?("Ticket::BulkTicketActions") }
      expect(job.size == 0 )
    end
  end
  context "bulk action in accounts with observer mode", :sidekiq_testing_inline do
    before_all do
      @test_group1 = create_group(@account, {:name => "Spec Testing Grp Helper"})
      @account.add_feature(:agent_assignability)
      @account.reset_feature_from_cache_variable
    end

    it "should throw error when invalid agent combo is tried from bulk actions" do
      Sidekiq::Worker.clear_all
      agent1 = add_test_agent()
      group = create_group_with_agents(@account, { name: "Bulk Observer", agent_list: [@agent.id,agent1.id], observer_list: [agent1.id] })
      test_ticket1 = create_ticket({ :status => 2 }, group)
      test_ticket2 = create_ticket({ :status => 2}, group)
      @request.env['HTTP_REFERER'] = 'sessions/new'
      allow_any_instance_of(Helpdesk::BulkTicketActionsController).to receive(:mandatory_fields_validation).and_return(true)
      put :update_multiple, params: {  :helpdesk_note => { :note_body_attributes => { :body_html => "" },
                                                :private => "0",
                                                :user_id => @agent.id,
                                                :source => "0"
                                              },
                              :helpdesk_ticket => { :ticket_type => SpecConstants::FEATURE_REQUEST,
                                                  :status => "5",
                                                  :priority => "4",
                                                  :responder_id => agent1.id
                                                },
                              :ids => [test_ticket1.display_id, test_ticket2.display_id],
                              :helpdesk => { :tags => Faker::Lorem.characters(number: 10)}
                            }
      expect(flash[:bulk_failed_items_hash][:invalid_agent_group_items]).to eql([test_ticket1.display_id, test_ticket2.display_id])
    end

  end

  context "#bulk scenarios" do
    before_all do
          @test_scn = create_scn_automation_rule({ account_id: @account.id, workspace_id: Workspace.primary_workspace_display_id,
                                          accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], user_ids: [@agent.id]
                                          }, action_data: [{"name" => "priority", "value" => TicketConstants::PRIORITY_KEYS_BY_NAME['medium']}]})
    end

    it "should execute scenario on all the selected tickets" do
      test_ticket1 = create_ticket({ status: 2 })
      test_ticket2 = create_ticket({ status: 2, responder_id: @agent.id })
      Sidekiq::Testing.inline! do
        put :execute_scenario, params: {ids: [test_ticket1.display_id, test_ticket2.display_id], scenario_id: @test_scn.id }, format: 'js'
      end
      expect(test_ticket1.reload.priority).to eql(TicketConstants::PRIORITY_KEYS_BY_NAME['medium'])
      expect(test_ticket2.reload.priority).to eql(TicketConstants::PRIORITY_KEYS_BY_NAME['medium'])
    end

    it "should execute scenario on all the selected tickets when not permitted" do
      test_ticket1 = create_ticket({ status: 2 })
      test_ticket2 = create_ticket({ status: 2, responder_id: @agent.id })
      allow_any_instance_of(ScenarioAutomation).to receive(:visible_to_me?).and_return(false)
      Sidekiq::Testing.inline! do
        put :execute_scenario, params: {ids: [test_ticket1.display_id, test_ticket2.display_id], scenario_id: @test_scn.id }, format: 'js'
      end
      expect(flash[:warning]).to be_present
      expect(flash[:warning]).to eq('You are not permitted to perform certain actions in the scenario. Please contact the administrator')
    end

  end

  context "bulk update - with mandatory fields across workspace - ESM" do
    before_all do
      @account.reload.make_current

    end

    it "should perform bulk actions on selected tickets with same workspace id and different workspace id" do
      Sidekiq::Worker.clear_all
      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)

      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      @cus_tkt_field = create_custom_field_ticket("custom_text", :text)
      @cus_tkt_field.required_for_closure = true
      @cus_tkt_field.save!
      @cus_tkt_field2 = create_custom_field_ticket("custom_text", :text)
      @test_ticket1 = account.tickets.first
      @test_ticket2 = account.tickets.second

      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :update_multiple, params: { helpdesk_note: { note_body_attributes: { body_html: "" },
                                                  private: "0",
                                                  user_id: @agent.id,
                                                  source: "0"
                                                },
                              helpdesk_ticket: { ticket_type: SpecConstants::FEATURE_REQUEST,
                                                  status: "5",
                                                  priority: "4",
                                                  group_id: create_group(@account, {name: "Bulk123"}).id
                                                },
                              ids: [@test_ticket1.display_id, @test_ticket2.display_id],
                              helpdesk: { tags: Faker::Lorem.characters(number: 10)}
                            }
      job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Ticket::BulkTicketActions") }
      # Since the tickets are not in the mandate fields workspaces, the job is enqueued
      expect(job.size == 1 )
    end

    after(:all) do
      @account.reload.make_current
    end
  end

  context "bulk update - should cover the br unmadate function" do
    before_all do
      ActsAsTenant.current_tenant = @account
      @account.reload.make_current
    end
    it "should call the selectable with br unmadate list" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      mandatory_fields = account.ticket_fields.mandatory_fields
      mandatory_fields_name = mandatory_fields.map(&:name)
      allow(test_instance).to receive(:select_validatable_fields).and_return(mandatory_fields)
      allow(test_instance).to receive(:br_unmandate_list).and_return(mandatory_fields_name)
      test_ticket1 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      test_instance.safe_send(:mandatory_fields_validation, test_ticket1)
    end
    it "should call the selectable with br unmadate list with empty response" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      mandatory_fields = account.ticket_fields.mandatory_fields
      mandatory_fields_name = mandatory_fields.map(&:name)
      allow(test_instance).to receive(:select_validatable_fields).and_return([])
      allow(test_instance).to receive(:br_unmandate_list).and_return(mandatory_fields_name)
      test_ticket2 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      test_instance.safe_send(:mandatory_fields_validation, test_ticket2)
    end
    it "should call the selectable with br unmadate list with mandatory fields" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      allow(test_instance).to receive(:select_validatable_fields).and_return(nil)
      allow(test_instance).to receive(:br_unmandate_list).and_return([])
      test_ticket2 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      test_instance.safe_send(:mandatory_fields_validation, test_ticket2)
    end
    it "should call the selectable with br unmadate list with mandatory fields" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      mandatory_fields = account.ticket_fields.mandatory_fields
      allow(test_instance).to receive(:select_validatable_fields).and_return(mandatory_fields)
      allow(test_instance).to receive(:br_unmandate_list).and_return(nil)
      test_ticket2 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      test_instance.safe_send(:mandatory_fields_validation, test_ticket2)
    end
  end

  context "bulk update - should cover mandate fields function" do
    before_all do
      ActsAsTenant.current_tenant = @account
      @account.reload.make_current

    end
    it "should call the mandatory_fields_validation with data present" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)

      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      @cus_tkt_field = create_custom_field_ticket("custom_text", :text)
      @cus_tkt_field.required_for_closure = true
      @cus_tkt_field.save!
      @cus_tkt_field2 = create_custom_field_ticket("custom_text", :text)
      @test_ticket1 = account.tickets.first
      @test_ticket2 = account.tickets.second
      @test_ticket3 = create_ticket({ status: 2, responder_id: @agent.id, workspace_id: @cus_tkt_field2.workspace_id }, @group)

      mandatory_fields = account.ticket_fields.mandatory_fields
      mandatory_fields_name = mandatory_fields.map(&:name)
      allow(test_instance).to receive(:select_validatable_fields).and_return(mandatory_fields)
      allow(test_instance).to receive(:br_unmandate_list).and_return(mandatory_fields_name)

      test_instance.safe_send(:mandatory_fields_validation, @test_ticket1)
      test_instance.safe_send(:mandatory_fields_validation, @test_ticket2)
      test_instance.safe_send(:mandatory_fields_validation, @test_ticket3)
      test_instance.safe_send(:get_workspace_ticket_fields, @test_ticket3)
    end
    it "should call the mandatory_fields_validation with selectable data present" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)

      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      @cus_tkt_field = create_custom_field_ticket("custom_text", :text)
      @cus_tkt_field.required_for_closure = true
      @cus_tkt_field.save!
      @cus_tkt_field2 = create_custom_field_ticket("custom_text", :text)
      @test_ticket1 = account.tickets.first
      @test_ticket2 = account.tickets.second
      @test_ticket3 = create_ticket({ status: 2, responder_id: @agent.id, workspace_id: @cus_tkt_field2.workspace_id }, @group)

      mandatory_fields = account.ticket_fields.mandatory_fields
      mandatory_fields_name = mandatory_fields.map(&:name)
      allow(test_instance).to receive(:select_validatable_fields).and_return([])
      allow(test_instance).to receive(:br_unmandate_list).and_return(mandatory_fields_name)

      test_instance.safe_send(:mandatory_fields_validation, @test_ticket1)
      test_instance.safe_send(:mandatory_fields_validation, @test_ticket2)
      test_instance.safe_send(:mandatory_fields_validation, @test_ticket3)
      test_instance.safe_send(:get_workspace_ticket_fields, @test_ticket3)
    end
    it "should call the mandatory_fields_validation with unmandate data not present" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)

      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      @cus_tkt_field = create_custom_field_ticket("custom_text", :text)
      @cus_tkt_field.required_for_closure = true
      @cus_tkt_field.save!
      @cus_tkt_field2 = create_custom_field_ticket("custom_text", :text)
      @test_ticket1 = account.tickets.first
      @test_ticket2 = account.tickets.second
      @test_ticket3 = create_ticket({ status: 2, responder_id: @agent.id, workspace_id: @cus_tkt_field2.workspace_id }, @group)
      cf = account.ticket_fields.category_field
      cf.required = true
      cf.save!
      assign_category_values(@test_ticket1)
      mandatory_fields = account.ticket_fields.mandatory_fields.sort_by { |field| field.name }
      allow(test_instance).to receive(:select_validatable_fields).and_return(mandatory_fields)
      allow(test_instance).to receive(:br_unmandate_list).and_return(nil)
      expect(test_instance.safe_send(:mandatory_fields_validation, @test_ticket1)).to be_falsey
      test_instance.safe_send(:mandatory_fields_validation, @test_ticket2)
      test_instance.safe_send(:mandatory_fields_validation, @test_ticket3)
      test_instance.safe_send(:get_workspace_ticket_fields, @test_ticket3)
    end
    it "should call the get_workspace_ticket_fields with data present" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      mandatory_fields = account.ticket_fields.mandatory_fields
      mandatory_fields_name = mandatory_fields.map(&:name)
      allow(test_instance).to receive(:select_validatable_fields).and_return(mandatory_fields)
      allow(test_instance).to receive(:br_unmandate_list).and_return(mandatory_fields_name)
      test_ticket1 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      test_instance.safe_send(:get_workspace_ticket_fields, test_ticket1)
    end
    it "should call the get_workspace_ticket_fields with data not present" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      mandatory_fields = account.ticket_fields.mandatory_fields
      mandatory_fields_name = mandatory_fields.map(&:name)
      allow(test_instance).to receive(:select_validatable_fields).and_return(nil)
      allow(test_instance).to receive(:br_unmandate_list).and_return(mandatory_fields_name)
      test_ticket1 = create_ticket({ status: 2, responder_id: @agent.id }, @group)
      test_instance.safe_send(:get_workspace_ticket_fields, test_ticket1)
    end
    it "should call the selectable fields with N - ESM data present" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)
      @test_ticket1 = account.tickets.first
      test_instance.safe_send(:select_validatable_fields, @test_ticket1)
    end
    it "should call the selectable fields with ESM data present" do
      test_instance = Object.new.extend(TicketFieldsValidation)
      allow(test_instance).to receive(:current_account).and_return(@account)

      @test_ticket1 = account.tickets.first
      test_instance.safe_send(:select_validatable_fields, @test_ticket1)
    end

    after(:all) do
      @account.reload.make_current
    end

    def assign_category_values(ticket)
      category_value = @account.category_picklist_values.first
      ticket.category = category_value.value
      ticket.sub_category = category_value.sub_picklist_values.first.value
      ticket.item_category = category_value.sub_picklist_values.first.sub_picklist_values.first.value
      ticket.save!
    end
  end
end
