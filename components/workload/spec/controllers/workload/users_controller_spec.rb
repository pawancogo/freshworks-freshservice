require 'spec_helper'
require(Rails.root.join("components/workload/app/controllers/workload/users_controller.rb"))
module Workload
  RSpec.describe UsersController, type: :controller, v2_controller: true do
    routes { Workload::Engine.routes }
    before do
      setup
      Sidekiq::Worker.clear_all
      common_setup
    end
    def common_setup
      admin_abilities = @account.roles.find_by(:name => "Account Admin").abilities
      privilege = Role.privileges_mask(admin_abilities).to_s
      @agent ||= add_new_user(@account, :active => true, :privileges_adv => ({ :gl => privilege, :all_g => "0", :spec_g => "0", :res => "0" }))
    end
    it('itil_tasks_count') do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true) unless Account.current.workload_management_enabled?
      get(:assignment_metrics, controller_params(id: @agent.id, entity_type: 'tasks'))
      assert_response(200)
    end
    it('assignment metrics invalid user id') do
      unless Account.current.workload_management_enabled? then
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      end
      get(:assignment_metrics, controller_params(id: -1))
      assert_response(404)
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
    end
    it('assignment metrics without wlm') do
      if Account.current.workload_management_enabled? then
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
      end
      get(:assignment_metrics, controller_params(id: @agent.id))
      assert_response(404)
    end
    it('assignment metrics with not permitted member') do
      unless Account.current.workload_management_enabled? then
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      end
      user = add_new_user(@account)
      get(:assignment_metrics, controller_params(:id => user.id))
      assert_response(403)
    end
  end
end
