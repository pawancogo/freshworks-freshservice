# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative("#{Solution::Engine.root}/../../spec/support/account_helper")
require_relative("#{Solution::Engine.root}/../../spec/support/ticket_helper")

module Solution
  RSpec.describe CuesController, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(::ControllerTestHelper)
    include(ApiUsersTestHelper)
    include(::AccountHelper)
    include(CuesTestHelper)
    include(::TicketHelper)

    before do
      setup
      stub_private_api
    end

    def wrap_cname(params = {})
      { cue: params }
    end

    def add_knowledge_cue_ticket_source
      return if Account.current.ticket_sources_from_cache.any?(&:knowledge_cue?)
      field = Account.current.ticket_sources.build(visible: true, field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source], value: 'knowledge_cues')
      field.choice_id = TicketConstants::SOURCE_KEYS_BY_TOKEN[:knowledge_cues]
      field.position = (Helpdesk::TicketSource.default_sources.last.position + 1)
      field.default = true
      field.save!
    end

    def create_new_agent(cue_privilege: true, restricted: false)
      user_privilege_list = %w[manage_solutions manage_tickets]
      if cue_privilege
        user_privilege_list.push('publish_solution')
        user_privilege_list.push('view_manage_knowledge_cues')
      end
      role_params = { name: Faker::Name.name, privilege_list: user_privilege_list }
      user_role = create_role(role_params)
      scope = if restricted then
        User::SCOPE_MAPPING_BY_TOKEN['assigned_items']
      else
        User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']
      end
      role_arr = [{ role_id: user_role.id, scope: scope }]
      add_test_agent(@account, user_roles_attributes: role_arr)
    end

    def toggle_knowledge_cue_feature(toggle_type = :enable)
      send("#{toggle_type}_default_feature", :kbase_insights)
      send("#{toggle_type}_default_feature", :kbase_insights_onboard)
    end

    def after_all_block(user: nil, tickets: nil)
      toggle_knowledge_cue_feature(:disable)
      if user.present? then
        user.user_roles.map(&:destroy)
        user.destroy
      end
      tickets.map(&:destroy) if tickets.present?
      User.reset_current
    end

    context 'copilot analytics for cue assignment' do
      before do
        allow(controller).to receive(:check_kbase_insights_feature)
        allow(controller).to receive(:check_privilege).and_return(true)
        @agent = @account.account_managers.first || add_test_agent(@account)
        login_as(@agent)
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(cue_assign_pattern))
      end

      after do
        User.reset_current
      end

      it 'should send copilot analytics' do

        allow(controller).to receive(:validate_params)
        allow(controller).to receive(:build_ticket_object) { controller.instance_variable_set(:@item, double(save_ticket: true)) }
        allow(controller).to receive(:delegator_validation)
        allow(controller).to receive(:save_cue_snapshot_details) do
          controller.instance_variable_set(:@response_data, { cue_snapshot_id: 12345 })
        end

        expect(::Freddy::Instrumentation::KbInsightsHandler).to receive(:new).with(
          params: hash_including(
            event_type: :cue_assigned,
            cue_id: '123'
          )
        ).and_return(double(call: nil))

        post(:assign, construct_params({ id: 123 }, responder_id: @agent.id, description_html: 'test description cue_id - %{CUE_SNAPSHOT_ID}', summary_text: 'keyword1 keyword2'))
        expect(response.status).to eq(200)
      end
    end
  end
end
