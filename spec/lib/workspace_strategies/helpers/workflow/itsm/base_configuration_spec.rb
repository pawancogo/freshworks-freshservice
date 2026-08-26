# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration do
  include TicketHelper
  include Catalog::ItemHelper
  include EmailConfigsHelper
  include Cmdb::CmdbTestHelper

  let(:itsm_base_configuration) { described_class }

  let(:any) { ['--', 'Any'] }

  let(:none) { ['', 'None'] }

  describe '#allowed keys' do
    it 'should return the itsm base configuration allowed keys' do
      expect(itsm_base_configuration.send(:allowed_keys)).to match_array(%i(workspace_data lookup_init_data department_event_options job_title_filter_options location_filter_options
              requester_group_filter_options department_filter_options entity_meta_data workspace_info agent_group workspace_filters
              send_email_to_choices sharer_choices lookup_restriction? application_user reply_emails department_list catalog_items approval_options
              job_titles locations requester_group_choices itil_placeholders? source_type_list fetch_from_email set_requester_config set_request_for_config stage_change_event_config translate_requester_text user_belongs_to_scope?
              can_populate_value? catalog_items_filter catalog_categories_filter all_catalog_items
      ))
    end
  end

  describe '#itsm_workspace_data' do
    it '#should return false' do
      expect(itsm_base_configuration.send(:itsm_workspace_data)).to be_falsey
    end
  end

  describe '#itsm_lookup_init_data' do
    before do
      @location = @account.cmdb_locations.create(name: 'test_loc1')
      @location_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    end
    it '#should fetch lookup field meta data for locations' do
      wf_values = [@location.id]
      lookup_init_data = itsm_base_configuration.send(:itsm_lookup_init_data, lf_field: @location_lf, module_name: :ticket, wf_values: wf_values, any: [])
      expect(lookup_init_data[0][:id]).to eq(@location.id)
      expect(lookup_init_data[0][:name]).to eq(@location.name)
    end

    it '#should fetch lookup field meta with any case' do
      wf_values = [@location.id, '--']
      lookup_init_data = itsm_base_configuration.send(:itsm_lookup_init_data, lf_field: @location_lf, module_name: :ticket, wf_values: wf_values, any: any)
      expect(lookup_init_data.size).to eq(2)
      expect(lookup_init_data[1][:id]).to eq('--')
      expect(lookup_init_data[1][:name]).to eq('Any')
    end

    it '#should return empty array if lookup match not found' do
      wf_values = [Faker::Number.number(digits: 10)]
      expect(itsm_base_configuration.send(:itsm_lookup_init_data, lf_field: @location_lf, module_name: :ticket, wf_values: wf_values, any: any)).to be_blank
    end
  end

  describe '#itsm_department_event_options' do
    before do
      @department1 = @account.departments.create(name: Faker::Name.name)
      @department2 = @account.departments.create(name: Faker::Name.name)
      @department_list_choices = WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration.fetch('department_list')
    end

    it '#should should return event node department object' do
      allow(::Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:features_included?).with(:msp_plugin).and_return(false)
      department_event_options = itsm_base_configuration.send(:itsm_department_event_options, department_list_choices: @department_list_choices, any: any, none: none)
      expect(department_event_options[0]).to eq(:department_id_value)
      expect(department_event_options[1]).to eq(I18n.t('observer_events.department_is_updated'))
      expect(department_event_options[2]).to eq(:dropdown)
      expect(department_event_options[3]).to eq([any, none].concat(@department_list_choices))
      expect(department_event_options[4]).to eq(2)
    end

    it '#should return event node with label as Company is updated when account has msp_plugin feature' do
      allow(::Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:features_included?).with(:msp_plugin).and_return(true)
      department_event_options = itsm_base_configuration.send(:itsm_department_event_options, department_list_choices: @department_list_choices, any: any, none: none)
      expect(department_event_options[0]).to eq(:department_id_value)
      expect(department_event_options[1]).to eq(I18n.t('observer_events.company_is_updated'))
    end
  end

  describe '#itsm_job_title_filter_options' do
    before do
      @job_title_choices = WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration.fetch('job_titles')
    end

    it '#should return job title options' do
      job_title_filter = itsm_base_configuration.send(:itsm_job_title_filter_options, @job_title_choices)
      expect(job_title_filter[:domtype]).to eq(:multiple_select)
      expect(job_title_filter[:operatortype]).to eq(:text_with_list)
      expect(job_title_filter[:choices]).to eq(@job_title_choices)
    end
  end

  describe '#itsm_location_filter_options' do
    before do
      @location_choices = WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration.fetch('locations')
    end

    it '#should return location filter options' do
      location_filter = itsm_base_configuration.send(:itsm_location_filter_options, @location_choices)
      expect(location_filter[:domtype]).to eq(:dropdown_with_cls)
      expect(location_filter[:operatortype]).to eq(:multi_select_belongs_to)
      expect(location_filter[:choices]).to eq(@location_choices)
    end
  end

  describe '#itsm_requester_group_filter_options' do
    before do
      @requester_groups_choices = WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration.fetch('requester_group_choices')
    end

    it '#should return requester group filter options' do
      requester_group_filter = itsm_base_configuration.send(:itsm_requester_group_filter_options, @requester_groups_choices)
      expect(requester_group_filter[:domtype]).to eq(:dropdown)
      expect(requester_group_filter[:operatortype]).to eq(:multi_dropdown)
      expect(requester_group_filter[:choices]).to eq(@requester_groups_choices)
    end
  end

  describe '#itsm_department_filter_options' do
    before do
      @department_list_choices = WorkspaceStrategies::Helpers::Workflow::Itsm::BaseConfiguration.fetch('department_list')
    end

    it '#should return filter node department object without department_search_enabled?' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(false)
      expect(itsm_base_configuration).to receive(:default_department_filter).and_call_original
      expect(itsm_base_configuration).to receive(:dep_hash).and_call_original
      department_filter = itsm_base_configuration.send(:itsm_department_filter_options, @department_list_choices)
      expect(department_filter[:name]).to eq(:department_name)
      expect(department_filter[:value]).to eq('Department Name')
      expect(department_filter[:operatortype]).to eq(:multi_select_text)
      expect(department_filter[:domtype]).to eq(:multiple_select)
      expect(department_filter[:choices]).to eq(@department_list_choices)
    end

    it '#should return filter node department object with department_search_enabled & msp_enabled?' do
      allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      expect(itsm_base_configuration).to receive(:department_search_filter).and_call_original
      expect(itsm_base_configuration).to receive(:dep_hash).and_call_original
      department_filter = itsm_base_configuration.send(:itsm_department_filter_options, @department_list_choices)
      expect(department_filter[:value]).to eq('Company Name')
      expect(department_filter[:operatortype]).to eq(:multi_select_text)
      expect(department_filter[:domtype]).to eq(:autocomplete_multiple_select)
      expect(department_filter[:choices]).to eq([])
      expect(department_filter[:data_url]).to eq('/search/autocomplete/departments')
    end
  end

  describe '#itsm_entity_meta_data' do
    it '#should return nil' do
      expect(itsm_base_configuration.send(:itsm_entity_meta_data, agent_records: [])).to be_nil
    end
  end

  describe '#itsm_workspace_info' do
    it '#should return workspace info object' do
      expect(itsm_base_configuration.send(:itsm_workspace_info)).to eq({
        name: 'workspace_id',
        label: 'Workspace',
        field_type: 'default_workspace',
        default: false,
        required: false,
        date_only: false
      })
    end
  end

  describe '#itsm_agent_group' do
    it '#should return node if it\'s local workspace' do
      @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      expect(itsm_base_configuration).to receive(:populate_node_choice).and_call_original
      expect(itsm_base_configuration.send(:itsm_agent_group, [name: 'Agent Group'])).to eq([name: 'Agent Group'])
    ensure
      Workspace.reset_current
    end

    it '#should return nil for global workspace' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(itsm_base_configuration).to receive(:populate_node_choice).and_call_original
      expect(itsm_base_configuration.send(:itsm_agent_group, [name: 'Agent Group'])).to be_nil
    ensure
      Workspace.reset_current
    end
  end

  describe '#itsm_workspace_filters' do
    it '#should return nil' do
      expect(itsm_base_configuration.send(:itsm_workspace_filters, filter_hash: {}, options: {})).to be_nil
    end
  end

  describe '#itsm_source_type_list' do
    let(:mock_user) do
      user = double('User')
      allow(user).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
      allow(user).to receive(:privilege?).with(:manage_alert_workflows).and_return(false)
      user
    end

    before do
      itsm_base_configuration.instance_variable_set(:@itsm_source_type_list, nil)
      # Ensure User.current returns a mock user by default
      allow(User).to receive(:current).and_return(mock_user)
    end

    it 'excludes alert when user lacks manage_alert_workflows privilege' do
      allow(mock_user).to receive(:privilege?).with(:manage_alert_workflows).and_return(false)
      allow(mock_user).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
      list = itsm_base_configuration.send(:itsm_source_type_list)
      expect(list).not_to include('alert')
      expect(list).to match_array(Workflow::TransactionalViewConstants::SOURCE_TYPE_LIST)
    end

    it 'return empty when user has no privileges' do
      allow(mock_user).to receive(:privilege?).with(:manage_alert_workflows).and_return(false)
      allow(mock_user).to receive(:privilege?).with(:manage_dispatch_rules).and_return(false)
      list = itsm_base_configuration.send(:itsm_source_type_list)
      expect(list).not_to include('alert')
      expect(list).to be_empty
    end

    it 'excludes alert when user is nil' do
      allow(::User).to receive(:current).and_return(nil)
      list = itsm_base_configuration.send(:itsm_source_type_list)
      expect(list).not_to include('alert')
      expect(list).to be_empty
    end

    it 'includes alert when user has manage_alert_workflows privilege' do
      allow(mock_user).to receive(:privilege?).with(:manage_alert_workflows).and_return(true)
      allow(mock_user).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
      list = itsm_base_configuration.send(:itsm_source_type_list)
      expect(list).to include('alert')
      expect(list.count { |i| i == 'alert' }).to eq(1)
      expected_list = Workflow::TransactionalViewConstants::SOURCE_TYPE_LIST + ['alert']
      expect(list).to match_array(expected_list)
    end

    it 'includes alert when user has only manage_alert_workflows privilege' do
      allow(mock_user).to receive(:privilege?).with(:manage_alert_workflows).and_return(true)
      allow(mock_user).to receive(:privilege?).with(:manage_dispatch_rules).and_return(false)
      list = itsm_base_configuration.send(:itsm_source_type_list)
      expect(list).to include('alert')
      expect(list.count { |i| i == 'alert' }).to eq(1)
      expect(list).to match_array(['alert'])
    end
  end

  describe '#itsm_send_email_to_choices' do
    it '#should return email choices for non msp_enabled? account' do
      email_choices = itsm_base_configuration.send(:itsm_send_email_to_choices)
      expect(email_choices.size).to be(7)
      expect(email_choices[0][1]).to eq('Department Head')
    end

    it '#should return email choices for msp_enabled? account' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      email_choices = itsm_base_configuration.send(:itsm_send_email_to_choices)
      expect(email_choices.size).to be(7)
      expect(email_choices[0][1]).to eq('Company Head')
    end
  end

  describe '#itsm_sharer_choices' do
    it '#should return sharer_choices for non msp_enabled? account' do
      allow(::Account.current).to receive(:itil_enabled?).and_return(true)
      allow(::Account.current).to receive(:msp_enabled?).and_return(false)
      sharer_choices = itsm_base_configuration.send(:itsm_sharer_choices)
      expect(sharer_choices.size).to be(9)
      expect(sharer_choices[0][1]).to eq('Department Head')
    end

    it '#should return sharer_choices for non itil_enabled? account' do
      allow(::Account.current).to receive(:itil_enabled?).and_return(false)
      allow(::Account.current).to receive(:msp_enabled?).and_return(false)
      sharer_choices = itsm_base_configuration.send(:itsm_sharer_choices)
      expect(sharer_choices.size).to be(8)
    end

    it '#should return sharer_choices for msp_enabled? account' do
      allow(::Account.current).to receive(:itil_enabled?).and_return(true)
      allow(::Account.current).to receive(:msp_enabled?).and_return(true)
      sharer_choices = itsm_base_configuration.send(:itsm_sharer_choices)
      expect(sharer_choices.size).to be(9)
      expect(sharer_choices[0][1]).to eq('Company Head')
    end
  end

  describe '#itsm_lookup_restriction?' do
    it '#should return false' do
      expect(itsm_base_configuration.send(:itsm_lookup_restriction?, {})).to be_falsey
    end
  end

  describe '#itsm_application_user' do

    before do
      # Reset memoization before each test
      itsm_base_configuration.instance_variable_set(:@itsm_application_user, nil)
    end

    it 'returns [] by default when CMDB feature is disabled' do
      allow(::Account.current).to receive(:id).and_return(1)
      allow(::Account.current).to receive(:features_included?).with(:cmdb).and_return(false)

      expect(itsm_base_configuration.send(:itsm_application_user)).to eq([])
    end

    it 'returns ["application_user"] when CMDB feature is enabled' do
      allow(::Account.current).to receive(:id).and_return(1)
      allow(::Account.current).to receive(:features_included?).with(:cmdb).and_return(true)

      expect(itsm_base_configuration.send(:itsm_application_user)).to eq(['application_user'])
    end
  end

  describe '#itsm_itil_placeholders?' do

    it 'returns true when ITIL is enabled' do
      allow(::Account.current).to receive(:itil_enabled?).and_return(true)
      expect(itsm_base_configuration.send(:itsm_itil_placeholders?)).to eq(true)
    end

    it 'returns false when ITIL is disabled' do
      allow(::Account.current).to receive(:itil_enabled?).and_return(false)
      expect(itsm_base_configuration.send(:itsm_itil_placeholders?)).to eq(false)
    end
  end

  describe '#itsm_reply_emails' do
    context '#global workspace' do
      before do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      end

      after do
        Workspace.reset_current
      end

      it '#should return default account full domain if emails configs is null' do
        allow(Account.current).to receive_message_chain(:email_configs, :exclude_archived_ws).and_return([])
        reply_emails = itsm_base_configuration.send(:itsm_reply_emails)
        expect(reply_emails[0].first).to be_nil
        expect(reply_emails[0].second).to eq("support@#{Account.current.full_domain}")
      end

      it '#should fetch account level email configs' do
        expect(Account.current).to receive(:email_configs).and_call_original
        itsm_base_configuration.send(:itsm_reply_emails)
      end

      it '#should fetch account level emails configs with personalized_email_replies feature enabled' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:personalized_email_replies).and_return(true)
        expect(Account.current).to receive(:email_configs).and_call_original
        expect(Account.current).to receive(:reply_personalize_emails).and_call_original
        itsm_base_configuration.send(:itsm_reply_emails)
      end
    end

    context '#local workspace' do
      before do
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      end

      after do
        Workspace.reset_current
      end

      it '#should return empty array if email_configs is null' do
        allow(Workspace.current).to receive(:email_configs).and_return([])
        expect(itsm_base_configuration.send(:itsm_reply_emails)).to eq([])
      end

      it 'should fetch workspace level email config' do
        expect(Workspace.current).to receive(:email_configs).and_call_original
        itsm_base_configuration.send(:itsm_reply_emails)
      end

      it '#should fetch workspace level email configs with personalized_email_replies feature enabled' do
        add_new_user(@account).make_current
        allow_any_instance_of(Workspace).to receive(:personalized_email_replies_enabled?).and_return(true)
        expect(Workspace.current).to receive(:email_configs).and_call_original
        expect(EmailConfig).not_to receive(:friendly_email)
        itsm_base_configuration.send(:itsm_reply_emails)
      end
    end
  end

  describe '#itsm_department_list' do
    it '#should fetch department list' do
      department = @account.departments.create(name: Faker::Name.name)
      expect(itsm_base_configuration.send(:itsm_department_list).detect { |dept| dept[0] == department.id }.present?).to be_truthy
    end
  end

  describe '#itsm_catalog_items' do
    it '#should fetch catalog items' do
      catalog_item = create_catalog_item_with_2_custom_fields
      expect(itsm_base_configuration.send(:itsm_catalog_items).detect { |item| item[0] == catalog_item.id }.present?).to be_truthy
    end
  end

  describe '#itsm_catalog_items_filter' do
    it 'should return catalog items' do
      expect(itsm_base_configuration.send(:itsm_catalog_items_filter)).to be_present
    end
  end

  describe '#itsm_all_catalog_items' do
    it 'should return all catalog items' do
      expect(itsm_base_configuration.send(:itsm_all_catalog_items)).to be_present
    end
  end

  describe '#itsm_catalog_categories_filter' do
    it 'should return catalog categories' do
      expect(itsm_base_configuration.send(:itsm_catalog_categories_filter)).to be_present
    end
  end

  describe '#itsm_approval_options' do
    it '#should fetch approval options' do
      expect(itsm_base_configuration.send(:itsm_approval_options).size).to eq(5)
    end
  end

  describe '#itsm_job_titles' do
    it '#should fetch job titles' do
      add_new_user(@account, { job_title: 'sde'})
      expect(itsm_base_configuration.send(:itsm_job_titles).detect { |job_title| job_title[0].eql?('sde') }.present? ).to be_truthy
    end
  end

  describe '#itsm_locations' do
    it '#should fetch locations' do
      location = @account.cmdb_locations.create(name: Faker::Name.name)
      expect(itsm_base_configuration.send(:itsm_locations).detect { |loc| loc[0] == location.id }.present?).to be_truthy
    end
  end

  describe '#itsm_requester_group_choices' do
    it '#should fetch requester group choices' do
      requester_group = @account.requester_groups.create(name: Faker::Name.name, filter_data: {match_type: 'all', filters: [] })
      expect(itsm_base_configuration.send(:itsm_requester_group_choices).detect { |req_group| req_group[0] == requester_group.id }.present?).to be_truthy
    end
  end

  describe '#itsm_fetch_from_email' do
    before_all do
      @email_config = create_email_config({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      @user = add_new_user(@account)
      @application = create_cmdb_application({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      @application_user = @application.application_users.create({ user_id: @user.id })
    end

    it '#should return currrent workspace email configs' do
      from_email = itsm_base_configuration.send(:itsm_fetch_from_email, nil, @email_config.id)
      expect(from_email.id).to eq(@email_config.id)
    end

    it 'should return email configs based on ticket workspace' do
      act_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      allow(::Workspace).to receive(:current).and_return(nil)
      from_email = itsm_base_configuration.send(:itsm_fetch_from_email, act_on, @email_config.id)
      expect(from_email.id).to eq(@email_config.id)
    end

    it '#should return cmdb_application workspace email config' do
      allow(::Workspace).to receive(:current).and_return(nil)

      from_email = itsm_base_configuration.send(:itsm_fetch_from_email, @application_user, @email_config.id)
      expect(from_email.id).to eq(@email_config.id)
    end

    it '#should return fetch email based on account level' do
      act_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      allow(::Workspace).to receive(:current).and_return(nil)
      expect(act_on).to receive(:workspace).and_return(nil)
      from_email = itsm_base_configuration.send(:itsm_fetch_from_email, act_on, @email_config.id)
      expect(from_email.id).to eq(@email_config.id)
    end
  end
end
