# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Workflow::Msp::BaseConfiguration, account_mode: :msp do
  include EmailConfigsHelper
  include TicketHelper
  include Catalog::ItemHelper
  include ClientHelper

  let(:msp_base_configuration) { described_class }

  let(:any) { ['--', 'Any'] }

  let(:none) { ['', 'None'] }

  describe '#allowed_keys' do
    it 'should return the msp base configuration allowed keys' do
      expect(msp_base_configuration.send(:allowed_keys)).to match_array(%i(workspace_data lookup_init_data department_event_options job_title_filter_options location_filter_options
              requester_group_filter_options department_filter_options entity_meta_data workspace_info agent_group workspace_filters
              send_email_to_choices sharer_choices lookup_restriction? application_user reply_emails department_list catalog_items approval_options
              job_titles locations requester_group_choices itil_placeholders? source_type_list fetch_from_email set_requester_config set_request_for_config stage_change_event_config translate_requester_text user_belongs_to_scope?
              can_populate_value? catalog_items_filter catalog_categories_filter all_catalog_items
      ))
    end
  end

  describe '#msp_workspace_data' do
    it 'should return default true' do
      expect(msp_base_configuration.send(:msp_workspace_data)).to be_truthy
    end
  end

  describe '#msp_lookup_init_data', account_mode: :msp do
    before(:each) do
      @dropdown_field = create_dropdown_field
      @location1 = @account.cmdb_locations.create(name: Faker::Name.name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      @location_lookup_field = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    end

    it 'should return empty data if lookup field data source is invalid' do
      expect(msp_base_configuration.send(:msp_lookup_init_data, lf_field: @dropdown_field, module_name: :ticket, wf_values: [1, 2, 3], any: any)).to eq([])
    end

    it 'should return lookup meta for location field' do
      lookup_meta = msp_base_configuration.send(:msp_lookup_init_data, lf_field: @location_lookup_field, module_name: :ticket, wf_values: [@location1.id], any: any)
      expect(lookup_meta.present?).to be_truthy
      expect(lookup_meta[0][:name]).to eq(@location1.name)
      expect(lookup_meta[0][:workspace][:id]).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end

    it 'should return lookup meta with any value combination' do
      lookup_meta = msp_base_configuration.send(:msp_lookup_init_data, lf_field: @location_lookup_field, module_name: :ticket, wf_values: [@location1.id, '--'], any: any)
      expect(lookup_meta.present?).to be_truthy
      expect(lookup_meta[0][:name]).to eq(@location1.name)
      expect(lookup_meta[1][:name]).to eq('Any')
    end
  end

  describe '#msp_department_event_options' do
    it 'returns Department is updated (MSP mode always uses department label)' do
      department_event_options = msp_base_configuration.send(:msp_department_event_options, department_list_choices: [], any: any, none: none)
      expect(department_event_options[0]).to eq(:department_id_value)
      expect(department_event_options[1]).to eq(I18n.t('observer_events.department_is_updated'))
      expect(department_event_options[2]).to eq(:autocomplete_multiple_select)
      expect(department_event_options[3]).to eq([])
      expect(department_event_options[4]).to eq(2)
      expect(department_event_options[5]).to eq({ data_url: '/search/autocomplete/departments'})
    end
  end

  describe '#msp_job_title_filter_options' do
    it 'should return default job titile filter' do
      job_title_filter = msp_base_configuration.send(:msp_job_title_filter_options, [])
      expect(job_title_filter[:domtype]).to eq(:text)
      expect(job_title_filter[:operatortype]).to eq(:text)
      expect(job_title_filter[:choices]).to eq([])
    end
  end

  describe '#msp_location_filter_options' do
    it 'should return default location filter options' do
      location_filter = msp_base_configuration.send(:msp_location_filter_options, [])
      expect(location_filter[:domtype]).to eq(:autocomplete_multiple_select)
      expect(location_filter[:operatortype]).to eq(:multi_dropdown)
      expect(location_filter[:data_url]).to eq('/api/_/search/autocomplete/locations')
      expect(location_filter[:choices]).to eq([])
    end
  end

  describe '#msp_requester_group_filter_options' do
    it '#should return default requester group filter' do
      requester_group_filter = msp_base_configuration.send(:msp_requester_group_filter_options, [])
      expect(requester_group_filter[:domtype]).to eq(:autocomplete_multiple_select)
      expect(requester_group_filter[:operatortype]).to eq(:multi_dropdown)
      expect(requester_group_filter[:data_url]).to eq('/api/_/requester_groups/autocomplete')
      expect(requester_group_filter[:choices]).to eq([])
    end
  end

  describe '#msp_department_filter_options' do
    it 'should return condition node department filter' do
      department_filter = msp_base_configuration.send(:msp_department_filter_options, [])
      expect(department_filter[:name]).to eq(:dept_ids)
      expect(department_filter[:value]).to eq('Department Name')
      expect(department_filter[:operatortype]).to eq(:multi_dropdown)
      expect(department_filter[:domtype]).to eq(:autocomplete_multiple_select)
      expect(department_filter[:choices]).to eq([])
      expect(department_filter[:data_url]).to eq('/search/autocomplete/departments')
    end
  end

  describe '#msp_entity_meta_data' do
    it '#should return entity meta for agent & note_agents' do
      agent1 = add_agent(@account).agent
      agent2 = add_agent(@account).agent
      expect(msp_base_configuration).to receive(:entity_metadata_for_records).with([agent1.user, agent2.user], { include_workspace_data: true }).and_call_original
      entity_metadata = msp_base_configuration.send(:msp_entity_meta_data, agent_records: [agent1, agent2])

      # verify agents meta
      expect(entity_metadata[:agents].present?).to be_truthy
      expect(entity_metadata[:agents][agent1.user.id][:name]).to eq(agent1.user.name)
      expect(entity_metadata[:agents][agent1.user.id][:belongs_to_workspaces]).to eq([])

      # verify note_agents meta
      expect(entity_metadata[:note_agents].present?).to be_truthy
      expect(entity_metadata[:note_agents]["#{agent1.user.name} <#{agent1.user.email}>"][:name]).to eq(agent1.user.name)
      expect(entity_metadata[:note_agents]["#{agent1.user.name} <#{agent1.user.email}>"][:belongs_to_workspaces]).to eq([])
    end

    it 'should return empty meta if agents_records is empty' do
      expect(msp_base_configuration.send(:msp_entity_meta_data, agent_records: nil)).to eq({})
    end
  end

  describe '#msp_workspace_info' do
    it '#should return nil' do
      expect(msp_base_configuration.send(:msp_workspace_info)).to be_nil
    end
  end

  describe '#msp_agent_group' do
    it '#should return default node' do
      expect(msp_base_configuration.send(:msp_agent_group, { name: 'AgentGroup', choices: ['AgentGroup1'] })).to eq({ name: 'AgentGroup', choices: ['AgentGroup1'] })
    end
  end

  describe '#msp_workspace_filters' do
    it '#should return nil' do
      expect(msp_base_configuration.send(:msp_workspace_filters, filter_hash: {}, options: {})).to be_nil
    end
  end

  describe '#msp_send_email_to_choices' do
    it 'should return send email choices' do
      send_email_choices = msp_base_configuration.send(:msp_send_email_to_choices)
      expect(send_email_choices.size).to eq(5)
      expect(send_email_choices[0][1]).to eq('Reporting Manager')
    end
  end

  describe '#msp_sharer_choices' do
    it '#should return sharer_choices' do
      sharer_choices = msp_base_configuration.send(:msp_sharer_choices)
      expect(sharer_choices.size).to eq(5)
      expect(sharer_choices[0][1]).to eq('Reporting Manager')
    end
  end

  describe '#msp_lookup_restriction?', account_mode: :msp  do

    before(:each) do
      @dropdown_field = create_dropdown_field
      @location_lookup_field = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      @agent_lookup_field = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 2, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    end

    it 'should return false if field is not an lookup field' do
      expect(@dropdown_field).to receive(:all_lookup_field?).and_call_original
      expect(msp_base_configuration).not_to receive(:check_global_workspace?)
      expect(msp_base_configuration.send(:msp_lookup_restriction?, @dropdown_field)).to be_falsey
    end

    it 'should return false if currrent workspace is not global' do
      @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      expect(@location_lookup_field).to receive(:all_lookup_field?).and_call_original
      expect(msp_base_configuration).to receive(:check_global_workspace?).and_call_original
      expect(msp_base_configuration.send(:msp_lookup_restriction?, @location_lookup_field)).to be_falsey
    end

    it 'should return false if lookup field is agent & current workspace is global' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(@agent_lookup_field).to receive(:all_lookup_field?).exactly(2).times.and_call_original
      expect(msp_base_configuration).to receive(:check_global_workspace?).and_call_original
      expect(msp_base_configuration.send(:msp_lookup_restriction?, @agent_lookup_field)).to be_falsey
    end

    it 'should return true if current workspace is global & lookup field is location' do
      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      expect(@location_lookup_field).to receive(:all_lookup_field?).exactly(2).times.and_call_original
      expect(msp_base_configuration).to receive(:check_global_workspace?).and_call_original
      expect(msp_base_configuration.send(:msp_lookup_restriction?, @location_lookup_field)).to be_truthy
    end
  end

  describe '#msp_application_user' do
    it 'should return nil' do
      expect(msp_base_configuration.send(:msp_application_user)).to eq([])
    end
  end

  describe '#msp_reply_emails', account_mode: :msp do

    before_all do
      @global_email_config = create_email_config({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      @local_email_config = create_email_config({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    end

    context '#global workspace' do
      before do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      end

      it '#should return default account domain if email config is empty' do
        allow(Account.current).to receive_message_chain(:email_configs, :exclude_archived_ws, :where).and_return([])
        reply_emails = msp_base_configuration.send(:msp_reply_emails)
        expect(reply_emails[0].first).to be_nil
        expect(reply_emails[0].second).to eq("support@#{Account.current.full_domain}")
      end

      it '#should fetch only global email config' do
        reply_emails = msp_base_configuration.send(:msp_reply_emails)
        expect(Workspace.current.workspace_condition).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        expect(reply_emails.present?).to be_truthy

        # verify global email config
        matched_global_email_config = reply_emails.detect { |reply_email| reply_email[0] == @global_email_config.id }
        expect(matched_global_email_config.present?).to be_truthy
        expect(matched_global_email_config[1].include?(@global_email_config.name)).to be_truthy

        # verify local email config
        expect(reply_emails.detect { |reply_email| reply_email[0] == @local_email_config.id }.present?).to be_falsey
      end

      it '#should fetch only global email config with personalized_email_replies feature' do
        add_new_user(@account).make_current
        allow_any_instance_of(Account).to receive(:features_included?).with(:personalized_email_replies).and_return(true)
        reply_emails = msp_base_configuration.send(:msp_reply_emails)
        expect(Workspace.current.workspace_condition).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        expect(reply_emails.present?).to be_truthy

        # vefify global email config
        matched_global_email_config = reply_emails.detect { |reply_email| reply_email[0] == @global_email_config.id }
        expect(matched_global_email_config.present?).to be_truthy
        expect(matched_global_email_config[1].include?(::User.current.name)).to be_truthy

        # verify local email config
        expect(reply_emails.detect { |reply_email| reply_email[0] == @local_email_config.id }.present?).to be_falsey
      end
    end

    context '#local workspace' do

      before do
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      end

      it '#should return default account domain if email config is empty' do
        allow(Account.current).to receive_message_chain(:email_configs, :exclude_archived_ws, :where).and_return([])
        reply_emails = msp_base_configuration.send(:msp_reply_emails)
        expect(reply_emails[0].first).to be_nil
        expect(reply_emails[0].second).to eq("support@#{Account.current.full_domain}")
      end

      it '#should fetch global + local email configs' do
        reply_emails = msp_base_configuration.send(:msp_reply_emails)
        expect(Workspace.current.workspace_condition).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
        expect(reply_emails.present?).to be_truthy

        # verify global email config
        matched_global_email_config = reply_emails.detect { |reply_email| reply_email[0] == @global_email_config.id }
        expect(matched_global_email_config.present?).to be_truthy
        expect(matched_global_email_config[1].include?(@global_email_config.name)).to be_truthy

        # verify local email config
        matched_local_email_config = reply_emails.detect { |reply_email| reply_email[0] == @local_email_config.id }
        expect(matched_local_email_config.present?).to be_truthy
        expect(matched_local_email_config[1].include?(@local_email_config.name)).to be_truthy
      end

      it '#should fetch global + local email configs with personalized_email_replies feature' do
        add_new_user(@account).make_current
        allow_any_instance_of(Account).to receive(:features_included?).with(:personalized_email_replies).and_return(true)
        reply_emails = msp_base_configuration.send(:msp_reply_emails)
        expect(Workspace.current.workspace_condition).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
        expect(reply_emails.present?).to be_truthy

        # verify global email config
        matched_global_email_config = reply_emails.detect { |reply_email| reply_email[0] == @global_email_config.id }
        expect(matched_global_email_config.present?).to be_truthy
        expect(matched_global_email_config[1].include?(::User.current.name)).to be_truthy

        # verify local email config
        matched_local_email_config = reply_emails.detect { |reply_email| reply_email[0] == @local_email_config.id }
        expect(matched_local_email_config.present?).to be_truthy
        expect(matched_local_email_config[1].include?(::User.current.name)).to be_truthy
      end
    end
  end

  describe '#msp_department_list' do
    it 'should return empty list' do
      expect(msp_base_configuration.send(:msp_department_list)).to eq([])
    end
  end

  describe '#msp_catalog_items' do
    context 'when service catalog feature is not present' do
      before do
        Account.current.features.service_catalog.destroy
      end

      it 'should return empty list' do
        expect(msp_base_configuration.send(:msp_catalog_items)).to eq([])
      end
    end

    context 'when service catalog feature is present' do
      context 'when workspace is global' do
        it 'should return catalog items' do
          @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
          expect(msp_base_configuration.send(:msp_catalog_items)).to be_present
        end
      end

      context 'when workspace is local' do
        let(:workspace) { create_client }
        let!(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let!(:specific_client_item) { create_service_dummy_item_form(category.id, name: 'Specific client item', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id]) }
        let!(:global_item) { create_service_dummy_item_form(category.id, name: 'Global item', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

        it 'should return catalog items' do
          workspace.make_current
          items = msp_base_configuration.send(:msp_catalog_items)
          expect(items).to be_present
          expect(items.size).to eq(2)
          expect(items[0][0]).to eq(global_item.id)
          expect(items[1][0]).to eq(specific_client_item.id)
        end
      end
    end
  end

  describe '#msp_catalog_items_filter' do
    context 'when workspace is global' do
      it 'should return catalog items' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        expect(msp_base_configuration.send(:msp_catalog_items_filter)).to be_present
      end
    end

    context 'when workspace is local' do
      let(:workspace) { create_client }
      let!(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:specific_client_item) { create_service_dummy_item_form(category.id, name: 'Specific client item', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id]) }
      let!(:global_item) { create_service_dummy_item_form(category.id, name: 'Global item', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

      it 'should return catalog items' do
        workspace.make_current
        items = msp_base_configuration.send(:msp_catalog_items_filter)
        expect(items).to be_present
        expect(items.size).to eq(2)
        expect(items[0][0]).to eq(global_item.id)
        expect(items[1][0]).to eq(specific_client_item.id)
      end
    end
  end

  describe '#msp_all_catalog_items' do
    context 'when workspace is global' do
      it 'should return all catalog items' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        expect(msp_base_configuration.send(:msp_all_catalog_items)).to be_present
      end
    end

    context 'when workspace is local' do
      let(:workspace) { create_client }
      let!(:category) { create_service_category(name: 'Global category', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id]) }

      it 'should return all catalog items' do
        workspace.make_current
        items = msp_base_configuration.send(:msp_all_catalog_items)
        expect(items).to be_present
        expect(items.size).to eq(1)
        expect(items.first.id).to eq(item.id)
      end
    end
  end

  describe '#msp_catalog_categories_filter' do
    context 'when workspace is global' do
      let!(:global_category) { create_service_category(name: 'Global category', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:global_item) { create_service_dummy_item_form(global_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

      it 'should return catalog categories' do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
        expect(msp_base_configuration.send(:msp_catalog_categories_filter)).to be_present
      end
    end

    context 'when workspace is local' do
      let(:workspace) { create_client }
      let!(:global_category) { create_service_category(name: 'Global category', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:local_category) { create_service_category(name: 'Local category', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let!(:specific_client_item) { create_service_dummy_item_form(local_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id]) }
      let!(:global_item) { create_service_dummy_item_form(global_category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

      it 'should return local workspace catalog categories' do
        workspace.make_current
        categories = msp_base_configuration.send(:msp_catalog_categories_filter)
        expect(categories.size).to eq(2)
        expect(categories[0][0]).to eq(global_category.id)
        expect(categories[1][0]).to eq(local_category.id)
      end
    end
  end

  describe '#msp_approval_options' do
    context 'when service catalog feature is not present' do
      before do
        Account.current.features.service_catalog.destroy
      end

      it 'should return empty list' do
        expect(msp_base_configuration.send(:msp_approval_options)).to eq([])
      end
    end

    context 'when service catalog feature is present' do
      it 'should return approval options' do
        expect(msp_base_configuration.send(:msp_approval_options)).to be_present
      end
    end
  end

  describe '#msp_job_titles' do
    it 'should return empty list' do
      expect(msp_base_configuration.send(:msp_job_titles)).to eq([])
    end
  end

  describe '#msp_locations' do
    it 'should return empty list' do
      expect(msp_base_configuration.send(:msp_locations)).to eq([])
    end
  end

  describe '#msp_requester_group_choices' do
    it 'should return empty list' do
      expect(msp_base_configuration.send(:msp_requester_group_choices)).to eq([])
    end
  end

  describe '#msp_fetch_from_email', account_mode: :msp do
    before_all do
      @global_email_config = create_email_config({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      @local_email_config = create_email_config({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    end

    it '#fetch email config based on current account' do
      act_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      email_config = msp_base_configuration.send(:msp_fetch_from_email, act_on, @global_email_config.id)
      expect(email_config.id).to eq(@global_email_config.id)
    end

    it '#fetch email config based on act_on account' do
      act_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      allow(::Account).to receive(:current).and_return(nil)
      email_config = msp_base_configuration.send(:msp_fetch_from_email, act_on, @local_email_config.id)
      expect(email_config.id).to eq(@local_email_config.id)
    end
  end
end
