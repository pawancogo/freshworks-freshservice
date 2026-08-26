# frozen_string_literal: true
require_relative 'workspace_test_helper.rb'
module BusinessCalendarsHelper
  include WorkspaceTestHelper

  CENTRAL_FIELDS = %i[business_hours_data business_time_data condition_data created_at created_by deleted description holiday_data id is_default name position time_zone updated_at updated_by version workspace_id]
  public_constant :CENTRAL_FIELDS

  def delete_all_business_calendar_except_default
    default_calendar = Account.current.business_calendar.find_by(name: 'Default')
    Account.current.business_calendar.where.not(id: default_calendar.id).destroy_all
  end

  def create_business_calendar(params = {})
    business_calendar = build_business_calendar(params)
    business_calendar.save(validate: false)
    business_calendar
  end

  def build_business_calendar(params = {})
    account = params[:account] || @account
    FactoryBot.build(:business_calendars, business_calendar_params(params).merge({ account_id: account.id }))
  end

  def build_complete_business_calendar(params = {})
    account = params[:account] || @account
    additional_params = {
      account_id: account.id,
      deleted: false,
      created_by: @agent.id,
      updated_by: @agent.id,
      is_default: false,
      position: 1,
      version: 1,
      condition_data: { 'all' => nil }.to_json
    }
    FactoryBot.build_stubbed(:business_calendars, business_calendar_params(params).merge(additional_params))
  end

  def business_calendar_params(params = {})
    {}.tap do |hash|
      hash[:name] = params[:name] || "created by #{Faker::Name.name}"
      hash[:description] = params[:description] || Faker::Lorem.sentence(word_count: 2)
      hash[:workspace_id] = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      hash[:condition_data] = params[:condition_data] if params[:condition_data]
      hash[:business_time_data] = params[:business_time_data] || business_time_params(params)
      hash[:holiday_data] = params[:holiday_data] || [['Jan 26', 'Republic Day'], ['Aug 15', 'Independence Day']]
      hash[:time_zone] = params[:time_zone] || 'Chennai'
    end
  end

  def business_time_params(params)
    { working_hours: params[:working_hours] ||
      { 1 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
        2 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
        3 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
        4 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
        5 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' } },
      weekdays: params[:weekdays] || [1, 2, 3, 4, 5],
      fullweek: params[:fullweek] || false
    }
  end

  def esm_before
    allow(@controller).to(receive(:check_privilege).and_return(true))

    if Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).blank?
      RedisDisplayId.reset(Redis::RedisKeys.key(:workspace_display_id, Account.current.id))
      create_workspace({ primary: false, template_type: Workspace::TEMPLATE_TYPE[:global] })
    end
    @primary_ws = @account.workspaces.primary_workspace ? @account.workspaces.primary_workspace : create_workspace({ primary: true, template_type: Workspace::TEMPLATE_TYPE[:it] })
    @primary_ws.make_current
  end

  def business_calendar_index_pattern(bc_array)
    bc_list = []
    bc_array.each do |bc|
      bc_list << business_calendar_pattern(bc)[:business_hours]
    end
    {
      business_hours: bc_list
    }
  end

  def business_calendar_pattern(business_calendar)
  {
    business_hours: {
      id: business_calendar.id,
      name: business_calendar.name,
      description: business_calendar.description,
      is_default: business_calendar.is_default,
      time_zone: business_calendar.time_zone,
      service_desk_hours: business_calendar.working_hours({ api_v2: true}),
      list_of_holidays: business_calendar.holidays(nil, { api_v2: true}),
      created_at: business_calendar.created_at || %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      updated_at: business_calendar.updated_at || %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      workspace_id: business_calendar.workspace_id
    }
  }
  end
end
