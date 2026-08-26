# frozen_string_literal: true
module ApiFreshbooksTestHelper
  def fb_app_configs(title = 'Freshbooks App')
    {
      'oauth_token' => '01ce44fa7928fbbfe2de885d97ea7d17e9b8e8ce00b3dd40eaa268c087e315ac',
      'refresh_token' => '7ccef5f3dfefbdf848015e4211eefcbfadbd34cc265c6cc205c0f067f60b0394',
      'company_id' => '4348631',
      'token_renewal_date' => '1602806034',
      'freshbooks_note' => ' Freshservice Ticket # {{ticket.id}}',
      'title' => title,
      'account_id' => '6OKplk',
      'app_name' => 'freshbooks'
    }
  end

  def redis_key(old_account = false)
    config_params = {
      app_name: 'freshbooks',
      oauth_token: '01ce44fa7928fbbfe2de885d97ea7d17e9b8e8ce00b3dd40eaa268c087e315ac',
      refresh_token: '7ccef5f3dfefbdf848015e4211eefcbfadbd34cc265c6cc205c0f067f60b0394',
      company_id: '4348631',
      token_renewal_date: '1602806034',
      freshbooks_note: ' Freshservice Ticket # {{ticket.id}}'
    }
    config_params.merge!({ old_account: old_account }) if old_account
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, { account_id: @account.id, provider: 'freshbooks' })
    Redis::KeyValueStore.new(key_spec, config_params.to_json, { group: :integration })
  end

  def install_freshbooks_app
    allow_any_instance_of(Integrations::InstalledApplication).to(receive(:marketplace_app_create).and_return(true))
    @fb_app = FactoryBot.build(:installed_application, 'application_id' => Integrations::Application.find_by(name: 'freshbooks').id, 'account_id' => @account.id, 'configs' => { inputs: fb_app_configs })
    @fb_app.save
    redis_key.set_key
  end

  def destroy_freshbooks_app
    allow_any_instance_of(Integrations::InstalledApplication).to(receive(:marketplace_app_delete).and_return(:true))
    @account.installed_applications.with_name('freshbooks').each { |installed_app| installed_app.destroy }
    kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, { account_id: @account.id, provider: 'freshbooks' }))
    kv_store.group = :integration
    kv_store.remove_key
  end

  def get_ticket_id
    @account.tickets.visible.first.id
  end

  def get_user_id
    @account.users.first.id
  end

  def get_time_sheet
    time_sheet = FactoryBot.build(:time_sheet, user_id: get_user_id, workable_id: get_ticket_id, account_id: @account.id, billable: 1, note: ' ')
    time_sheet.save
    time_sheet
  end

  def get_fb_intg_resource(remote_id = '37707917', local_id = 100)
    intg_res = @fb_app.integrated_resources.build({ remote_integratable_id: remote_id, local_integratable_id: local_id, local_integratable_type: 'Helpdesk::TimeSheet' })
    intg_res.config_data = { time_entry: { client_id: 2149780, project_id: 153125, task_id: 159361, billable: 1 } }
    intg_res.save
    intg_res
  end

  def staff_list_resp
    {
      "response": {
        "result": {
          "per_page": 15,
          "pages": 1,
          "total": 1,
          "page": 1,
          "staff": [
            {
              "fax": "",
              "rate": nil,
              "num_logins": 0,
              "api_token": nil,
              "id": 2194844,
              "note": nil,
              "display_name": "",
              "lname": "",
              "mob_phone": "",
              "last_login": "2016-08-05 10:38:41",
              "home_phone": nil,
              "email": "staff@freshbooks.com",
              "username": "MHzxqDerKq",
              "updated": "2016-08-05 10:38:41",
              "p_province": "",
              "p_city": "",
              "p_code": "",
              "p_country": "",
              "accounting_systemid": "KAG77",
              "bus_phone": "",
              "signup_date": "2016-08-05 10:38:41",
              "language": "en",
              "level": 1,
              "userid": 2194844,
              "p_street2": "",
              "vis_state": 0,
              "fname": "",
              "organization": "",
              "p_street": "",
              "currency_code": nil
            }
          ]
        }
      }
    }
  end

  def clients_list_resp
    {
      "response": {
        "result": {
          "per_page": 15,
          "total": 1,
          "page": 1,
          "clients": [
            {
              "allow_late_notifications": true,
              "s_code": "2011",
              "fax": "",
              "last_activity": nil,
              "num_logins": 0,
              "vat_number": nil,
              "pref_email": true,
              "id": 1831231,
              "direct_link_token": nil,
              "s_province": "NSW",
              "vat_name": nil,
              "lname": "Gates",
              "s_city": "North Sydney",
              "s_street2": "",
              "statement_token": nil,
              "note": nil,
              "mob_phone": "",
              "last_login": nil,
              "home_phone": nil,
              "company_industry": nil,
              "subdomain": nil,
              "email": "will@microsoft.com",
              "username": "aclient",
              "updated": "2016-08-12 14:54:15",
              "p_province": "NSW",
              "p_city": "North Sydney",
              "bus_phone": "0401225226",
              "allow_late_fees": true,
              "p_street": "12 Pacific Highway",
              "company_size": nil,
              "accounting_systemid": "zDmNq",
              "p_code": "2011",
              "signup_date": "2016-03-09 17:42:11",
              "language": "en",
              "level": 0,
              "notified": false,
              "userid": 1831231,
              "p_street2": "",
              "pref_gmail": false,
              "vis_state": 0,
              "s_country": "Australia",
              "s_street": "12 Pacific Highway",
              "fname": "Wyatt",
              "organization": "Microsoft",
              "p_country": "Australia",
              "currency_code": "AUD"
            }
          ],
          "pages": 1
        }
      }
    }
  end

  def tasks_list_resp
    {
      "response": {
        "result": {
          "total": 1,
          "per_page": 15,
          "tasks": [
            {
              "updated": "2017-07-24 09:39:21",
              "description": "",
              "vis_state": 0,
              "rate": {
                "amount": "100.00",
                "code": "CAD"
              },
              "taskid": 159361,
              "billable": true,
              "tname": "Piloting",
              "tdesc": "",
              "id": 159361,
              "name": "Piloting"
            }
          ],
          "page": 1,
          "pages": 1
        }
      }
    }
  end

  def projects_list_resp
   {
    "meta": {
      "per_page": 15,
      "total": 1,
      "page": 1,
      "pages": 1
    },
    "projects": [
      {
        "due_date": "2017-07-31",
        "links": {
          "self": "/service/comments/projects/779597",
          "threads": "/service/comments/projects/779597/threads"
        },
        "fixed_price": "34.00",
        "group": {
          "pending_invitations": [],
          "id": 1177789,
          "members": [
            {
              "first_name": "Brian",
              "last_name": "Wyatt",
              "role": "owner",
              "identity_id": 418859,
              "active": true,
              "company": "Brain Wyatt & Co",
              "id": 1971689,
              "email": "test@example.com"
            }
          ]
        },
        "description": nil,
        "complete": false,
        "title": "My Cool Project",
        "project_type": "fixed_price",
        "budget": 1440000,
        "updated_at": "2017-07-12T15:00:53",
        "sample": false,
        "services": [
          {
            "business_id": 373845,
            "name": "Software as Service",
            "id": 300088
          },
          {
            "business_id": 373845,
            "name": "Baking Pies",
            "id": 873675
          }
        ],
        "rate": nil,
        "internal": false,
        "client_id": 97487,
        "active": true,
        "created_at": "2017-07-12T15:00:53",
        "logged_duration": nil,
        "id": 779597,
        "billing_method": "project_rate"
      }
    ]
  }
  end

  def task_body
    {
      "name": 'Test Task',
      "billable": false,
    }
  end

  def created_task
    {
      "billable_item": {
        "accounting_systemid": 'eOwG7o',
        "billable": false,
        "description": '',
        "id": '2-29694',
        "inventory": nil,
        "name": 'Test Task',
        "objectid": 29694,
        "qty": nil,
        "tax1": 0,
        "tax2": 0,
        "type": 2,
        "unit_cost": {
          "amount": '0.00',
          "code": 'USD'
        },
        "updated": '2022-07-21 02:31:18',
        "vis_state": 0
      }
    }
  end

  def time_entry_body(time_sheet_id)
    {
      "time_entry": {
        "timesheetId": time_sheet_id,
        "is_logged": true,
        "duration": 7200,
        "note": 'Stuff',
        "started_at": "2016-08-16T20:00:00.000Z",
        "client_id": "2149780",
        "project_id": "153125"
      }
    }
  end

  def created_fb_time_entry
    {
      "time_entry": {
        "note": "Stuff",
        "duration": 7200,
        "project_id": 153125,
        "client_id": 2149780,
        "is_logged": true,
        "started_at": "2016-08-16T20:00:00Z",
        "active": true,
        "id": 5100,
        "timer": nil
      }
    }
  end

  def update_time_entry_body(time_sheet_id, note = 'Stuff', duration = 7200)
    {
      "time_entry": {
        "time_entry_id": 37707917,
        "timesheetId": time_sheet_id,
        "hours": duration,
        "note": note,
        "date": Time.zone.now.iso8601,
        "started_at": Time.zone.now.iso8601
      }
    }
  end

  def updated_fb_time_entry
    {
      "time_entry": {
        "note": "Latest note",
        "duration": 9000,
        "project_id": 153125,
        "client_id": 2149780,
        "is_logged": true,
        "started_at": "2016-08-16T20:00:00Z",
        "active": true,
        "id": 37707917,
        "timer": nil
      }
    }
  end
end
