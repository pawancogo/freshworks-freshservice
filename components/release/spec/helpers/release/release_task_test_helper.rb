# frozen_string_literal: true
['task_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module Release
  module ReleaseTaskTestHelper
    def create_release_task(params = {})
      test_task = FactoryBot.build(:itil_task,
                                    taskable_id: params[:release_id],
                                    created_at: params[:created_at] || Time.zone.now,
                                    owner_id: params[:owner_id],
                                    account_id: @account.id,
                                    taskable_type: 'Itil::Release',
                                    due_date: Time.zone.now,
                                    title: params[:title] || Faker::Lorem.sentence(word_count: 4),
                                    status: params[:status] || Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                                    description: params[:description] || Faker::Lorem.paragraph)
      test_task.set_ola_policy(true)
      test_task.save
      test_task
    end

    def task_pattern(expected_output = {}, task)
      return nil if expected_output[:body].blank?
      {
        task:{
          id: task.id,
          description: task.description,
          owner_id: expected_output[:owner_id] || task.owner_id,
          created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
          updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
        }
      }
    end
  end
end
