# frozen_string_literal: true
require Rails.root.join('spec/support/business_calendars_helper.rb')

module ApplicationWidgetTestHelper
  include HashUtil
  include ::BusinessCalendarsHelper

  def invalid_response
    { 'description' => 'Validation failed', 'errors' => [{'field' => 'app_name', 'message' => "It should be one of these values: 'freshbooks,harvest,workflow_max,quickbooks,jira,office365,pivotal_tracker,pagerduty,sugarcrm,logmein,salesforce,bomgar,sfb,cti'", 'code' => 'invalid_value'}] }
  end

  def missing_params_response(param_key)
    { "description" => "Validation failed", "errors" => [{"field" => param_key, "message" => "It should be of type Positive Integer", "code" => "invalid_value"}] }
  end

  def multi_missing_response
    {
      "description" => "Validation failed",
      "errors" => [
        {"field" => "module_id", "message" => "It should be of type Positive Integer", "code" => "invalid_value"},
        {"field" => "item_id", "message" => "It should be of type Positive Integer", "code" => "invalid_value"}
      ]
    }
  end

  def app_not_found_response
    { 'message' => 'app_not_found' }
  end

  def item_not_found_response
    { "description" => "Validation failed", "errors" => [{"field" => "no_item", "message" => "item_not_found", "code" => "invalid_value"}]}
  end

  def invalid_item_id_response
    {"description" => "Validation failed", "errors" => [{"field" => "item_id", "message" => "It should be of type Positive Integer", "code" => "invalid_value"}]}
  end

  def exception_response
    { 'message' => 'Something went wrong. Please try again later.' }
  end

  def invalid_page_key(valid_page_keys)
    { 'description' => 'Validation failed', 'errors' => [{ 'field' => 'page_key', 'message' => "It should be one of these values: '#{valid_page_keys}'", 'code' => 'invalid_value' }] }
  end

  def update_model_params_hash(restricted = false)
    agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
    if restricted
      create_role({ name: 'Restricted problem role', privilege_list: agent.abilities - [:view_problems] } )
      agent = add_test_agent(@account, role: Role.find_by(name: 'Restricted problem role').id)
    end
    agent.make_current
    unless @account.default_business_calendar
      bc = create_business_calendar
      bc.update(is_default: true, account_id: @account.id, time_zone: 'UTC')
      @account.reload
    end
    @update_group ||= create_group_with_agents(@account, agent_list: [agent.id])
    { responder_id: agent.id, group_id: @update_group.id, department_id: 1 }
  end

  def get_jira_app(account)
    application = Integrations::Application.find_by(name: 'jira')
    unless application.present?
      application = FactoryBot.build(:application, name: 'jira',
        display_name: 'jira',
        listing_order: 5,
        options: {},
        application_type: 'jira')
      application.save(validate: false)
    end
    app = account.installed_applications.with_name('jira').first
    app.present? ? app : create_jira_application(account)
  end

  def jira_configs
    {
      inputs: {
        "title" => "Atlassian Jira",
        "domain" => "https://freshbugs.atlassian.net",
        "username" => "admin@freshbugs.com",
        "jira_note" => "rspec Testing Ticket",
        "jira_status_sync" => "update_status_in_fd",
        status: {
          ticket_mapping: {
            "2" => "To Do",
            "3" => "Selected for Development",
            "4" => "Dev in progress",
            "5" => "Done"
          }
        },
        "password" => "m4Y1idfY/99TpQVQpo6y8KC6mAaP+mees/MQCNxRJCezwxtxO6yjYHNmJtor
          PlJ3xafcTOT3l4sXrJ5uqxl85bM6HXfwd1AYzGNHHrdOiUsnDhRmRfQsfXbz
          xcaQscfYFGco1opOd7wB0XeF+uu/o7d2mkIRbHbhN7TUZjy5Bc73linihfQw
          mjuWjby6z9NI4dHamIOQKovmsVehesGC/GNt12nMa3mAqiQU/5c9Ts7UUasy
          hszbVMUN7mc43LuPVObyl1qJcuko9bXV1Jq24AME5bL4tVpvBBxeDbOdz+DN
          AcAh9xnkcJAXQpngSAQceIs418ixUoBrqcK2A387Pg==",
        "auth_key" => digest_hash("https://freshbugs.atlassian.net" + Time.now.to_s),
        "customFieldId" => "customfield_10041"
      }
  }
  end

  def create_jira_application(account)
    application = Integrations::Application.find_by(name: 'jira')
    installed_application = FactoryBot.build(:installed_application, "application_id" => application.id, "account_id" => account.id, "configs" => jira_configs)
    installed_application.save(validate: false)
    installed_application
  end

  def create_intg_resource(jira_app, item_id, remote_id = 'AI-100', module_type = 'Helpdesk::Ticket')
    intg_res = jira_app.integrated_resources.build({ remote_integratable_id: remote_id,
      local_integratable_id: item_id,
      local_integratable_type: module_type })
    intg_res.save!
    intg_res
  end

  def get_logmein_app(account)
    application = Integrations::Application.find_by(name: 'logmein')
    unless application.present?
      application = FactoryBot.build(:application, name: 'logmein',
        display_name: 'logmein',
        listing_order: 10,
        options: {},
        application_type: 'logmein')
      application.save(validate: false)
    end
    app = account.installed_applications.with_name('logmein').first
    app.present? ? app : create_logmein_application(account)
  end

  def create_logmein_application(account)
    installing_application = Integrations::Application.find_by(name: 'logmein')
    installed_application = Integrations::InstalledApplication.new()
    installed_application.application = installing_application
    installed_application.account = account
    app_param = { title: 'LogMeIn Rescue', company_id: 'sample@freshdesk.com', password: 'test' }
    installed_application.set_configs app_param
    installed_application.save(validate: false)
    installed_application
  end

  def get_pagerduty_app(account)
    application = Integrations::Application.find_by(name: 'pagerduty')
    if application.blank?
      application = FactoryBot.build(:application, name: 'pagerduty',
        display_name: 'pagerduty',
        listing_order: 21,
        options: {},
        application_type: 'pagerduty')
      application.save(validate: false)
    end
    app = account.installed_applications.with_name('pagerduty').first
    app.presence || create_pagerduty_application(account)
  end

  def create_pagerduty_application(account)
    installing_application = Integrations::Application.find_by(name: 'pagerduty')
    installed_application = Integrations::InstalledApplication.new()
    installed_application.application = installing_application
    installed_application.account = account
    app_param = { auth_key: 'UqD3550abVBasoksdf00q9wf.dA45', api_key: 'test1234', webhook_v2: 'true' } # pragma: allowlist secret
    installed_application.set_configs app_param
    installed_application.save(validate: false)
    installed_application
  end

  def get_sugarcrm_app(account)
    app = account.installed_applications.with_name('sugarcrm').first
    app.present? ? app : create_sugarcrm_application(account)
  end

  def create_sugarcrm_application(account)
    application = Integrations::Application.find_by(name: 'sugarcrm')
    unless application.present?
      application = FactoryBot.build(:application, name: 'sugarcrm',
        display_name: 'sugarcrm',
        listing_order: 7,
        options: {},
        application_type: 'sugarcrm')
      application.save(validate: false)
    end
    installed_app_config_options = {
      inputs: {
        'domain' => 'https://freshdeskdemo01.demo.sugarcrm.com', 'username' => 'admin', 'password' => '839ba8d071c895fa34fee16d75c67634', 'session_id' => 'g5fl5dikv2otme2hh3o05taee5' # pragma: allowlist secret
      }
    }
    sugarcrm_installed_app = FactoryBot.build(:installed_application, "application_id" => application.id, "account_id" => account.id, "configs" => installed_app_config_options)
    allow_any_instance_of(Integrations::InstalledApplication).to(receive(:marketplace_app_create).and_return(true))
    sugarcrm_installed_app.save(validate: false)
    sugarcrm_installed_app
  end

  def get_harvest_app(account)
    app = account.installed_applications.with_name('harvest').first
    app.present? ? app : create_harvest_application(account)
  end

  def create_harvest_application(account)
    application = Integrations::Application.find_by(name: 'harvest')
    unless application.present?
      application = FactoryBot.build(:application, name: 'harvest',
        display_name: 'harvest',
        listing_order: 3,
        options: {},
        application_type: 'harvest')
      application.save(validate: false)
    end
    installed_app_config_options = { inputs: { 'domain' => "stagingfs.harvestapp.com" } }
    harvest_installed_app = FactoryBot.build(:installed_application, "application_id" => application.id, "account_id" => account.id, "configs" => installed_app_config_options)
    allow_any_instance_of(Integrations::InstalledApplication).to(receive(:marketplace_app_create).and_return(true))
    harvest_installed_app.save(validate: false)
    harvest_installed_app
  end

  def get_pivotal_tracker_app(account)
    app = account.installed_applications.with_name('pivotal_tracker').first
    app.present? ? app : create_piv_tracker_application(account)
  end

  def create_piv_tracker_application(account)
    application = Integrations::Application.find_by(name: 'pivotal_tracker')
    unless application.present?
      application = FactoryBot.build(:application, name: 'pivotal_tracker',
        display_name: 'pivotal_tracker',
        listing_order: 15,
        options: {},
        application_type: 'pivotal_tracker')
      application.save(validate: false)
    end
    installed_app_config_options = { inputs: { 'pivotal_update' => "1", "webhooks_applicationid" => ["2091855"] } }
    piv_tracker_installed_app = FactoryBot.build(:installed_application, "application_id" => application.id, "account_id" => account.id, "configs" => installed_app_config_options)
    allow_any_instance_of(Integrations::InstalledApplication).to(receive(:marketplace_app_create).and_return(true))
    piv_tracker_installed_app.save(validate: false)
    piv_tracker_installed_app
  end

  def jira_widget_hash(account, item, jira_app, intg_res)
    {
      "widget_data" => {
        "account_id" => account.id,
        "user_id" => item.responder.id,
        "user_email" => item.responder.email,
        "item_info" => {
          "id" => item.id,
          "display_id" => item.display_id,
          "subject" => item.subject,
          "requester" => {
            "id" => item.requester.id,
            "name" => item.requester.name,
            "email" => item.requester.email
          },
          "responder" => {
            "id" => item.responder.id,
            "name" => item.responder.name,
            "email" => item.responder.email
          }
        },
        "app_info" => {
          "installed_application_id" => jira_app.id,
          "application" => {
            "id" => jira_app.application.id,
            "name" => jira_app.application.name
          },
          "integrated_resources" => [{
            'id' => intg_res.id,
            'remote_integratable_id' => intg_res.remote_integratable_id,
            'local_integratable_id' => intg_res.local_integratable_id,
            'local_integratable_type' => intg_res.local_integratable_type,
            'installed_application_id' => intg_res.installed_application_id
          }],
          'configs' => {
            'title' => jira_app.configs[:inputs]['title'],
            'domain' => jira_app.configs[:inputs]['domain'],
            'username' => jira_app.configs[:inputs]['username'],
            'jira_note' => Liquid::Template.parse(jira_app.configs[:inputs]['jira_note']).render('item' => item),
            'customFieldId' => jira_app.configs[:inputs]['customFieldId']
          }
        }
      }
    }
  end

  def logmein_widget_hash(account, item, logmein_app)
    {
      "widget_data" => {
        "account_id" => account.id,
        "user_id" => item.responder.id,
        "user_email" => item.responder.email,
          "item_info" => {
          "id" => item.id,
          "display_id" => item.display_id,
          "subject" => item.subject,
          "requester" => {
            "id" => item.requester.id,
            "name" => item.requester.name,
            "email" => item.requester.email
          },
          "responder" => {
            "id" => item.responder.id,
            "name" => item.responder.name,
            "email" => item.responder.email
          }
        },
        "app_info" => {
          "installed_application_id" => logmein_app.id,
          "application" => {
            "id" => logmein_app.application.id,
            "name" => logmein_app.application.name
          },
          "configs" => {
            "secret" => digest_hash(((DateTime.now.to_f * 1000).to_i).to_s),
            "pincode" => nil,
            "pinTime" => nil,
            "ssoId" => item.responder.email,
            "authcode" => nil
          },
          "integrated_resources" => nil
        }
      }
    }
  end

  def pagerduty_widget_hash(account, item, logmein_app)
    widget_data = {
      'account_id' => account.id,
      'user_id' => item.responder.id,
      'user_email' => item.responder.email,
      'item_info' => {
        'id' => item.id,
        'display_id' => item.display_id,
        'subject' => item.subject,
        'requester' => {
          'id' => item.requester.id,
          'name' => item.requester.name,
          'email' => item.requester.email
        },
        'responder' => {
          'id' => item.responder.id,
          'name' => item.responder.name,
          'email' => item.responder.email
        }
      }
    }
    { 'widget_data' => widget_data.merge!(get_app_info(logmein_app)) }
  end

  def get_app_info(app)
    {
      'app_info' => {
        'installed_application_id' => app.id,
        'application' => {
          'id' => app.application.id,
          'name' => app.application.name
        },
        'configs' => {},
        'integrated_resources' => nil
      }
    }
  end

  def sugarcrm_widget_hash(account, item, sugarcrm_app)
    {
      "widget_data" => {
        "account_id" => account.id,
        "user_id" => item.responder.id,
        "user_email" => item.responder.email,
          "item_info" => {
            "id" => item.id,
            "display_id" => item.display_id,
            "subject" => item.subject,
            "requester" => {
              "id" => item.requester.id,
              "name" => item.requester.name,
              "email" => item.requester.email
            },
            "responder" => {
              "id" => item.responder.id,
              "name" => item.responder.name,
              "email" => item.responder.email
            }
          },
          "app_info" => {
            "installed_application_id" => sugarcrm_app.id,
            "application" => {
              "id" => sugarcrm_app.application.id,
              "name" => sugarcrm_app.application.name
            },
            "configs" => {
              "domain" => 'https://freshdeskdemo01.demo.sugarcrm.com'
            },
            "integrated_resources" => nil
          }
      }
    }
  end

  def harvest_widget_hash(account, item, harvest_app)
    {
      "widget_data" => {
        "account_id" => account.id,
        "user_id" => item.responder.id,
        "user_email" => item.responder.email,
        "item_info" => {
          "id" => item.id,
          "display_id" => item.display_id,
          "subject" => item.subject,
          "requester" => {
            "id" => item.requester.id,
            "name" => item.requester.name,
            "email" => item.requester.email
          },
          "responder" => {
            "id" => item.responder.id,
            "name" => item.responder.name,
            "email" => item.responder.email
          }
        },
        "app_info" => {
          "installed_application_id" => harvest_app.id,
          "application" => {
            "id" => harvest_app.application.id,
            "name" => harvest_app.application.name
          },
          'integrated_resources' => nil,
          "configs" => {
            'domain' => 'stagingfs.harvestapp.com',
            'harvest_note' => ''
          }
        }
      }
    }
  end

  def pivotal_tracker_widget_hash(account, item, app)
    {
      "widget_data" => {
        "account_id" => account.id,
        "user_id" => item.responder.id,
        "user_email" => item.responder.email,
        "item_info" => {
          "id" => item.id,
          "display_id" => item.display_id,
          "subject" => item.subject,
          "requester" => {
            "id" => item.requester.id,
            "name" => item.requester.name,
            "email" => item.requester.email
          },
          "responder" => {
            "id" => item.responder.id,
            "name" => item.responder.name,
            "email" => item.responder.email
          }
        },
        "app_info" => {
          "installed_application_id" => app.id,
          "application" => {
            "id" => app.application.id,
            "name" => app.application.name
          },
          "configs" => { 'pivotal_update' => "1", "webhooks_applicationid" => ["2091855"] },
          "integrated_resources" => nil
        }
      }
    }
  end

  def widget_apps_list_hash account, page_key = :ticket_details
    page_list = ApiIntegrations::WidgetConstants::WIDGET_APPS_LIST[page_key].map(&:to_sym) & account.installed_apps_hash.keys
    { 'widget_data' => { 'native_apps_list' => page_list.map(&:to_s) } }
  end

  def get_office365_app(account, options = {})
    application = Integrations::Application.find_by(name: 'office365')
    if application.blank?
      application = FactoryBot.build(:application, name: 'office365',
        display_name: 'Office 365 Calendar',
        listing_order: 35,
        options: {
          direct_install: true,
          edit_url: '/integrations/office_calendar/edit',
          oauth_url: '/auth/office365?origin=id%3D{{account_id}}%26portal_id%3D{{portal_id}}%26user_id%3D{{user_id}}'
         },
        application_type: 'office365')
      application.save(validate: false)
    end
    app = account.installed_applications.with_name('office365').first
    app.presence ? app : create_office365_application(account, options)
  end

  def office_configs(options)
    {
      inputs: {
        'allow_task' => '1',
        'allow_changes' => '1',
        'allow_project_task' => '1',
        'cab_meetings' => '1',
        'allow_problems' => '1',
        'allow_releases' => '1',
        'allow_tickets' => '1',
        'allow_schedule_meeting' => (options[:allow_schedule_meeting] == false) ? '0' : '1',
        'use_wlm_dates' => '0'
    }
  }
  end

  def create_office365_application(account, options)
    application = Integrations::Application.find_by(name: 'office365')
    installed_application = FactoryBot.build(:installed_application, 'application_id' => application.id, 'account_id' => account.id, 'configs' => office_configs(options))
    installed_application.save(validate: false)
    installed_application
  end

  def office_widget_hash(account, item, office_app, intg_res, options = {})
    {
      'widget_data' => {
        'account_id' => account.id,
        'user_id' => item.responder.id,
        'user_email' => item.responder.email,
        'item_info' => {
          'id' => item.id,
          'display_id' => item.display_id,
          'subject' => item.subject,
          'requester' => {
            'id' => item.requester.id,
            'name' => item.requester.name,
            'email' => item.requester.email
          },
          'responder' => {
            'id' => item.responder.id,
            'name' => item.responder.name,
            'email' => item.responder.email
          }
        },
        'app_info' => app_info_hash(office_app, intg_res, options)
      }
    }
  end

  def app_info_hash(office_app, intg_res, options)
    {
      'installed_application_id' => office_app.id,
      'application' => {
        'id' => office_app.application.id,
        'name' => office_app.application.name
      },
      'configs' => {
        'allow_schedule_meeting' => (options[:allow_schedule_meeting] == false) ? '0' : '1'
      },
      'integrated_resources' => [{
        'id' => intg_res.id,
        'remote_integratable_id' => intg_res.remote_integratable_id,
        'local_integratable_id' => intg_res.local_integratable_id,
        'local_integratable_type' => intg_res.local_integratable_type,
        'installed_application_id' => intg_res.installed_application_id
      }]
    }
  end
end
