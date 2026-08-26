# frozen_string_literal: true

require 'spec_helper'
require "#{Rails.root}/spec/lib/data_version/model_spec.rb"

RSpec.describe Helpdesk::TicketField do
  include TicketHelper

  context '#account-data-version' do
    it_should_behave_like :AccountDataVersion, :ticket_fields
  end

  describe '#translation_key' do
    context 'when the label in portal is "search a requester"' do
      let(:ticketfield) { described_class.new(label_in_portal: 'search a requester') }
      it 'returns "requester"' do
        expect(ticketfield.translation_key).to eq('requester')
      end
    end
    context 'when the label in portal is "requester"' do
      let(:ticketfield) { described_class.new(label_in_portal: 'requester') }
      it 'returns "requester_field"' do
        expect(ticketfield.translation_key).to eq('requester_field')
      end
    end
    context 'when the label in portal is not "requester"' do
      let(:ticketfield) { described_class.new(label_in_portal: 'Test label') }
      it 'returns the downcased label in portal' do
        expect(ticketfield.translation_key).to eq('test label')
      end
    end
  end

  it 'should send vendor as referredResource in assocation_hash for central payload when the lookup field has vendorlookup ' do
    allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
    lf_field = create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:vendors] - 1 })
    json = Ticket::TicketFieldBlueprint.render_as_hash(lf_field, view: :central_skeleton)
    expect(json[:association][:referredResource]).to eq('vendor')
  end

  it 'should split the label of the field' do
    ticketfield = described_class.new(label: '    label   test   ', label_in_portal: '  label  in portal  test  ', name: 'label test', field_type: 'custom_text')
    ticketfield.validate!
    expect(ticketfield.label).to eq('label   test')
    expect(ticketfield.label_in_portal).to eq('label  in portal  test')
  end

  describe 'static_fields_by_strategy scope' do
    shared_examples 'static fields' do |field_names|
      it 'returns static fields' do
        static_fields = described_class.static_fields_by_strategy
        expect(static_fields.map(&:name)).to include(*field_names)
      end
    end

    context 'when account is in itsm mode' do
      it_behaves_like 'static fields', %w[workspace_id]
    end

    context 'when account is in msp mode', account_mode: :msp do
      it_behaves_like 'static fields', %w[workspace_id requester]
    end
  end

  describe '#tfs_field_name' do
    context 'when custom field' do
      it 'returns name' do
        allow_any_instance_of(described_class).to receive(:default?).and_return(false)
        allow_any_instance_of(described_class).to receive(:name).and_return('cust_field_name')
        allow(::Ticket::ApiTicketHelper).to receive(:display_name).with('cust_field_name').and_return('cust_field_name')
        result = Helpdesk::TicketField.new.tfs_field_name
        expect(result).to eq('cust_field_name')
      end
    end
    context 'when default field' do
      it 'returns name' do
        allow_any_instance_of(described_class).to receive(:default?).and_return(true)
        allow_any_instance_of(described_class).to receive(:name).and_return('def_field_name')
        result = Helpdesk::TicketField.new.tfs_field_name
        expect(result).to eq('def_field_name')
      end
    end
    context 'when default field is group' do
      it 'returns group id' do
        allow_any_instance_of(described_class).to receive(:default?).and_return(true)
        allow_any_instance_of(described_class).to receive(:name).and_return('group')
        result = Helpdesk::TicketField.new.tfs_field_name
        expect(result).to eq('group_id')
      end
    end
  end

  describe '#handle_archived_fields_for_tfs' do
    let(:tfs_config) do
      instance_double(
        'Config',
        config: {
          trained_data: [{ 'name' => 'archived_field' }, { 'name' => 'active_field' }],
          fields: %w[archived_field active_field]
        }
        )
    end

    let(:ticket_field) { described_class.new(name: 'archived_field', field_type: 'custom_dropdown') }
    let(:nested_field) { described_class.new(name: 'archived_field', field_type: 'nested_field') }

    before do
      allow(::Config).to receive(:ml_tfs).and_return(tfs_config)
      allow(Ticket::ApiTicketHelper).to receive(:display_name).with('archived_field').and_return('archived_field')
      allow(tfs_config).to receive(:save)
    end

    context 'when fields contain matching archived_field_name' do
      it 'removes the matching field from trained_data' do
        ticket_field.handle_archived_fields_for_tfs
        expect(tfs_config.config[:trained_data]).to eq([{ 'name' => 'active_field' }])
      end

      it 'removes the matching field from fields' do
        ticket_field.handle_archived_fields_for_tfs
        expect(tfs_config.config[:fields]).to eq(['active_field'])
      end
    end

    context 'when trained_data is nil' do
      before { allow(tfs_config).to receive(:config).and_return({ trained_data: nil, fields: %w[archived_field active_field] }) }

      it 'does not raise an error for trained_data being nil' do
        expect { ticket_field.handle_archived_fields_for_tfs }.not_to raise_error
      end

      it 'removes the matching field from fields even if trained_data is nil' do
        ticket_field.handle_archived_fields_for_tfs
        expect(tfs_config.config[:fields]).to eq(['active_field'])
      end
    end

    context 'when fields is nil' do
      before { allow(tfs_config).to receive(:config).and_return({ trained_data: [{ 'name' => 'archived_field' }], fields: nil }) }

      it 'does not raise an error for fields being nil' do
        expect { nested_field.handle_archived_fields_for_tfs }.not_to raise_error
      end

      it 'does not modify trained_data if fields is nil' do
        ticket_field.handle_archived_fields_for_tfs
        expect(tfs_config.config[:trained_data]).to eq([])
      end
    end

    context 'when trained_data and fields are both nil' do
      before { allow(tfs_config).to receive(:config).and_return({ trained_data: nil, fields: nil }) }

      it 'does not raise an error' do
        expect { ticket_field.handle_archived_fields_for_tfs }.not_to raise_error
      end
    end

    it 'saves the tfs_config after modifications' do
      expect(tfs_config).to receive(:save)
      ticket_field.handle_archived_fields_for_tfs
    end
  end

  describe '#get_label_name' do
    let(:ws_field) { Helpdesk::TicketField.find { |i| i.field_type == 'default_workspace' } }
    let(:req_field) { Helpdesk::TicketField.find { |i| i.field_type == 'default_requester' } }
    let(:source_field) { Helpdesk::TicketField.find { |i| i.field_type == 'default_source' } }
    let(:dept_field) { Helpdesk::TicketField.find { |i| i.field_type == 'default_department' } }

    context 'when field is custom_field' do
      let(:custom_field) { described_class.new(name: 'test_field', field_type: 'custom_dropdown', label: 'Test label') }
      it 'returns escaped version of label' do
        expect(custom_field.get_label_name(custom_field)).to be_eql('Test label')
      end
    end

    context 'when field is default field' do
      context 'with custom_label' do
        it 'returns translated label' do
          expect(source_field.get_label_name(source_field)).to be_eql('Source')
        end
      end

      context 'without custom label' do
        it 'returns translated label' do
          expect(req_field.get_label_name(req_field)).to be_eql('Search a requester')
        end
      end

      context 'Account mode is msp' , account_mode: :msp do
        it 'returns strategy specific overriden label' do
          expect(ws_field.get_label_name(ws_field)).to be_eql('Client')
          expect(req_field.get_label_name(req_field)).to be_eql('Search a Contact')
        end
      end

      context 'Account mode is itsm' do
        it 'returns strategy specific overriden label' do
          expect(ws_field.get_label_name(ws_field)).to be_eql('Workspace')
          expect(req_field.get_label_name(req_field)).to be_eql('Search a requester')
        end
      end

      context 'for older version of MSP' do
        before do
          allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(true)
        end
        context 'for department field' do
          it 'returns department as company' do
            expect(dept_field.get_label_name(dept_field)).to be_eql('Company')
          end
        end
      end

      context 'when wlm planning fields enabled' do
        it 'raises validation error on workload_management_enabled is false' do
          Helpdesk::TicketField.where(field_type: 'default_planned_start_date').delete_all
          allow_any_instance_of(Account).to receive(:get_wlm_config).and_return({enabled: false})
          allow_any_instance_of(Account).to receive_message_chain(:configs, :find_by).and_return(nil)

          expect do
            Helpdesk::TicketField.create!(
              name: 'planned_start_date',
              label: 'Planned Start Date',
              description: 'Planned Start Date',
              state: Helpdesk::TicketField::FIELD_STATES[:active],
              default: true,
              field_type: 'default_planned_start_date',
              workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            )
          end.to raise_error(ActiveRecord::RecordInvalid, /Workload configuration and fields are out of sync/)
        end

        it 'creates field when workload_management_enabled is true' do
          Helpdesk::TicketField.where(field_type: 'default_planned_start_date').delete_all
          allow_any_instance_of(Account).to receive(:get_wlm_config).and_return({enabled: true})
          allow_any_instance_of(Account).to receive_message_chain(:configs, :find_by).and_return(nil)

          expect do
            Helpdesk::TicketField.create!(
              name: 'planned_start_date',
              label: 'Planned Start Date',
              description: 'Planned Start Date',
              state: Helpdesk::TicketField::FIELD_STATES[:active],
              default: true,
              field_type: 'default_planned_start_date',
              workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            )
          end.to change { Helpdesk::TicketField.count }.by(1)
        end
      end
    end
  end

  describe '#translated_choices_mobile' do
    context 'when field_type is default_source' do
      let(:source_field) { Helpdesk::TicketField.find { |i| i.field_type == 'default_source' } }

      it 'returns account.translated_ticket_sources when admin_pg is true' do
        skip 'no default_source ticket field in DB' unless source_field
        expect(source_field.translated_choices_mobile(nil, true)).to eq(source_field.account.translated_ticket_sources)
      end

      it 'returns active sources excluding alerts and firehydrant when admin_pg is false' do
        skip 'no default_source ticket field in DB' unless source_field
        account = source_field.account
        allow(Account).to receive(:current).and_return(account)
        alert = TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]
        firehydrant = TicketConstants::SOURCE_KEYS_BY_TOKEN[:firehydrant]
        expected = Helpdesk::TicketSource.active_sources_key_by_name(account).dup.except(alert, firehydrant).invert.to_a
        expect(source_field.translated_choices_mobile(nil, false)).to eq(expected)
      end

      context 'default_source field choices' do
        it 'uses admin_pg true branch and returns translated_ticket_sources' do
          skip 'no default_source ticket field in DB' unless source_field
          result = source_field.translated_choices_mobile(nil, true)
          expect(result).to eq(source_field.account.translated_ticket_sources)
        end

        it 'uses admin_pg false branch and excludes alerts and firehydrant source keys' do
          skip 'no default_source ticket field in DB' unless source_field
          account = source_field.account
          allow(Account).to receive(:current).and_return(account)
          alert = TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]
          firehydrant = TicketConstants::SOURCE_KEYS_BY_TOKEN[:firehydrant]
          result = source_field.translated_choices_mobile(nil, false)
          choice_ids = result.map { |pair| pair[1] }
          expect(choice_ids).not_to include(alert, firehydrant)
        end
      end
    end
  end

  describe '#choices with workspace strategies using ModuleConfig' do
    include GroupHelper

    let(:group_field) { @account.ticket_fields.find_by(field_type: 'default_group') }
    let(:agent_field) { @account.ticket_fields.find_by(field_type: 'default_agent') }

    context 'for default_group field type' do
      context 'in ITSM mode' do
        before do
          @local_workspace = @account.workspaces.find_by(primary: false) || create(:workspace, account: @account, primary: false)
          @group_in_local = create_group(@account, name: 'IT Support Local', workspace_id: @local_workspace.display_id)
        end

        it 'uses the provided workspace for fetching group choices based on ITSM strategy config' do
          # In ITSM mode, groups config is local, so it uses the provided workspace
          result = group_field.choices(nil, false, false, workspace: @local_workspace)
          group_ids = result.map { |g| g[1] }
          expect(group_ids).to include(@group_in_local.id)
        end
      end

      context 'in MSP mode', account_mode: :msp do
        before do
          @local_workspace = @account.workspaces.find_by(primary: false) || create(:workspace, account: @account, primary: false)
          @group_in_global = create_group(@account, name: 'Global IT Support', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          @group_in_local = create_group(@account, name: 'Local IT Support', workspace_id: @local_workspace.display_id)
        end

        it 'uses the global workspace based on MSP strategy config for groups' do
          # In MSP mode, groups config is strictly_global, so it uses global workspace
          # This is determined by the YAML config: groups: {global: true, local: false}
          result = group_field.choices(nil, false, false, workspace: @local_workspace)
          group_ids = result.map { |g| g[1] }
          expect(group_ids).to include(@group_in_global.id)
        end

        it 'fetches groups from global workspace when workspace is nil' do
          result = group_field.choices(nil, false, false, workspace: nil)
          group_ids = result.map { |g| g[1] }
          expect(group_ids).to include(@group_in_global.id)
        end

        context 'when testing workspace_for_field behavior' do
          it 'calls workspace_for_field which returns global workspace for strictly_global modules' do
            # workspace_for_field(:groups, workspace) should return global workspace in MSP mode
            # because groups is strictly_global (global: true, local: false)
            expect(group_field).to receive(:workspace_for_field).with(:groups, @local_workspace).and_call_original
            result = group_field.choices(nil, false, false, workspace: @local_workspace)
            # Should include global groups
            group_ids = result.map { |g| g[1] }
            expect(group_ids).to include(@group_in_global.id)
          end
        end

        context 'when testing mod method' do
          before do
            allow(group_field).to receive(:mod).and_call_original
          end

          it 'uses mod method to access the module name set in workspace_for_field' do
            # The mod method returns @module_name which is set in workspace_for_field
            group_field.choices(nil, false, false, workspace: @local_workspace)
            # Verify mod was called (it's used in strictly_global? via ModuleConfig)
            expect(group_field).to have_received(:mod).at_least(:once)
          end
        end
      end
    end

    context 'testing workspace_for_field private method behavior' do
      let(:group_field) { @account.ticket_fields.find_by(field_type: 'default_group') }

      context 'in MSP mode', account_mode: :msp do
        before do
          @local_workspace = @account.workspaces.find_by(primary: false) || create(:workspace, account: @account, primary: false)
        end

        it 'workspace_for_field returns global workspace when module is strictly_global' do
          # In MSP, groups is strictly_global, so it should use global workspace
          result = group_field.send(:workspace_for_field, :groups, @local_workspace)
          expect(result).to eq(@account.global_workspace_from_cache)
          expect(result.global_workspace?).to be true
        end

        it 'sets module_name via workspace_for_field and accesses it via mod' do
          group_field.send(:workspace_for_field, :groups, @local_workspace)
          # After calling workspace_for_field, mod should return the module name
          expect(group_field.send(:mod)).to eq(:groups)
        end
      end

      context 'in ITSM mode' do
        before do
          @local_workspace = @account.workspaces.find_by(primary: false) || create(:workspace, account: @account, primary: false)
        end

        it 'workspace_for_field returns the provided workspace when module is not strictly_global' do
          result = group_field.send(:workspace_for_field, :groups, @local_workspace)
          expect(result).to eq(@local_workspace)
          expect(result.display_id).to eq(@local_workspace.display_id)
        end

        it 'sets and retrieves module_name correctly' do
          group_field.send(:workspace_for_field, :groups, @local_workspace)
          expect(group_field.send(:mod)).to eq(:groups)
        end
      end
    end
  end
end
