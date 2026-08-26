require_relative '../../spec_helper'
require 'sidekiq/testing'

describe Itil::Release do
	include Itil::StatusHelper
	include Itil::ReleaseHelper
	include Itil::ChangeHelper
	include Itil::ItilModuleHelper
	include Itil::ModulesAssociationHelper
	include WorkloadHelper

    before_all { @requester = add_new_user(@account) }
  	
	describe "accessible attributes" do

		subject { Itil::Release }

		@attr_protected = %W(attachments account_id display_id)

		@attr_accessible = %W(requester_id owner_id group_id release_id priority status release_type approval_status deleted subject planned_start_date planned_end_date work_start_date work_end_date import_id category sub_category item_category)

		it_should_behave_like :AccessibleAttributesSpecs, @attr_accessible, @attr_protected

	end

	describe "validation" do

		describe "#form_dates" do 

			include FormatDates

			let(:release) do 
				release_object = @account.releases.new(
					FactoryBot.attributes_for(
						:itil_release,
						:requester_id => @requester.id,
						:planned_start_date_date => @planned_start_date_date,
						:planned_end_date_date => @planned_end_date_date,
						:work_start_date_date => @work_start_date_date,
						:work_end_date_date => @work_end_date_date
					)
				)
		
				release_object.save
				release_object
			end

			before :each do
				@planned_start_date_date = DateTime.now
				@planned_end_date_date = DateTime.now + 1.days
				@work_start_date_date = DateTime.now + 2.days
				@work_end_date_date = DateTime.now + 3.days
			end

			context "when planned_start_date_date and planned_end_date_date are present" do 

				context "when work_start_date_date and work_end_date_date both are present" do 

					it "should assign planned_start_date = planned_start_date_date, planned_end_date = planned_end_date_date, work_start_date = work_start_date_date and work_end_date = work_end_date_date" do
						release.work_start_date.to_s.should =~ /#{parse_date(@work_start_date_date)}/
						release.work_end_date.to_s.should =~ /#{parse_date(@work_end_date_date)}/
					end

				end

				context "when work_start_date_date and work_end_date_date both are not present" do 

					it "should assign planned_start_date = planned_start_date_date, planned_end_date = planned_end_date_date, work_start_date = planned_start_date_date and work_end_date = planned_end_date_date" do 
						@work_start_date_date = @work_end_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@planned_start_date_date)}/
						release.work_end_date.to_s.should =~ /#{parse_date(@planned_end_date_date)}/
					end

				end

				context "when work_start_date_date alone is present" do

					it "should assign planned_start_date = planned_start_date_date, planned_end_date = planned_end_date_date, work_start_date = work_start_date_date and work_end_date = planned_end_date_date" do 
						@work_end_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@work_start_date_date)}/
						release.work_end_date.to_s.should =~ /#{parse_date(@planned_end_date_date)}/
					end 

				end

				context "when work_end_date_date alone is present" do 

					it "should assign planned_start_date = planned_start_date_date, planned_end_date = planned_end_date_date, work_start_date = planned_start_date_date and work_end_date = work_end_date_date" do 
						@work_start_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@planned_start_date_date)}/
						release.work_end_date.to_s.should =~ /#{parse_date(@work_end_date_date)}/
					end

				end

				after :each do 
					release.planned_start_date.to_s.should =~ /#{parse_date(@planned_start_date_date)}/
					release.planned_end_date.to_s.should =~ /#{parse_date(@planned_end_date_date)}/
				end

			end

			context "when planned start and end date are cleared" do
				it "should clear planned start date and end date" do
					@planned_start_date_date = @planned_end_date_date = nil
					release.planned_start_date.should be_nil
					release.planned_end_date.should be_nil
				end
			end

			context "when both planned_start_date_date and planned_end_date are not present" do

				context "when work_start_date_date and work_end_date_date both are present" do 

					it "should assign planned_start_date = nil, planned_end_date = nil, work_start_date = work_start_date_date and work_end_date = work_end_date_date" do 
						@planned_start_date_date = @planned_end_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@work_start_date_date)}/
						release.work_end_date.to_s.should =~ /#{parse_date(@work_end_date_date)}/
					end

				end

				context "when work_start_date_date and work_end_date_date both are not present" do 

					it "should assign planned_start_date = nil, planned_end_date = nil, work_start_date = nil and work_end_date = nil" do 
						@planned_start_date_date = @planned_end_date_date = @work_start_date_date = @work_end_date_date = nil
						release.work_start_date.should be_nil
						release.work_end_date.should be_nil
					end

				end

				context "when work_start_date_date alone is present" do 

					it "should assign planned_start_date = nil, planned_end_date = nil, work_start_date = work_start_date_date and work_end_date = nil" do 
						@planned_start_date_date = @planned_end_date_date = @work_end_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@work_start_date_date)}/
						release.work_end_date.should be_nil
					end

				end

				context "when work_end_date_date alone is present" do 

					it "should assign planned_start_date = nil, planned_end_date = nil, work_start_date = nil and work_end_date = work_end_date_date" do 
						@planned_start_date_date = @planned_end_date_date = @work_start_date_date = nil
						release.work_start_date.should be_nil
						release.work_end_date.to_s.should =~ /#{parse_date(@work_end_date_date)}/
					end

				end

				after :each do 
					release.planned_start_date.should be_nil
					release.planned_end_date.should be_nil
				end

			end

			context "when planned_start_date_date alone is present" do 

				context "when work_start_date_date and work_end_date_date both are present" do 

					it "should assign planned_start_date = planned_start_date_date, planned_end_date = nil, work_start_date = work_start_date_date and work_end_date = work_end_date_date" do 
						@planned_end_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@work_start_date_date)}/
						release.work_end_date.to_s.should =~ /#{parse_date(@work_end_date_date)}/
					end

				end

				context "when work_start_date_date and work_end_date_date both are not present" do 

					it "should assign planned_start_date = planned_start_date_date, planned_end_date = nil, work_start_date = planned_start_date_date and work_end_date = nil" do 
						@planned_end_date_date = @work_start_date_date = @work_end_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@planned_start_date_date)}/
						release.work_end_date.should be_nil
					end

				end

				context "when work_start_date_date alone is present" do

					it "should assign planned_start_date = planned_start_date_date, planned_end_date = nil, work_start_date = work_start_date_date and work_end_date = nil" do 
						@planned_end_date_date = @work_end_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@work_start_date_date)}/
						release.work_end_date.should be_nil
					end

				end

				context "when work_end_date_date alone is present" do 

					it "should assign planned_start_date = planned_start_date_date, planned_end_date = nil, work_start_date = planned_start_date_date and work_end_date = work_end_date_date" do 
						@planned_end_date_date = @work_start_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@planned_start_date_date)}/
						release.work_end_date.to_s.should =~ /#{parse_date(@work_end_date_date)}/
					end

				end

				after :each do 
					release.planned_start_date.to_s.should =~ /#{parse_date(@planned_start_date_date)}/
					release.planned_end_date.should be_nil
				end

			end

			context "when planned_end_date_date alone is present" do

				context "when work_start_date_date and work_end_date_date both are present" do 

					it "should assign planned_start_date = nil, planned_end_date = planned_end_date_date, work_start_date = work_start_date_date and work_end_date = work_end_date_date" do 
						@planned_start_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@work_start_date_date)}/
						release.work_end_date.to_s.should =~ /#{parse_date(@work_end_date_date)}/
					end

				end

				context "when work_start_date_date and work_end_date_date both are not present" do 

					it "should assign planned_start_date = nil, planned_end_date = planned_end_date_date, work_start_date = nil and work_end_date = planned_end_date_date" do 
						@planned_start_date_date = @work_start_date_date = @work_end_date_date = nil
						release.work_start_date.should be_nil
						release.work_end_date.to_s.should =~ /#{parse_date(@planned_end_date_date)}/
					end

				end

				context "when work_start_date_date alone is present" do 

					it "should assign planned_start_date = nil, planned_end_date = planned_end_date_date, work_start_date = work_start_date_date and work_end_date = planned_end_date_date" do 
						@planned_start_date_date = @work_end_date_date = nil
						release.work_start_date.to_s.should =~ /#{parse_date(@work_start_date_date)}/
						release.work_end_date.to_s.should =~ /#{parse_date(@planned_end_date_date)}/
					end

				end

				context "when work_end_date_date alone is present" do 

					it "should assign planned_start_date = nil, planned_end_date = planned_end_date_date, work_start_date = nil and work_end_date = work_end_date_date" do 
						@planned_start_date_date = @work_start_date_date = nil
						release.work_start_date.should be_nil
						release.work_end_date.to_s.should =~ /#{parse_date(@work_end_date_date)}/
					end

				end

				after :each do 
					release.planned_start_date.should be_nil
					release.planned_end_date.to_s.should =~ /#{parse_date(@planned_end_date_date)}/
				end

			end

		end

		describe "#set_default_values" do

			describe "status" do

				it("set status to open when undefined status is set") { @status_id = SecureRandom.random_number(1000000) }

				it("set status to open when status is deleted") { @status_id = create_custom_status(:type => "Itil::ReleaseField", :deleted => 1).id }

				after :each do
					release = @account.releases.new(
						FactoryBot.attributes_for(:itil_release,
							:requester_id => @requester.id,
							:status => @status_id))
					release.save.should be true
					release.status.should be Itil::Release::OPEN
				end 

			end

			describe "subject,priority,release_type" do

				before_all do
					@release = @account.releases.new(
						FactoryBot.attributes_for(:itil_release,
						:requester_id => @requester.id))
					@release.subject = @release.priority = @release.release_type = nil
					@release.save.should be true
				end

				it "should set subject to empty when subject is nil" do
					@release.subject.should be_eql ""
				end

				it "should set priority to low when priority is nil" do 
					@release.priority.should be_eql Itil::Release::PRIORITY_KEYS_BY_TOKEN[:low]
				end

				it "should set release_type to minor when release_type is nil" do 
					@release.release_type.should be_eql Itil::Release::TYPE_KEYS_BY_TOKEN[:minor]
				end

			end

		end

		describe "#date_validation" do

			let(:release) {
				@account.releases.new(
					FactoryBot.attributes_for(
						:itil_release,
						:requester_id => @requester.id,
						:planned_start_date_date => @planned_start_date_date,
						:planned_end_date_date => @planned_end_date_date,
						:work_start_date_date => @work_start_date_date,
						:work_end_date_date => @work_end_date_date,
						:status => @status
					)
				)
			}

			context "when planned_start_date is greater than planned_end_date" do 

				it "should raise error" do 
					@planned_start_date_date = DateTime.now + 1.days
					@planned_end_date_date = DateTime.now
				end

			end

			context "when status is closed and work_start_date is greater than work_end_date" do 

				it "should raise error" do 
					@work_start_date_date = DateTime.now + 1.days
					@work_end_date_date = DateTime.now
					@status = Itil::Release::COMPLETED
				end

			end

			after :each do
				release.save.should be false
				expect(release.errors.first.message).to include I18n.t("itil.release.fields.proper_end_date")
			end

		end

		describe "inclusions validations" do 

			describe "priority" do 

				it "should not save the object when invalid priority is given" do 
					release = @account.releases.new(
						FactoryBot.attributes_for(:itil_release,
							requester_id: @requester.id,
							priority: Itil::Release::PRIORITY_TOKEN_BY_KEY.keys.max + 1))
					release.save.should be false
					expect(release.errors['priority']).to include('should be a valid priority')
				end

				it "should save the object when priority is valid" do 
					release = @account.releases.new(
						FactoryBot.attributes_for(:itil_release,
							requester_id: @requester.id,
							priority: Itil::Release::PRIORITY_TOKEN_BY_KEY.keys.first))
					release.save.should be true
					Itil::Release.find_by(id: release.id).should_not be_nil
				end

			end

			describe "release_type" do 

				it "should not save the object when invalid release_type is given" do 
					release = @account.releases.new(
						FactoryBot.attributes_for(:itil_release,
							requester_id: @requester.id,
							release_type: Itil::Release::TYPE_NAMES_BY_KEY.keys.max + 1))
					release.save.should be false
					expect(release.errors['release_type']).to include('should be a valid release type')
               end

				it "should save the object when release_type is valid" do 
					release = @account.releases.new(
						FactoryBot.attributes_for(:itil_release,
							requester_id: @requester.id,
							release_type: Itil::Release::TYPE_NAMES_BY_KEY.keys.first))
					release.save.should be true
					Itil::Release.find_by(id: release.id).should_not be_nil
				end

			end

		end

	end

	describe "#save_release_state" do

    	let(:release) { create_release(:status => @status, :owner_id => @owner) }

    	it "should set release_state assigned_at to current_time when there is a owner" do 
    		@owner = @agent.id
    		release.release_state.assigned_at.should_not be_nil
    		release.release_state.assigned_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set release_state onhold_at to current_time when the status is onhold" do 
    		@status = Itil::Release::ONHOLD
    		release.release_state.onhold_at.should_not be_nil
    		release.release_state.onhold_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set release_state inprogress_at to current_time when the status is inprogress" do 
    		@status = Itil::Release::INPROGRESS
    		release.release_state.inprogress_at.should_not be_nil
    		release.release_state.inprogress_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set release_state incomplete_at to current_time when the status is incomplete" do 
    		@status = Itil::Release::INCOMPLETE
    		release.release_state.incomplete_at.should_not be_nil
    		release.release_state.incomplete_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

    	it "should set release_state completed_at to current_time when the status is completed" do 
    		@status = Itil::Release::COMPLETED
    		release.release_state.completed_at.should_not be_nil
    		release.release_state.completed_at.should be_an_instance_of ActiveSupport::TimeWithZone
    		release.release_state.status_updated_at.should be_an_instance_of ActiveSupport::TimeWithZone
    	end

	end

	describe "#update_release_state" do

		let(:release) { create_release(:status => @status, :owner_id => @owner) }

		describe "update the owner" do 

			it "should update assigned_at when owner is assigned" do
				release.release_state.assigned_at.should be_nil
				release.owner_id = @agent.id
				release.save.should be true
				release.release_state.assigned_at.should be_an_instance_of ActiveSupport::TimeWithZone
				release.release_state.status_updated_at.should be_an_instance_of ActiveSupport::TimeWithZone
			end

		end

		describe "update the status" do

			let(:set_state) do 
				@status = Itil::Release::COMPLETED
				update_release_state(
					:release => release,
					:onhold_at => Time.zone.now,
					:inprogress_at => Time.zone.now,
					:incomplete_at => Time.zone.now,
					:completed_at => Time.zone.now)
			end

			it "#reopened_now?" do 
				set_state
        release.status = Itil::Release::OPEN
				release.save.should be true
				(release_state = release.release_state).completed_at.should be_nil
				release_state.incomplete_at.should be_nil
				release_state.inprogress_at.should be_nil
				release_state.onhold_at.should be_nil
			end

			it "#onhold_again?" do 
				set_state
        release.status = Itil::Release::ONHOLD
				release.save.should be true
				(release_state = release.release_state).completed_at.should be_nil
				release_state.incomplete_at.should be_nil
				release_state.inprogress_at.should be_nil
				release_state.onhold_at.should be_an_instance_of ActiveSupport::TimeWithZone
			end

			it "back_to_inprogress?" do 
        set_state
				release.status = Itil::Release::INPROGRESS
				release.save.should be true
				(release_state = release.release_state).completed_at.should be_nil
				release_state.incomplete_at.should be_nil
				release_state.inprogress_at.should be_an_instance_of ActiveSupport::TimeWithZone
				release_state.onhold_at.should be_an_instance_of ActiveSupport::TimeWithZone
			end

			it "#back_to_incomplete?" do
				set_state
        release.status = Itil::Release::INCOMPLETE
				release.save.should be true
				(release_state = release.release_state).completed_at.should be_nil
				release_state.incomplete_at.should be_an_instance_of ActiveSupport::TimeWithZone
				release_state.inprogress_at.should be_an_instance_of ActiveSupport::TimeWithZone
				release_state.onhold_at.should be_an_instance_of ActiveSupport::TimeWithZone
			end

			it "completed?" do 
				@status =  Itil::Release::OPEN
				release.status = Itil::Release::COMPLETED
				release.save.should be true
				release.release_state.completed_at.should be_an_instance_of ActiveSupport::TimeWithZone
			end

			it 'should turn off the timer if release is completed' do
				rel = release
				time_sheet = create_time_sheet({workable_id: rel.id, workable_type: send("release").class.name})
				time_sheet.timer_running = true
				time_sheet.save
				rel.status = Itil::Release::COMPLETED
				rel.save.should be true
				time_sheet.reload.timer_running.should be false
			end

			it "should display encoded display_id" do 
				release.encode_display_id
				release.encode_display_id == ["REL-""#{release.id}"]
			end 

	        it "should render the indexed json" do
	        	release.to_esv2_json
          	end

          	it "view_privilege" do
							allow_any_instance_of(User).to receive(:view_releases).and_return(false)
          		release.view_privilege_key
          	end

          	it "edit_privilege" do
							allow_any_instance_of(User).to receive(:edit_releases).and_return(false)
          		release.edit_privilege_key
          	end 

          	it "release drop" do 
          		release_drop = release.to_liquid
          		release_drop.type == (release.release_type)
          		release_drop.url == (release.url_protocol)
				release_drop.planned_start_date == (release.planned_start_date)
				release_drop.planned_end_date == (release.planned_end_date)
				release_drop.subject == (release.subject)
				release_drop.status == (release.status)
				release_drop.id == (release.id)
				release_drop.requester == (release.requester_id)
				release_drop.agent == (release.owner_id)
				release_drop.group == (release.group_id)
				release_drop.description == (release.description_html)
				release_drop.priority == (release.priority)
				release_drop.department == (release.department_id)
				release_drop.category_def == (release.category)
				release_drop.sub_category_def == (release.sub_category)
				release_drop.item_category_def == (release.item_category)
          	end 
		end

    describe 'Resource Calendar' do
      before do
        @account.reload
        enable_workload_management
      end

      let(:planned_release) do
        release_object = @account.releases.new(
          FactoryBot.attributes_for(
            :itil_release,
            requester_id: @requester.id,
            owner_id: @requester.id,
            planned_start_date: Time.zone.now,
            planned_end_date: Time.zone.now + 7.days,
            planned_effort: 100
          )
        )
        release_object.sync_wlm = true
        release_object.save
        release_object
      end

      let(:planned_release_asyn_wlm) do
        release_object = @account.releases.new(
					FactoryBot.attributes_for(
						:itil_release,
						requester_id: @requester.id,
            owner_id: @requester.id,
            planned_start_date: Time.zone.now,
            planned_end_date: Time.zone.now + 7.days,
            planned_effort: 100
					)
				)
				release_object.save
				release_object
      end

      it "should create resource calendar data when release is created with planning data" do
        release = planned_release
        expect(release.workload_data.present?).to be(true)
      end

      it "should delete resource calendar data when release destroyed" do
        release = planned_release
        expect(release.workload_data.present?).to be(true)
        release.destroy
        expect(ResourceCalendar.where(entity_type: "Itil::Release", entity_id: release.id).present?).to be(false)
      end

      it "should delete resource calendar data when release is soft deleted", focus: true do
        release = planned_release
        expect(release.workload_data.present?).to be(true)
        release = Itil::Release.last
        release.update(deleted: true)
        expect(release.workload_data.present?).to be(false)
      end

      it "should enqueue resource calendar worker when release created with sync_wlm is not true" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          release = planned_release_asyn_wlm
          expect(Sidekiq::Queues.jobs_by_worker["Workload::ConstructResourceCalendar"].first["args"].first["entity_id"]).to eql(release.id)
        end
      end
    end
	end

	describe '#to_search_count_es_json' do
		it 'should contain required release value in indexed json' do
			release = @account.releases.new(
				FactoryBot.attributes_for(:itil_release,
					requester_id: @requester.id,
					release_type: Itil::Release::TYPE_NAMES_BY_KEY.keys.first))
			release.save.should be true
			rel = release.to_search_count_es_json
			rel.should include release[:display_id].to_s
		end

		it 'should contain required release value in indexed json with release search reindex enabled' do
			release = @account.releases.new(
				FactoryBot.attributes_for(:itil_release,
					requester_id: @requester.id,
					release_type: Itil::Release::TYPE_NAMES_BY_KEY.keys.first))
			release.save.should be true
			rel = release.to_search_count_es_json
			rel.should include release[:subject]
			rel.should include release[:display_id].to_s
		ensure
		end
	end

	it 'should not update_sla_values in release object' do
		release = create_release
		expect(release).not_to receive(:push_association_to_central)
		expect(release.update_sla_values(:is_escalated, true, 2)).to be_nil
	end

	it 'should list associated changes' do
		release = create_release
		3.times do
			change = create_change
			map_itil_records(release, change.id, :change, :link)
		end

		allow_any_instance_of(Itil::PcrPathHelper).to receive(:ember_enabled?).and_return(true)
		changes = release.list_changes
		expect(changes.count).to be > 0

		change = release.list_changes(skip_multiple: true)
		expect(change).to_not be_nil
	end

	context 'when send_to_esv2_and_central is called on Release' do
	  it 'sends common Uuid to both search and central' do
	    release = create_release
	    Sidekiq::Testing.fake! do
	  	  Sidekiq::Worker.clear_all
	  	  release.send_to_esv2_and_central
	  	  search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid'].split('-').first
	  	  central_uuid = FreshPipe.jobs.first['args'][0]['params']['event_uuid']
	  	  expect(central_uuid).to eq(search_uuid)
	    end
	  end
	end

	describe '#nullify_and_sync_analytics_fields' do
	  it 'calls search and central with same uuid' do
	    release = create_release
	    Sidekiq::Testing.fake! do
	  	Sidekiq::Worker.clear_all
	  	release.nullify_and_sync_analytics_fields({ field: 'some_field', value: nil })
	  	  search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid'].split('-').first
	  	  central_uuid = FreshPipe.jobs.first['args'][0]['params']['payload']['uuid'].split('-').first
	  	  expect(central_uuid).to eq(search_uuid)
	  	end
	  end
	end

	it "updates release description and update release.updated_at if description changed" do
		release = @account.releases.new(FactoryBot.attributes_for(:itil_release, requester_id: @requester.id, updated_at: 2.days.ago, created_at: 2.days.ago))
		release.save.should be true

		updated_description = "<div>Updated description</div>"
		expect do
			release.build_release_body(description: updated_description)
			release.save_itil_module
			release.reload
		end.to change { release.updated_at }
		expect(release.release_body.description).to eq(updated_description)

	end

	it "does NOT update release.updated_at if description is unchanged" do
		release = @account.releases.new(FactoryBot.attributes_for(:itil_release, requester_id: @requester.id))
		release.save.should be true

		# Set description
		test_description = "<div>Original description</div>"
		release.build_release_body(description: test_description)
		release.save_itil_module
		release.reload

		# Re-assign same description — no real change
		expect do
			release.release_body.description = test_description
			release.save_itil_module
			release.reload
		end.not_to change { release.updated_at }
		expect(release.release_body.description).to eq(test_description)
	end
end
