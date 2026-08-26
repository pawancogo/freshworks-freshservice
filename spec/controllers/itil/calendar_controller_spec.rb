# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('components/itil/spec/helpers/itil/pcr_advanced_export_helper.rb'))

describe Itil::CalendarController do
  include TicketHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper
  include Itil::ItilModuleHelper
  include GroupHelper
  include RolesHelper
  include ::Itil::PcrAdvancedExportHelper

  setup :activate_authlogic

  let(:ticket) { create_ticket }
  let(:problem) { create_problem }
  let(:change) { create_change({owner_id: agent.id, planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)}) }
  let(:release) { create_release }
  let(:agent) { add_agent(@account, {role_ids: ["#{@account.roles.first.id}"]}) }
  let(:group_agent) { add_test_agent(@account, user_roles_attributes: [{ role_id: create_ticket_group_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']} ]) }
  let(:rest_agent) { add_agent(@account, user_roles_attributes: [{ role_id: create_ticket_restricted_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']}]) }

  let(:ticket_task) { create_task({owner_id: agent.id, taskable_type: ticket.class.name, taskable_id: ticket.id}) }
  let(:problem_task) { create_task({owner_id: agent.id, taskable_type: problem.class.name, taskable_id: problem.id}) }
  let(:change_task) { create_task({owner_id: agent.id, taskable_type: change.class.name, taskable_id: change.id}) }
  let(:release_task) { create_task({owner_id: agent.id, taskable_type: release.class.name, taskable_id: release.id}) }

  let(:month_start) { Time.zone.now.beginning_of_month.to_s }
  let(:month_end) { Time.zone.now.end_of_month.to_s }
  let(:day_start) { Time.zone.now.beginning_of_day.to_s }
  let(:day_end) { Time.zone.now.end_of_day.to_s }
  let(:week_start) { Time.zone.now.beginning_of_week.to_s }
  let(:week_end) { Time.zone.now.end_of_week.to_s }

  let(:group) { create_group(@account) }

  describe '#CHANGES' do

    before_all do
      @account.features.itil_modules.create
    end

    context 'default_views' do

        before(:each) do
          log_in(@agent)
          allow_any_instance_of(Itil::CalendarController).to receive(:check_ember_redirect).and_return(false)
        end

        it 'month_view' do
          subject = change.subject
          get :index, params: { start_date: month_start, end_date: month_end, module: :itil_changes.to_s, agent_id: agent.id }, format: :json.to_s
          response.body.should =~ /#{subject}/
        end

        it 'week_view' do
          subject = change.subject
          get :index, params: { start_date: week_start, end_date: week_end, module: :itil_changes.to_s, agent_id: agent.id }, format: :json.to_s
          response.body.should =~ /#{subject}/
        end

        it 'day_view' do
          subject = change.subject
          get :index, params: { start_date: day_start, end_date: day_end, module: :itil_changes.to_s, agent_id: agent.id }, format: :json.to_s
          response.body.should =~ /#{subject}/
        end

        it 'agent_view' do
          subject = change.subject
          get :index, params: { start_date: day_start, end_date: day_end, module: :itil_changes.to_s, agent_id: agent.id }, format: :json.to_s
          response.body.should =~ /#{subject}/
        end

        it 'group_view' do
          change = create_change({planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 2.days)}, group)
          get :index, params: { start_date: day_start, end_date: day_end, module: :itil_changes.to_s, group_id: group.id }, format: :json.to_s
          response.body.should =~ /#{change.subject}/
        end

        it 'with_itil_modules' do
          subject = change.subject
          get :index, params: { start_date: day_start, end_date: day_end, module: :itil_changes.to_s, agent_id: agent.id }, format: :json.to_s
          response.body.should =~ /#{subject}/
        end

        it 'without_itil_modules' do
          @account.reload
          @account.features.itil_modules.destroy
          subject = change.subject
          get :index, params: { start_date: day_start, end_date: day_end, module: :itil_changes.to_s, agent_id: agent.id }, format: :json.to_s
          response.body.should_not =~ /#{subject}/
        end
      end

    it '#index when type is oncall and business_agent is false' do
      get :index, params: { start_date: month_start, end_date: month_end, module: :itil_changes.to_s, agent_id: agent.id, type: 'oncall' }, format: :json.to_s
      expect(response.status).to eq(200)
    end

    it '#index when type is oncall and business_agent is true' do
      allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
      get :index, params: { start_date: month_start, end_date: month_end, module: :itil_changes.to_s, agent_id: agent.id, type: 'oncall' }, format: :json.to_s
      expect(response.status).to eq(302)
    end

    context '#feature_check_for_calendar with oncall type' do
      before(:each) do
        log_in(@agent)
        @account.reload
      end

      context 'when oncall_scheduling feature is enabled' do
        before do
          @account.features.oncall_scheduling.create
        end

        it 'does not redirect when type is not oncall' do
          allow_any_instance_of(Itil::CalendarController).to receive(:check_ember_redirect).and_return(false)
          get :index, params: { start_date: month_start, end_date: month_end, module: :itil_changes.to_s, agent_id: @agent.id }, format: :json.to_s
          expect(response).to have_http_status(:ok)
          expect(flash[:error]).to be_nil
        end
      end

      context 'when oncall_scheduling feature is disabled' do
        before do
          @account.features.oncall_scheduling.destroy
        end

        it 'redirects with access denied when type is oncall' do
          get :index, params: { start_date: month_start, end_date: month_end, module: :itil_changes.to_s, agent_id: @agent.id, type: 'oncall' }, format: :json.to_s
          expect(response).to redirect_to(safe_send(Helpdesk::ACCESS_DENIED_ROUTE))
          expect(flash[:error]).to eq(I18n.t(:'flash.general.access_denied'))
        end

        it 'allows access to regular calendar view' do
          allow_any_instance_of(Itil::CalendarController).to receive(:check_ember_redirect).and_return(false)
          get :index, params: { start_date: month_start, end_date: month_end, module: :itil_changes.to_s, agent_id: @agent.id }, format: :json.to_s
          expect(response).to have_http_status(:ok)
        end
      end
    end

    context '#feature_check_for_calendar without itil_modules' do
      before(:each) do
        log_in(@agent)
        @account.reload
        @account.features.itil_modules.destroy
        allow_any_instance_of(Itil::CalendarController).to receive(:check_ember_redirect).and_return(false)
      end

      it 'renders error when itil_modules feature is not included' do
        get :index, params: { start_date: month_start, end_date: month_end, module: :itil_changes.to_s, agent_id: @agent.id }, format: :json.to_s
        expect(response).to have_http_status(:forbidden)
      end

      it 'allows oncall calendar when oncall_scheduling is enabled without itil_modules' do
        @account.features.oncall_scheduling.create
        get :index, params: { start_date: month_start, end_date: month_end, module: :itil_changes.to_s, agent_id: @agent.id, type: 'oncall' }, format: :json.to_s
        expect(response).to have_http_status(:ok)
      end
    end

    context 'generate_pdf' do
      before(:each) do
        log_in(@agent)
        allow_any_instance_of(Itil::CalendarController).to receive(:check_ember_redirect).and_return(false)
      end

      it('should accept advanced data hash when change advanced filters is enabled') do
        advanced_data_hash = { 'all' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }]}.to_json
        allow(controller).to receive(:render).and_return('rendered partial content')
        stub_search_response('change', { arg: { planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 3.days)}})
        get(:generate_pdf, params: { module: 'itil_changes', export_type: 'change', filter: 'itil_changes', state_filter: 'created_at', start_date: Time.zone.now, end_date: (Time.zone.now + 2.days), advanced_data_hash: advanced_data_hash })
      end
    end
  end

  describe '#TASKS' do

    context 'default_views' do

      before(:each) do
        log_in(@agent)
        allow_any_instance_of(Itil::CalendarController).to receive(:check_ember_redirect).and_return(false)
        allow_any_instance_of(Itil::ItTask).to(receive(:update_dueby)).and_return(true)
      end

      it 'month_view' do
        title = ticket_task.title
        get :index, params: { start_date: month_start, end_date: month_end, module: :itil_tasks.to_s, agent_id: agent.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

      it 'week_view' do
        title = ticket_task.title
        get :index, params: { start_date: week_start, end_date: week_end, module: :itil_tasks.to_s, agent_id: agent.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

      it 'day_view' do
        title = ticket_task.title
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, agent_id: agent.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

      it 'agent_view' do
        title = ticket_task.title
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, agent_id: agent.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

      it 'group_view' do
        task = create_task({group_id: group.id, taskable_type: ticket.class.name, taskable_id: ticket.id})
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, group_id: group.id }, format: :json.to_s
        response.body.should =~ /#{task.title}/
      end

      it 'with_itil_modules' do
        @account.reload
        @account.features.itil_modules.create
        title = problem_task.title
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, agent_id: agent.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

      it 'without_itil_modules' do
        @account.reload
        @account.features.itil_modules.destroy
        # itil_modules destroy will be happening only on plan downgrade and during that we will be deleting all itil module data.
        # deleting all data will take long time to execute this test case, since we are deleting this associating change alone.
        change = change_task.taskable
        title = change_task.title
        change.destroy
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, agent_id: agent.id }, format: :json.to_s
        response.body.should_not =~ /#{title}/
      end

      context 'with esm account views' do
        it 'should show the month_view' do
          index_params = { start_date: month_start, end_date: month_end, module: :itil_tasks.to_s, agent_id: agent.id }
          allow_any_instance_of(User).to(receive(:privileged_workspaces_groups_by_scope).and_return(all: ({ ws: ([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) })))
          get :index, params: index_params, format: :json.to_s
          expect(response).to have_http_status(:ok)
          expect(response.body).to be_eql('[]')
        end

        it 'should show the month_view empty if privilege is not there without any errors' do
          index_params = { start_date: month_start, end_date: month_end, module: :itil_tasks.to_s, agent_id: agent.id }
          allow_any_instance_of(User).to(receive(:privileged_workspaces_groups_by_scope).and_return(all: ({ ws: nil })))
          get :index, params: index_params, format: :json.to_s
          expect(response).to have_http_status(:ok)
          expect(response.body).to be_eql('[]')
        end
      end

    end

    context 'restricted_users' do
      before(:each) do
        allow_any_instance_of(Itil::CalendarController).to receive(:check_ember_redirect).and_return(false)
        allow_any_instance_of(Itil::ItTask).to(receive(:update_dueby)).and_return(true)
      end

      it 'group_ticket_permission' do
        group_agent.agent_groups.create!(group_id: group.id)
        log_in(group_agent)
        group1 = create_group(@account)
        group_task1 = create_task({group_id: group1.id, taskable_type: ticket.class.name, taskable_id: ticket.id})
        group_task = create_task({group_id: group.id, taskable_type: ticket.class.name, taskable_id: ticket.id})
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, group_id: group.id }, format: :json.to_s
        response.body.should =~ /#{group_task.title}/
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, group_id: group1.id }, format: :json.to_s
        response.body.should_not =~ /#{group_task1.title}/
      end

      it 'assigned_ticket_permission' do
        agent1 = add_agent(@account , {role_ids: ["#{@account.roles.first.id}"]})
        log_in(rest_agent)
        agent_task1 = create_task({owner_id: agent1.id, taskable_type: ticket.class.name, taskable_id: ticket.id})
        agent_task = create_task({owner_id: rest_agent.id, taskable_type: ticket.class.name, taskable_id: ticket.id})
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, agent_id: rest_agent.id.to_s }, format: :json.to_s
        response.body.should =~ /#{agent_task.title}/
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, agent_id: agent1.id.to_s }, format: :json.to_s
        response.body.should_not =~ /#{agent_task1.title}/
      end
    end

    context 'approval delegation default view' do

      before_all do
        @account.reload
        log_in(@agent)
        @account.features.delegate_approvals.create
        @delegator = add_test_agent(@account)
        @delegatee = add_test_agent(@account)
        @delegator.create_delegation(id: '', delegatee_id: @delegatee.id,
                                    notes: Faker::Lorem.paragraphs.to_s,
                                    start_date: Time.zone.now,
                                    end_date: Time.zone.now + 10.days )
      end

      before(:each) do
        log_in(@delegator)
        allow_any_instance_of(Itil::CalendarController).to receive(:check_ember_redirect).and_return(false)
      end

      it 'delegator_month_view' do
        title = "You have delegated approvals to #{@delegatee.name}"
        get :index, params: { start_date: month_start, end_date: month_end, module: :itil_tasks.to_s, agent_id: @delegator.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

      it 'delegator_week_view' do
        title = "You have delegated approvals to #{@delegatee.name}"
        get :index, params: { start_date: week_start, end_date: week_end, module: :itil_tasks.to_s, agent_id: @delegator.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

      it 'delegator_day_view' do
        title = "You have delegated approvals to #{@delegatee.name}"
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, agent_id: @delegator.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

      it 'delegatee_vew' do
        log_in(@delegatee)
        title = "#{@delegator.name} has delegated approvals to You"
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, agent_id: @delegatee.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

      it 'normal_agent_view' do
        log_in(agent)
        title = "#{@delegator.name} has delegated approvals to #{@delegatee.name}"
        get :index, params: { start_date: day_start, end_date: day_end, module: :itil_tasks.to_s, agent_id: @delegatee.id }, format: :json.to_s
        response.body.should =~ /#{title}/
      end

    end
  end

end
