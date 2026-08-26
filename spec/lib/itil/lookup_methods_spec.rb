# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Itil::LookupMethods, type: :helper do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::BoLegoHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'lookup field' do
    it 'form template lookup data' do
      lookup_field = create_ticket_lookup_field
      result = lookup_field_values(lookup_field, @agent.id.to_s)
      expect(result).to eq({id: @agent.id.to_s, value: @agent.deactivated_name})
    end

    it 'form template lookup data for custom object' do
      test_bo, dummy_entity = create_test_bo
      allow(Lego::LegoEntity).to receive(:find).and_return(dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id})
      result = lookup_field_values(lookup_field, '1')
      expect(result).to eq({id: '1', value: 'identity'})
    end

    it 'retrieve lookup field value for tickets' do
      lookup_field = create_ticket_lookup_field
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      ticket = create_ticket({custom_field: {lookup_field.name => @agent.id.to_s}})
      lookup_field_value = ticket.ticket_additional_data.safe_send(lookup_field.prefered_ff_col)
      expect(lookup_field_value).to eql(@agent.id)
    end

    it 'retrieve lookup field value for tickets - additional data changes' do
      lookup_field = create_ticket_lookup_field
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      ticket = create_ticket({custom_field: {lookup_field.name => @agent.id.to_s}})
      lookup_field_value = ticket.ticket_additional_data.safe_send(lookup_field.prefered_ff_col)
      expect(lookup_field_value).to eql(@agent.id)
    end

    it 'retrieve lookup field value for ember ticket template' do
      lookup_field = create_ticket_lookup_field
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      ticket = create_ticket({custom_field: {lookup_field.name => @agent.id.to_s}})
      lookup_field_value = ticket.custom_field_via_cache(ms_value: :ember_field, lookup_value: :ember_field)
      expect(lookup_field_value[lookup_field.name][:id]).to eql(@agent.id)
    end

    it 'form template lookup data with unsassigned values' do
      lookup_field = create_ticket_lookup_field
      ticket = create_ticket({custom_field: { lookup_field.name => nil }})
      data_source = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lookup_field.data_source]
      data_source_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      data_source_hash[data_source][lookup_field.name] = -1
      result = ticket.get_source_values(data_source_hash)
      expect(result).to eq({ lookup_field.name => nil })
    end

    it 'form template lookup data with lookup_usr_resp_with_email option' do
      # Adding -1 below as we are accessing data_source using LookupFields::Constants::DATA_SOURCES[data_source][0] in create_ticket_lookup_field
      lukup_field = create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents] - 1 })
      ticket = create_ticket({custom_field: {lukup_field.name => @agent.id.to_s}})
      data_source = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lukup_field.data_source]
      data_source_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      data_source_hash[data_source][lukup_field.name] = @agent.id
      result = ticket.get_source_values(data_source_hash, { lookup_usr_resp_with_email: true })
      expect(result).to eq({lukup_field.name => {id: @agent.id, value: "#{@agent.deactivated_name} <#{@agent.email}>"}})
    end

    it 'form template lookup data with lookup_usr_resp_with_email option with value of false' do
      lukup_field = create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents] - 1 })
      ticket = create_ticket({custom_field: {lukup_field.name => @agent.id.to_s}})
      data_source = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lukup_field.data_source]
      data_source_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      data_source_hash[data_source][lukup_field.name] = @agent.id
      result = ticket.get_source_values(data_source_hash, { lookup_usr_resp_with_email: false })
      expect(result).not_to eq({lukup_field.name => {id: @agent.id, value: "#{@agent.deactivated_name} <#{@agent.email}>"}})
    end

    it 'form template lookup data with empty datasource_value_hash ' do
      lukup_field = create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents] - 1 })
      ticket = create_ticket({custom_field: {lukup_field.name => @agent.id.to_s}})
      data_source_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      result = ticket.get_source_values(data_source_hash, { lookup_usr_resp_with_email: true })
      expect(result).not_to eq({lukup_field.name => {id: @agent.id, value: "#{@agent.deactivated_name} <#{@agent.email}>"}})
    end

    it 'form template lookup data without lookup_usr_resp_with_email option' do
      lukup_field = create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents] - 1 })
      ticket = create_ticket({custom_field: {lukup_field.name => @agent.id.to_s}})
      data_source = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lukup_field.data_source]
      data_source_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      data_source_hash[data_source][lukup_field.name] = @agent.id
      result = ticket.get_source_values(data_source_hash)
      expect(result).to eq({lukup_field.name => {id: @agent.id, value: "#{@agent.deactivated_name}"}})
    end

    it 'form template lookup data with unsassigned values negative case' do
      lookup_field = create_ticket_lookup_field
      ticket = create_ticket({custom_field: { lookup_field.name => nil }})
      data_source = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lookup_field.data_source]
      data_source_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      data_source_hash[data_source][lookup_field.name] = -1
      allow(Array).to receive(:is_a?).and_return(false)
      result = ticket.get_source_values(data_source_hash)
      expect(result).to eq({ lookup_field.name => nil })
    end

    it 'retrieve lookup field value for ticket' do
      lookup_field = create_ticket_lookup_field
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      ticket = create_ticket({custom_field: {lookup_field.name => @agent.id.to_s}})
      lookup_field_value = ticket.lookup_fields({name: lookup_field.prefered_ff_col})
      expect(lookup_field_value).to eq(@agent.id)
      lookup_field_value = ticket.lookup_fields({name: 'ff1'})
      expect(lookup_field_value).to eq(nil)
    end

    it 'should return the lookup field value for ticket with Deactivated suffix if the user is deactivated' do
      lookup_field = create_ticket_lookup_field
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      @agent.set_password_nil
      @agent.save!
      ticket = create_ticket({ custom_field: { lookup_field.name => @agent.id.to_s } })
      lookup_field_value = ticket.lookup_fields({ name: lookup_field.prefered_ff_col })
      expect(lookup_field_value).to eq(@agent.id)

      data_source = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lookup_field.data_source]
      data_source_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      data_source_hash[data_source][lookup_field.name] = @agent.id
      result = ticket.get_source_values(data_source_hash)
      expect(result).to eq({ lookup_field.name => { id: @agent.id, value: @agent.deactivated_name } })
    end
  end

  context 'Multi lookup field' do
    it 'form template lookup data' do
      multi_lookup_field = create_multi_lookup_field
      test_user = add_test_agent(@account)
      result = lookup_field_values(multi_lookup_field, [@agent.id.to_s, test_user.id.to_s], true)
      expect(result).to eq([{id: @agent.id, value: @agent.deactivated_name}, {id: test_user.id, value: test_user.name}])
    end

    it 'form template lookup data with lookup_usr_resp_with_email option' do
      multi_lookup_field = create_multi_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents] - 1 })
      test_user = add_test_agent(@account)

      ticket = create_ticket({custom_field: {multi_lookup_field.name => [@agent.id.to_s, test_user.id.to_s]}})
      data_source = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[multi_lookup_field.data_source]
      data_source_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      data_source_hash[data_source][multi_lookup_field.name] = [@agent.id, test_user.id]

      result = ticket.get_source_values(data_source_hash, { lookup_usr_resp_with_email: true })
      expect(result).to eq({multi_lookup_field.name => [{id: @agent.id, value: "#{@agent.deactivated_name} <#{@agent.email}>"}, {id: test_user.id, value: "#{test_user.name} <#{test_user.email}>"}]})
    end

    it 'form template lookup data with unsassigned values negative case' do
      multi_lookup_field = create_multi_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents] - 1 })

      ticket = create_ticket({custom_field: { multi_lookup_field.name => nil }})
      data_source = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[multi_lookup_field.data_source]
      data_source_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      data_source_hash[data_source][multi_lookup_field.name] = [-1]
      result = ticket.get_source_values(data_source_hash)
      expect(result).to eq({ multi_lookup_field.name => [] })
    end
  end

  context 'change lookup field' do
    before_all do
      @account = @account.make_current
      ActsAsTenant.current_tenant = @account
    end

    it 'form template lookup data' do
      lookup_field = create_change_lookup_field
      result = lookup_field_values(lookup_field, @agent.id.to_s)
      expect(result).to eq({id: @agent.id.to_s, value: @agent.deactivated_name})
    end

    it 'retrieve lookup field value for change' do
      @account.clear_change_fields_from_cache
      lookup_field = create_change_lookup_field
      create_pcr_field_mapping(@account.id, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, type: Itil::ChangeField})
      Workspace.current.change_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      change = create_change({custom_field: {lookup_field.name => @agent.id.to_s}})
      lookup_field_value = change.additional_data.safe_send(lookup_field.column_name)
      expect(lookup_field_value).to eql(@agent.id)
    end

    it 'retrieve lookup field value for change - to check additional_data' do
      @account.clear_change_fields_from_cache
      lookup_field = create_change_lookup_field
      create_pcr_field_mapping(@account.id, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, type: Itil::ChangeField})
      Workspace.current.change_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      change = create_change({custom_field: {lookup_field.name => @agent.id.to_s}})
      lookup_field_value = change.additional_data.safe_send(lookup_field.column_name)
      expect(lookup_field_value).to eql(@agent.id)
    end

    it 'form template multi lookup data' do
      multi_lookup_field = create_change_multi_lookup_field
      test_user = add_test_agent(@account)
      result = lookup_field_values(multi_lookup_field, [@agent.id.to_s, test_user.id.to_s], true)
      expect(result).to eq([{id: @agent.id, value: @agent.deactivated_name}, {id: test_user.id, value: test_user.name}])
    end
  end

  context 'Lookup fields in ESM' do
    it 'should return global field value' do
      global_lookup_field = create_ticket_lookup_field({global_prefix: Import::CustomField::GF_LF_VIR_COL_PREFIX, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      ticket = create_ticket({custom_field: {global_lookup_field.name => @agent.id.to_s}})
      agent_id = ticket.lookup_fields({name: global_lookup_field.prefered_ff_col})
      expect(agent_id).to eq(@agent.id)
    end

    it 'should return local field value' do
      lookup_field = create_ticket_lookup_field
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      ticket = create_ticket({custom_field: {lookup_field.name => @agent.id.to_s}})
      agent_id = ticket.lookup_fields({name: lookup_field.name, column_name: lookup_field.prefered_ff_col})
      expect(agent_id).to eq(@agent.id)
    end
  end

  context '#lookup_values_central' do
    let(:test_instance) do
      Class.new do
        include Itil::LookupMethods
        attr_accessor :data_source_values, :module_type

        def initialize
          @data_source_values = {}
          @module_type = 'ticket'
        end
      end.new
    end

    let(:bo_id) { 123 }
    let(:datasource_cls) { "co_#{bo_id}" }
    let(:source_val) { "bo_#{bo_id}" }

    before do
      test_instance.data_source_values[source_val] = [1, 2]
      allow(Account.current).to receive(:custom_lookup_supported_for?).with('ticket').and_return(true)
      allow(test_instance).to receive(:bo_lookup_datasource?).with(source_val).and_return(true)
      allow(test_instance).to receive(:bo_id_from_datasource).with(source_val).and_return(bo_id)
    end

    context 'when bo_values is present' do
      it 'updates data_source_values' do
        mock_bo_values = [
          { id: 1, value: 'First Choice' },
          { id: 2, value: 'Second Choice' }
        ]
        allow(LookupFields::ViewHandler).to receive(:bo_value).with(bo_id, [1, 2]).and_return(mock_bo_values)
        allow(Rails.logger).to receive(:info)

        result = test_instance.lookup_values_central

        expect(result[datasource_cls]).to eq({ 1 => 'First Choice', 2 => 'Second Choice' })
        expect(Rails.logger).not_to have_received(:info)
      end
    end

    context 'when bo_values is nil' do
      it 'logs info and does not update data_source_values' do
        allow(LookupFields::ViewHandler).to receive(:bo_value).with(bo_id, [1, 2]).and_return(nil)
        allow(Rails.logger).to receive(:info)

        result = test_instance.lookup_values_central

        expect(result[datasource_cls]).to eq({})
        expect(Rails.logger).to have_received(:info).with("No bo_values found for bo_id: #{bo_id}, arr_val: #{[1, 2].inspect}")
      end
    end
  end
end
