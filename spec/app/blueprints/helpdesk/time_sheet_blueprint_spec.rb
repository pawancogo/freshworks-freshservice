require 'spec_helper'

describe Helpdesk::TimeSheetBlueprint do
  include TicketHelper
  include Itil::ItilModuleHelper
  include GroupHelper

  before_all do
    @test_ticket = create_ticket({:status => 2}, create_group(@account, {:name => "Time sheets"}))
  end

  describe "JSON render" do
    before_all do
      task = create_task({
        :taskable_id => @test_ticket.id,
        :taskable_type => "Helpdesk::Ticket",
        :user_id => @agent.id
      })
      @time_sheet = create_test_time_entry({}, @test_ticket)
      @time_sheet.it_task_id = task.id
      @time_sheet.save
    end

    it "should render skeleton fields" do
      expected_keys = %w(id created_at updated_at start_time timer_running billable time_spent workable_id workable_type user_id executed_at task_id)
      json = Helpdesk::TimeSheetBlueprint.render_as_json(@time_sheet, view: :skeleton)
      (json.keys & expected_keys).should be_eql(expected_keys)
      skeleton_value_check(json)
    end

    it "should render fields of central_heavy_fields view" do
      expected_keys = %w(note start_time timer_running billable time_spent updated_at user_id task_id custom_fields workspace_id executed_at)
      json = Helpdesk::TimeSheetBlueprint.render_as_json(@time_sheet, view: :central_heavy_fields)
      (json.keys & expected_keys).should be_eql(expected_keys)
      central_heavy_fields_value_check(json)
    end

    it "should render central_associations fields" do
      expected_keys = %w(user task workable)
      json = Helpdesk::TimeSheetBlueprint.render_as_json(@time_sheet, view: :central_associations)
      (json.keys & expected_keys).should be_eql(expected_keys)
      central_associations_user_value_check(json)
      central_associations_task_value_check(json)
      central_associations_workable_value_check(json)
    end

    def skeleton_value_check(json)
      expect(json['id']).to eq(@time_sheet.id)
      expect(json['timer_running']).to eq(@time_sheet.timer_running)
      expect(json['billable']).to eq(@time_sheet.billable)
      expect(json['time_spent']).to eq(@time_sheet.time_spent)
      expect(json['workable_id']).to eq(@time_sheet.workable_id)
      expect(json['workable_type']).to eq(@time_sheet.workable_type)
      expect(json['user_id']).to eq(@time_sheet.user_id)
      expect(json['task_id']).to eq(@time_sheet.it_task_id)
    end

    def central_heavy_fields_value_check(json)
      expect(json['workspace_id']).to eq(@time_sheet&.workable&.workspace_id)
      expect(@time_sheet&.workable&.workspace_id).not_to be_nil
      expect(json['user_id']).to eq(@time_sheet.user_id)
      expect(json['task_id']).to eq(@time_sheet.it_task_id)
    end

    def central_associations_user_value_check(json)
      expect(json['user']['id']).to eq(@time_sheet.user.id)
      expect(json['user']['name']).to eq(@time_sheet.user.name)
      expect(json['user']['email']).to eq(@time_sheet.user.email)
    end

      def central_associations_task_value_check(json)
      expect(json['task']['id']).to eq(@time_sheet.it_task.id)
      expect(json['task']['display_id']).to eq(@time_sheet.it_task.display_id)
      expect(json['task']['human_display_id']).to eq(@time_sheet.it_task.human_display_id)
      expect(json['task']['taskable_id']).to eq(@time_sheet.it_task.taskable_id)
      expect(json['task']['taskable_type']).to eq(@time_sheet.it_task.taskable_type)
      expect(json['task']['title']).to eq(@time_sheet.it_task.title)
      expect(json['task']['deleted']).to eq(@time_sheet.it_task.deleted)
      expect(json['task']['notify_before']).to eq(@time_sheet.it_task.notify_before)
      expect(json['task']['status'].symbolize_keys).to eq(@time_sheet.it_task.status_hash)
    end

    def central_associations_workable_value_check(json)
      expect(json['workable']['id']).to eq(@time_sheet.workable.id)
      expect(json['workable']['display_id']).to eq(@time_sheet.workable.display_id)
      expect(json['workable']['human_display_id']).to eq(@time_sheet.workable.human_display_id)
      expect(json['workable']['subject']).to eq(@time_sheet.workable.subject)
      expect(json['workable']['status'].symbolize_keys).to eq(@time_sheet.workable.status_hash)
      expect(json['workable']['source'].symbolize_keys).to eq(@time_sheet.workable.source_hash)
      expect(json['workable']['priority'].symbolize_keys).to eq(@time_sheet.workable.priority_hash)
      expect(json['workable']['urgency'].symbolize_keys).to eq(@time_sheet.workable.urgency_hash)
      expect(json['workable']['impact'].symbolize_keys).to eq(@time_sheet.workable.impact_hash)
    end
  end

  context 'Archived tickets' do
    it 'Response should match for time_sheet update while ticket archival' do
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      test_ticket = create_ticket({status: 5})
      time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                     workable_id: test_ticket.id,
                                     account_id: @account.id,
                                     billable: 1,
                                     timer_running: 1,
                                     time_spent: 0,
                                     note: 'Note for edit')
      time_sheet.save
      Archive::TicketWorker.new.perform(test_ticket.id)
      time_sheet.reload
      json = Helpdesk::TimeSheetBlueprint.render_as_hash(time_sheet, view: :central_associations)
      expect(json[:workable][:id]).to eq(time_sheet.workable.id)
      expect(json[:workable][:display_id]).to eq(time_sheet.workable.display_id)
      expect(json[:workable][:human_display_id]).to eq(time_sheet.workable.human_display_id)
      expect(json[:workable][:subject]).to eq(time_sheet.workable.subject)
      expect(json[:workable][:status].symbolize_keys).to eq(time_sheet.workable.status_hash)
    end
  end
end