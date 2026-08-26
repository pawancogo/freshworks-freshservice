# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('components/workload/app/controllers/workload/users_controller.rb'))
module Workload
  RSpec.shared_examples 'work_schedule_api' do |workload_enabled, work_schedule_enabled|
    before do
      setup
      Sidekiq::Worker.clear_all
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(workload_enabled)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(work_schedule_enabled)
    end
    def work_schedule
      @work_schedule ||= @account.work_schedules.create(name: Faker::Lorem.word, description: Faker::Lorem.word, business_calendar_id: Account.current.default_business_calendar.id)
    end
    it('create') do
      work_schedule_count = Account.current.work_schedules.count
      post(:create, controller_params({ work_schedule: ({ name: Faker::Lorem.word, description: Faker::Lorem.word, business_calendar_id: Account.current.default_business_calendar.id }) }, false))
      expect((work_schedule_count + 1)).to(eq(Account.current.work_schedules.count))
    end
    it('show') do
      get(:show, controller_params({ id: work_schedule.id }, false))
      assert_response(200)
    end
    it('index') do
      get(:index, controller_params({}, false))
      expect(['work_schedules']).to(eq(parse_response(@response.body).keys))
    end
    it('update') do
      new_description = Faker::Lorem.sentence
      put(:update, controller_params({ work_schedule: ({ description: new_description, members: ({ added: ([User.first.id]) }) }), id: work_schedule.id }, false))
      expect(new_description).to(eq(work_schedule.reload.description))
    end
    it('default work schedule update') do
      new_description = Faker::Lorem.sentence
      put(:update, controller_params({ work_schedule: ({ description: new_description, members: ({ added: ([User.first.id]) }) }), id: Account.current.default_work_schedule.id }, false))
      assert_response(400)
    end
    it('default work schedule update with member addition only') do
      put(:update, controller_params({ work_schedule: ({ members: ({ added: ([User.first.id]) }) }), id: Account.current.default_work_schedule.id }, false))
      assert_response(200)
    end
    it('default work schedule update with member removal') do
      put(:update, controller_params({ work_schedule: ({ members: ({ removed: ([User.first.id]) }) }), id: Account.current.default_work_schedule.id }, false))
      assert_response(400)
    end
    it('default work schedule delete') do
      delete(:destroy, controller_params({ id: Account.current.default_work_schedule.id }, false))
      assert_response(400)
    end
    it('should update deleted users to custom work_schedule id') do
      workschedule = @account.work_schedules.create(
        name: Faker::Lorem.word,
        description: Faker::Lorem.word,
        business_calendar_id: Account.current.default_business_calendar.id,
        is_default: false
      )
      new_description = Faker::Lorem.sentence
      user = @account.all_users.technicians.last
      user.deleted = true
      user.save
      user.reload
      put(:update, controller_params({ work_schedule: ({ description: new_description, members: ({ added: ([user.id]) }) }), id: workschedule.id }, false))
      assert_response(200)
      expect(new_description).to eq(workschedule.reload.description)
      user.reload
      expect(user.work_schedule_id).to eq(workschedule.id)
    ensure
      user.deleted = false
      user.save
    end
    def destroy_test
      new_work_schedule = @account.work_schedules.create(name: Faker::Lorem.word, description: Faker::Lorem.word, business_calendar_id: Account.current.default_business_calendar.id)
      delete(:destroy, controller_params({ id: new_work_schedule.id }, false))
      assert_response(204)
    end
    def members_test
      get(:members, controller_params({ id: work_schedule.id, params: ({ type: 'agents' }) }, false))
      assert_response(200)
    end
  end

  RSpec.describe WorkSchedulesController, type: :controller, v2_controller: true do
    routes { Workload::Engine.routes }
    describe 'Work Schedule API' do

      context 'when workload is disabled and schedule is enabled' do
        it_behaves_like 'work_schedule_api', false, true
      end

      context 'when workload is enabled and schedule is enabled' do
        it_behaves_like 'work_schedule_api', true, true
      end

      context 'when workload is disabled and schedule is disabled' do
        before(:each) do
          setup
          @work_schedule ||= @account.work_schedules.create(name: Faker::Lorem.word, description: Faker::Lorem.word, business_calendar_id: Account.current.default_business_calendar.id)
          allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:work_schedule_enabled?).and_return(false)

        end
        it('create') do
          post(:create, controller_params({ work_schedule: ({ name: Faker::Lorem.word, description: Faker::Lorem.word, business_calendar_id: Account.current.default_business_calendar.id }) }, false))
          assert_response(404)
        end
        it('show') do
          get(:show, controller_params({ id: @work_schedule.id }, false))
          assert_response(404)
        end
        it('update') do
          new_description = Faker::Lorem.sentence
          put(:update, controller_params({ work_schedule: ({ description: new_description, members: ({ added: ([User.first.id]) }) }), id: @work_schedule.id }, false))
          assert_response(404)
        end
      end
    end

    describe 'whitelisted_users' do
      it 'should not contain deactivated user' do
        user = Account.current.all_users.technicians.first
        user.deleted = true
        user.save
        user.reload
        user_ids = [user.id]
        controller = described_class.new
        expect(controller.send(:whitelisted_users, user_ids)).not_to include(user)
      ensure
        user.deleted = false
        user.save
      end
    end
  end
end
