# frozen_string_literal: true
module Change
  module ChangeWindowsTestHelper
    def create_change_event(params = {})
      change_event = FactoryBot.build(:itil_change_event,
                                       account_id: @account.id,
                                       event_type: Itil::ChangeEvent::EVENT_TYPES[params[:type]] || Itil::ChangeEvent::EVENT_TYPES[:maintenance_window],
                                       additional_info: params[:additional_info] || nil,
                                       reminder_info: params[:reminder_info] || {meeting_reminder:{ subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph }},
                                       criteria: params[:change_event ] ? params[:change_event ][:criteria] : nil

      )
      change_event.save
      change_event
    end
    def create_change_window(params = {})
      change_event = create_change_event(params)
      change_window = FactoryBot.build(:itil_change_window,
                                        name: Faker::Lorem.words(number: 10).join(' '),
                                        description: Faker::Lorem.paragraph,
                                        start_time:  params[:start_time] || Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'),
                                        end_time:  params[:end_time] || (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'),
                                        account_id: @account.id,
                                        change_event_id: params[:change_event_id] || change_event.id,
                                        last_updated_by: params[:last_updated_by] || @account.users.first.id,
                                        user_list: params[:user_list] || nil,
                                        workspace_id: params[:workspace_id] || nil,
                                        status_page_ref_id: params[:status_page_ref_id] || nil,
                                        alert_suppression: params[:alert_suppression] || nil

      )
      change_window.save
      change_window
    end

   def maintenance_window_pattern(expected_output = {}, change_window)
    {
      maintenance_window: {
        id: expected_output[:id] || change_window.id,
        name: expected_output[:name] || nil,
        description: expected_output[:description] || nil,
        start_time: expected_output[:start_time],
        end_time: expected_output[:end_time],
        locked: expected_output[:locked] || change_window.locked,
        workspace_id: expected_output[:workspace_id] || change_window.workspace_id,
        created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        alert_suppression: expected_output.fetch(:alert_suppression) { change_window.alert_suppression? }
      }
    }
  end

  def blackout_window_pattern(expected_output = {}, change_window)
    {
      blackout_window: {
        id: expected_output[:id] || change_window.id,
        name: expected_output[:name] || nil,
        description: expected_output[:description] || nil,
        start_time: expected_output[:start_time],
        end_time: expected_output[:end_time],
        locked: expected_output[:locked] || change_window.locked,
        workspace_id: expected_output[:workspace_id] || change_window.workspace_id,
        created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        alert_suppression: expected_output.fetch(:alert_suppression) { change_window.alert_suppression? }
      }
    }
  end

  def cab_meeting_pattern(expected_output = {}, change_window)
    {
        cab_meeting: {
            id: expected_output[:id] || change_window.id,
            name: expected_output[:name] || nil,
            description: expected_output[:description] || nil,
            start_time: expected_output[:start_time],
            end_time: expected_output[:end_time],
            locked: expected_output[:locked] || change_window.locked,
            workspace_id: expected_output[:workspace_id] || change_window.workspace_id,
            alert_suppression: expected_output.fetch(:alert_suppression) { change_window.alert_suppression? },
            created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
            updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
        }
    }
  end

  def create_cab_meeting
    change_event = FactoryBot.build(:itil_change_event,
                                     account_id: @account.id,
                                     event_type: Itil::ChangeEvent::EVENT_TYPES[:cab_meeting],
                                     reminder_info: {meeting_reminder: { subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph }},
                                     criteria: nil,
                                     )
    change_event.save
    change_window = FactoryBot.build(:itil_change_window,
                                      account_id: @account.id,
                                      name: Faker::Lorem.words(number: 10).join(" "),
                                      description: Faker::Lorem.paragraph,
                                      change_event_id: change_event.id,
                                      start_time: Time.zone.now,
                                      end_time: Time.zone.now + 1.hour,
                                      locked: 0,
                                      last_updated_by: @account.users.first.id
                                      )
    change_window.save
    change_window
  end
  end
end
