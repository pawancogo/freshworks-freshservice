require_relative '../../spec_helper'

RSpec.describe Helpdesk::MergeTicketsController do
  include TicketHelper
  include GroupHelper
  include AttachmentHelper
  include RolesHelper
  include Ticket::RequestedItemsTestHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before do
    @account.reload
    test_role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets) })
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
      ]
    }
    @agent = add_test_esm_agent(@account, ws_info)
    log_in(@agent)
    @group = create_group(@account, {:name => "Merge"})
    @target_ticket = create_ticket({ status: 2, workspace_id: Workspace.primary_workspace.display_id }, @group)
    @account.features.attachments_from_cdn&.destroy
    @source_ticket1 = create_ticket({ status: 2, workspace_id: Workspace.primary_workspace.display_id }, @group)
    @source_ticket2 = create_ticket({ status: 2, workspace_id: Workspace.primary_workspace.display_id }, @group)
    allow_any_instance_of(Helpdesk::MergeTicketsController).to receive(:allowed_to_access?).and_return(true)
  end

  it "should bulk_merge all tickets" do
    post :bulk_merge, params: { :source_tickets => ["#{@target_ticket.display_id}","#{@source_ticket1.display_id}", "#{@source_ticket2.display_id}"],
                        :redirect_back => "true"
    }
    response.body.should =~ /(Conversations from the merged tickets will be added to the primary ticket)/
    response.body.should =~ /#{@target_ticket.subject}/
    response.body.should =~ /#{@source_ticket1.subject}/
    response.body.should =~ /#{@source_ticket1.display_id}/
    response.body.should =~ /#{@source_ticket2.display_id}/
  end

  it "should merge all tickets" do
    post :merge, params: { :target => { :ticket_id => @target_ticket.display_id },
                   :source_tickets => ["#{@source_ticket1.display_id}", "#{@source_ticket2.display_id}"] }, :format => 'js'
    expect(response).to be_successful
    response.body.should =~ /Confirm and merge/
    response.body.should =~ /#{@target_ticket.display_id}/
    response.body.should =~ /#{@source_ticket1.subject}/
    response.body.should =~ /#{@source_ticket1.display_id}/
    response.body.should =~ /#{@source_ticket2.subject}/
  end

  it "should merge tickets with public notes" do
    Sidekiq::Testing.inline! do
    post :complete_merge, params: { :target => { :ticket_id => @target_ticket.display_id,
                                          :note => "Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.",
                                          :is_private => "false"
                                          },
                            :source_tickets => ["#{@source_ticket1.display_id}", "#{@source_ticket2.display_id}"],
                            :source => { :note => "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
                                         :is_private => "false"
                                        },
                            :redirect_back => "true"
                          }
    end
    merged_tickets = @account.tickets.find([@target_ticket.id, @source_ticket1.id, @source_ticket2.id])
    last_target_note = merged_tickets[0].notes.last
    last_target_note.full_text.should be_eql("Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.")
    last_target_note.private.should be false
    merged_tickets[1].status.should be_eql(5)
    last_source1_note = merged_tickets[1].notes.last
    last_source1_note.full_text.should be_eql("This ticket is closed and merged into ticket #{@target_ticket.display_id}")
    last_source1_note.private.should be false
    merged_tickets[2].status.should be_eql(5)
    last_source2_note = merged_tickets[2].notes.last
    last_source2_note.full_text.should be_eql("This ticket is closed and merged into ticket #{@target_ticket.display_id}")
    last_source2_note.private.should be false
  end

  it "should merge tickets with public notes and redirected to helpdesk ticket path" do
    Sidekiq::Testing.inline! do
    post :complete_merge, params: { target: { ticket_id: @target_ticket.display_id,
                                          note: "Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.",
                                          is_private: "false"
                                          },
                            source_tickets: ["#{@source_ticket1.display_id}", "#{@source_ticket2.display_id}"],
                            source: { note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
                                         is_private: "false"
                                        },
                            redirect_back: "false"
                          }
    end
    response.body.should =~ %r{\/helpdesk\/tickets\/#{@target_ticket.display_id}}
    merged_tickets = @account.tickets.find([@target_ticket.id, @source_ticket1.id, @source_ticket2.id])
    last_target_note = merged_tickets[0].notes.last
    last_target_note.full_text.should be_eql("Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.")
    last_target_note.private.should be false
    merged_tickets[1].status.should be_eql(5)
    last_source1_note = merged_tickets[1].notes.last
    last_source1_note.full_text.should be_eql("This ticket is closed and merged into ticket #{@target_ticket.display_id}")
    last_source1_note.private.should be false
    merged_tickets[2].status.should be_eql(5)
    last_source2_note = merged_tickets[2].notes.last
    last_source2_note.full_text.should be_eql("This ticket is closed and merged into ticket #{@target_ticket.display_id}")
    last_source2_note.private.should be false
  end

  it "should merge tickets with public notes for the source tickets" do
    Sidekiq::Testing.inline! do
    post :complete_merge, params: { :target => { :ticket_id => @target_ticket.display_id,
                                          :note => "Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.",
                                          :is_private => "true"
                                          },
                            :source_tickets => ["#{@source_ticket1.display_id}", "#{@source_ticket2.display_id}"],
                            :source => { :note => "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
                                         :is_private => "false"
                                        },
                            :redirect_back => "true"
                          }
    end
    merged_tickets = @account.tickets.find([@target_ticket.id, @source_ticket1.id, @source_ticket2.id])
    last_target_note = merged_tickets[0].notes.last
    last_target_note.full_text.should be_eql("Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.")
    last_target_note.private.should be true
    merged_tickets[1].status.should be_eql(5)
    last_source1_note = merged_tickets[1].notes.last
    last_source1_note.full_text.should be_eql("This ticket is closed and merged into ticket #{@target_ticket.display_id}")
    last_source1_note.private.should be false
    merged_tickets[2].status.should be_eql(5)
    last_source2_note = merged_tickets[2].notes.last
    last_source2_note.full_text.should be_eql("This ticket is closed and merged into ticket #{@target_ticket.display_id}")
    last_source2_note.private.should be false
  end

  it 'does not enqueue survey matcher during ticket merge' do
    allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
    allow(SidekiqWorker).to receive(:enqueue).and_call_original

    target_ticket = create_ticket({ status: 2 }, @group)
    source_ticket2 = create_ticket({ status: 2 }, @group)

    Sidekiq::Testing.inline! do
      post :complete_merge,
           params: {
             target: {
               ticket_id: target_ticket.display_id,
               note: "Tickets with ids #{@source_ticket1.display_id} and #{source_ticket2.display_id} " \
                     'are merged into this ticket.',
               is_private: 'false'
             },
             source_tickets: [@source_ticket1.display_id.to_s, source_ticket2.display_id.to_s],
             source: {
               note: "This ticket is closed and merged into ticket #{target_ticket.display_id}",
               is_private: 'false'
             },
             redirect_back: 'true'
           }
    end

    target_ticket.reload
    expect(SidekiqWorker).not_to receive(:enqueue).with(Csat::SurveyMatchWorker, anything)
  end

  it "should merge tickets with header_info" do
    ids = ["newreply@gamil.com","replynote@gamil.com"]
    @target_ticket.header_info = {:message_ids => [ids[0]]}
    @target_ticket.save(:validate => false)
    @source_ticket2.header_info = {:message_ids => [ids[1]]}
    @source_ticket2.save(:validate => false)

    # Before merge
    @target_ticket.schema_less_ticket.text_tc01[:message_ids].should_not include(ids[1])
    
    Sidekiq::Testing.inline! do
    post :complete_merge, params: { :target => { :ticket_id => @target_ticket.display_id,
                                          :note => "Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.",
                                          :is_private => "false"
                                          },
                            source_tickets: ["#{@source_ticket2.display_id}"],
                            :source => { :note => "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
                                         :is_private => "false"
                                        },
                            :redirect_back => "true"
                          }
    end

    # Check if source_ticket2 message have been merged to target_ticket_schema(After merge)
    @target_ticket.reload
    @target_ticket.schema_less_ticket.text_tc01[:merge_message_ids].should include(ids[1])
  end

  it "should flash error with wrong source id" do
    ids = ["newreply@gamil.com","replynote@gamil.com"]
    @target_ticket.header_info = {:message_ids => [ids[0]]}
    @target_ticket.save(:validate => false)
    @source_ticket2.header_info = {:message_ids => [ids[1]]}
    @source_ticket2.save(:validate => false)

    # Before merge
    @target_ticket.schema_less_ticket.text_tc01[:message_ids].should_not include(ids[1])
    
    Sidekiq::Testing.inline! do
    post :complete_merge, params: { :target => { :ticket_id => @target_ticket.display_id,
                                          :note => "Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.",
                                          :is_private => "false"
                                          },
                            :source_tickets => ["-1"],
                            :source => { :note => "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
                                         :is_private => "false"
                                        },
                            :redirect_back => "true"
                          }
    end
    response.body.should =~ /You are being/
    response.body.should =~ /redirected/
    expect(response).to have_http_status(302)
  end

  it 'should flash error and redirect to helpdesk ticket path' do
    Sidekiq::Testing.inline! do
    post :complete_merge, params: { target: { ticket_id: @target_ticket.display_id,
                                          note: "Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.",
                                          is_private: "false"
                                          },
                            source_tickets: ["-1"],
                            source: { note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
                                         is_private: "false"
                                        },
                            redirect_back: "false"
                          }
    end
    expect(flash['error']).to eq('Failure during merging of tickets.')
    response.body.should =~ %r{\/helpdesk\/tickets\/#{@target_ticket.display_id}}
  end

  it 'should merge tickets with asset associations' do
    ci_type = @account.ci_types.first
      asset1 = @account.config_items.create(
        name:Faker::Name.name,
        ci_type_id: ci_type.id,
        roots_ref_id: ci_type.ref_id,
        workspace_id: Workspace.primary_workspace.display_id
      )
      asset2 = @account.config_items.create(
        name:Faker::Name.name,
        ci_type_id: ci_type.id,
        roots_ref_id: ci_type.ref_id,
        workspace_id: Workspace.primary_workspace.display_id
      )
    @source_ticket1.cmdb_requests.create({item_id: asset1.id})
    @source_ticket2.cmdb_requests.create({item_id: asset2.id})
    max_impact = [asset1.impact, asset1.impact, @target_ticket.impact].max
    Sidekiq::Testing.inline! do
      post :complete_merge, params: { target: { ticket_id: @target_ticket.display_id,
                                          note: "Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.",
                                          is_private: 'false'
                                          },
                            source_tickets: ["#{@source_ticket1.display_id}", "#{@source_ticket2.display_id}"],
                            source: { note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
                                         is_private: 'false'
                                        },
                            redirect_back: 'true'
                          }
    end
    @target_ticket.reload
    @target_ticket.cmdb_requests.pluck(:item_id).should include(asset1.id)
    @target_ticket.cmdb_requests.pluck(:item_id).should include(asset2.id)
    @target_ticket.impact.should eql max_impact
  end

  it 'should merge tickets with CI associations and cascade highest impact from CI to ticket' do
    d42_ci_response = { devices: [{name: 'device 1', device_id: 1, impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[2]}, {name: 'max impact device', device_id: 2, impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[3]}], resources: [], assets: [], businessapps: [] }
    allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
    @target_ticket.impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
    @target_ticket.save
    @account.enable_itam_powered_from_device42!
    @source_ticket1.cmdb_requests.create({item_id: 1, item_type: 3})
    @source_ticket2.cmdb_requests.create({item_id: 2, item_type: 3})
    max_impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high]
    Sidekiq::Testing.inline! do
      post :complete_merge, params: { target: { ticket_id: @target_ticket.display_id,
                                          note: "Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.",
                                          is_private: 'false'
                                          },
                            source_tickets: ["#{@source_ticket1.display_id}", "#{@source_ticket2.display_id}"],
                            source: { note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
                                         is_private: 'false'
                                        },
                            redirect_back: 'true'
                          }
    end
    @target_ticket.reload
    expect(@target_ticket.impact).to be_eql(max_impact)
    @account.clear_itam_powered_from_device42!
  end

  it 'should not create duplicate CI associations while merging tickets' do
    d42_ci_response = { devices: [{name: 'device 1', device_id: 1, impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[2]}, {name: 'max impact device', device_id: 2, impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[3]}], resources: [], assets: [], businessapps: [] }
    allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
    @target_ticket.impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
    @target_ticket.save
    @account.enable_itam_powered_from_device42!
    @target_ticket.cmdb_requests.create({item_id: 1, item_type: 3})
    @source_ticket1.cmdb_requests.create({item_id: 1, item_type: 3})
    @source_ticket2.cmdb_requests.create({item_id: 1, item_type: 3})
    @source_ticket2.cmdb_requests.create({item_id: 2, item_type: 3})
    max_impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high]
    Sidekiq::Testing.inline! do
      post :complete_merge, params: { target: { ticket_id: @target_ticket.display_id,
                                          note: "Tickets with ids #{@source_ticket1.display_id} and #{@source_ticket2.display_id} are merged into this ticket.",
                                          is_private: 'false'
                                          },
                            source_tickets: ["#{@source_ticket1.display_id}", "#{@source_ticket2.display_id}"],
                            source: { note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
                                         is_private: 'false'
                                        },
                            redirect_back: 'true'
                          }
    end
    @target_ticket.reload
    expect(RequestStore.store[:item_data][:devices]).to eq({1 => {"name" => "device 1"}, 2 => {"name" => "max impact device"}})
    expect(@target_ticket.impact).to be_eql(max_impact)
    expect(@target_ticket.cmdb_requests.size).to be_eql(2)
    @account.clear_itam_powered_from_device42!
  end

  it 'should not cascade highest impact from CI to ticket for service requests' do
    d42_ci_response = { devices: [{name: 'device 1', device_id: 1, impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[2]}, {name: 'max impact device', device_id: 2, impact: Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[3]}], resources: [], assets: [], businessapps: [] }
    allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
    target_sr_ticket = create_sr_ticket
    target_sr_ticket.impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
    target_sr_ticket.save
    @account.enable_itam_powered_from_device42!
    source_sr_ticket1 = create_sr_ticket
    source_sr_ticket2 = create_sr_ticket
    source_sr_ticket1.cmdb_requests.create({item_id: 1, item_type: 3})
    source_sr_ticket2.cmdb_requests.create({item_id: 2, item_type: 3})
    Sidekiq::Testing.inline! do
      post :complete_merge, params: { target: { ticket_id: target_sr_ticket.display_id,
                                          note: "Tickets with ids #{source_sr_ticket1.display_id} and #{source_sr_ticket2.display_id} are merged into this ticket.",
                                          is_private: 'false'
                                          },
                            source_tickets: ["#{source_sr_ticket1.display_id}", "#{source_sr_ticket2.display_id}"],
                            source: { note: "This ticket is closed and merged into ticket #{target_sr_ticket.display_id}",
                                         is_private: 'false'
                                        },
                            redirect_back: 'true'
                          }
    end
    expect(target_sr_ticket.reload.impact).to be_eql(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
    @account.clear_itam_powered_from_device42!
  end

  describe 'when esm_ws_email_collab_v1 feature is enabled' do
    before do
      @ids = ["newreply@gamil.com", "replynote@gamil.com"]
      @account.enable_esm_ws_email_collab_v1!
    end
    context 'merge tickets from different threads' do
      before do
        @target_ticket.header_info = {message_ids: [@ids[0]]}
        @target_ticket.save(validate: false)
        @source_ticket1.header_info = {message_ids: [@ids[1]]}
        @source_ticket1.save(validate: false)
        @source_key = "EMAIL_TICKET_ID_V2:#{@account.id}:#{@source_ticket1.header_info[:message_ids].first}"
        @target_key = "EMAIL_TICKET_ID_V2:#{@account.id}:#{@target_ticket.header_info[:message_ids].first}"
      end
      it 'updates redis mapping using target latest message id when both source and target keys exist' do
        redis_hash = {
          @source_key => { '2' => "#{@source_ticket1.display_id}:abcd" },
          @target_key => { '2' => "#{@target_ticket.display_id}:xyz" }
        }
        allow($redis_others).to receive(:hgetall) do |key|
          redis_hash[key] || {}
        end
        allow($redis_others).to receive(:mapped_hmset) do |key, hash|
          redis_hash[key] ||= {}
          redis_hash[key].merge!(hash)
        end
        Sidekiq::Testing.inline! do
          post :complete_merge, params: {
            target: {
              ticket_id: @target_ticket.display_id,
              note: "Tickets with ids #{@source_ticket1.display_id} is merged into this ticket.",
              is_private: 'false'
            },
            source_tickets: [@source_ticket1.display_id.to_s],
            source: {
              note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
              is_private: 'false'
            },
            redirect_back: 'true'
          }
          result = $redis_others.hgetall(@source_key)
          expect(result).to eq({'2' => "#{@target_ticket.display_id}:xyz"})
        end
      end
      it "updates redis mapping using target message id when target key is missing (expired)" do
        redis_hash = {
          @source_key => { '2' => "#{@source_ticket1.display_id}:abcd" }
        }
        allow($redis_others).to receive(:hgetall) do |key|
          redis_hash[key] || {}
        end
        allow($redis_others).to receive(:mapped_hmset) do |key, hash|
          redis_hash[key] ||= {}
          redis_hash[key].merge!(hash)
        end
        Sidekiq::Testing.inline! do
          post :complete_merge, params: {
            target: {
              ticket_id: @target_ticket.display_id,
              note: "Tickets with ids #{@source_ticket1.display_id} is merged into this ticket.",
              is_private: 'false'
            },
            source_tickets: [@source_ticket1.display_id.to_s],
            source: {
              note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
              is_private: 'false'
            },
            redirect_back: 'true'
          }
          result = $redis_others.hgetall(@source_key)
          expect(result).to eq({'2' => "#{@target_ticket.display_id}:#{@target_ticket.header_info[:message_ids].first}"})
        end
      end
    end

    it 'updates EMAIL_TICKET_ID_V2 redis mapping for email ticket when ticket merge happens within the same thread' do
      @source_ticket1.header_info = { message_ids: [@ids[0]] }
      @source_ticket1.save(validate: false)
      @target_ticket.header_info = { message_ids: [@ids[0]] }
      @target_ticket.save(validate: false)
      redis_key = "EMAIL_TICKET_ID_V2:#{@account.id}:#{@source_ticket1.header_info[:message_ids].first}"
      redis_hash = {
        redis_key => { '2' => "#{@source_ticket1.display_id},#{@target_ticket.display_id}:abcd" , '3' => "#{@target_ticket.display_id}:abcd" },
      }
      allow($redis_others).to receive(:hgetall) do |key|
        redis_hash[key] || {}
      end
      allow($redis_others).to receive(:mapped_hmset) do |key, hash|
        redis_hash[key] ||= {}
        redis_hash[key].merge!(hash)
      end
      Sidekiq::Testing.inline! do
        post :complete_merge, params: {
          target: {
            ticket_id: @target_ticket.display_id,
            note: "Tickets with ids #{@source_ticket1.display_id} is merged into this ticket.",
            is_private: 'false'
          },
          source_tickets: [@source_ticket1.display_id.to_s],
          source: {
            note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
            is_private: 'false'
          },
          redirect_back: 'true'
        }
        result = $redis_others.hgetall(redis_key)
        expect(result).to eq({ '2' => "#{@target_ticket.display_id}:abcd", '3' => "#{@target_ticket.display_id}:abcd" })
      end
    end
  end
  describe 'when esm_ws_email_collab_v1 feature is disabled' do
    before do
      @ids = ['newreply@gamil.com', 'replynote@gamil.com']
      @account.enable_esm_ws_email_collab_v1!
    end
    it 'updates EMAIL_TICKET_ID redis mapping for email ticket when ticket merge happens' do
      @target_ticket.header_info = { message_ids: [@ids[0]] }
      @target_ticket.save(validate: false)
      @source_ticket1.header_info = { message_ids: [@ids[1]] }
      @source_ticket1.save(validate: false)
      source_key = "EMAIL_TICKET_ID:#{@account.id}:#{@source_ticket1.header_info[:message_ids].first}"
      target_key = "EMAIL_TICKET_ID:#{@account.id}:#{@target_ticket.header_info[:message_ids].first}"
      redis_values = {
        source_key => "#{@source_ticket1.display_id}:abcd",
        target_key => "#{@target_ticket.display_id}:xyz"
      }
      allow($redis_others).to receive(:set) do |key, value|
        redis_values[key] = value
      end

      allow($redis_others).to receive(:get) do |key|
        redis_values[key]
      end
      Sidekiq::Testing.inline! do
        post :complete_merge, params: {
          target: {
            ticket_id: @target_ticket.display_id,
            note: "Tickets with ids #{@source_ticket1.display_id} is merged into this ticket.",
            is_private: 'false'
          },
          source_tickets: [@source_ticket1.display_id.to_s],
          source: {
            note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
            is_private: 'false'
          },
          redirect_back: 'true'
        }
        result = $redis_others.get(source_key)
        expect(result).to eq("#{@target_ticket.display_id}:#{@source_ticket1.header_info[:message_ids].first}")
      end
    end
  end

  it 'does not update email redis mapping when the ticket is created via portal' do
    @account.enable_esm_ws_email_collab_v1!
    Sidekiq::Testing.inline! do
      post :complete_merge, params: {
        target: {
          ticket_id: @target_ticket.display_id,
          note: "Tickets with ids #{@source_ticket1.display_id} is merged into this ticket.",
          is_private: 'false'
        },
        source_tickets: [@source_ticket1.display_id.to_s],
        source: {
          note: "This ticket is closed and merged into ticket #{@target_ticket.display_id}",
          is_private: 'false'
        },
        redirect_back: 'true'
      }
      expect(Redis::OthersRedis).to_not receive(:set_others_redis_hash)
    end
  end
end
