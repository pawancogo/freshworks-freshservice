# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Workspace::MapFields, type: :model do
  include WorkspaceHelper

  let(:account) { @account }
  let(:workspace) { account.workspaces.first }
  let(:workspace_display_id) { workspace.display_id }

  before do
    workspace.make_current
  end

  describe '.call' do
    it 'calls the seed method of subclass' do
      expect_any_instance_of(described_class).to receive(:seed).once
      described_class.call
    end
  end

  describe '#seed' do
    let(:field_mapping_helper) { class_double('Workspace::FieldMappingHelper') }
    let(:ticket_field_class) { class_double('Helpdesk::TicketField') }
    let(:ticket_field_ws_mapping_class) { class_double('Helpdesk::TicketFieldWsMapping') }

    before do
      stub_const('::Workspace::FieldMappingHelper', field_mapping_helper)
      stub_const('::Helpdesk::TicketField', ticket_field_class)
      stub_const('::Helpdesk::TicketFieldWsMapping', ticket_field_ws_mapping_class)

      allow(field_mapping_helper).to receive(:map_all_fields_workspace)
      allow(ticket_field_class).to receive(:seed_many)
      allow(ticket_field_ws_mapping_class).to receive(:create)
    end

    context 'when workspace is not cloned' do
      before do
        allow(workspace).to receive(:cloned_workspace?).and_return(false)
      end

      it 'calls FieldMappingHelper.map_all_fields_workspace' do
        expect(field_mapping_helper).to receive(:map_all_fields_workspace)
                                          .with(workspace_display_id, workspace)

        described_class.new.send(:seed)
      end

      context 'when workspace template_type is facilities' do
        let(:mock_ticket_field) { double('TicketField', position: 5) }
        let(:mock_ticket_fields_relation) { double('TicketFieldsRelation') }
        let(:mock_unscoped_relation) { double('UnscopedRelation', last: mock_ticket_field) }
        let(:created_field) { double('TicketField', id: 123, position: 6) }

        before do
          allow(workspace).to receive(:template_type).and_return(::Workspace::TEMPLATE_TYPE[:facilities])
          allow(workspace).to receive(:ticket_fields).and_return(mock_ticket_fields_relation)
          allow(mock_ticket_fields_relation).to receive(:unscope).with(where: :state).and_return(mock_unscoped_relation)
          allow(ticket_field_class).to receive(:find_by).and_return(created_field)
        end

        it 'creates workplace location field for facilities template' do
          expected_field_hash = [{
                                   account_id: account.id,
                                   name: "workplace_location_#{account.id}",
                                   label: "Workplace Location",
                                   label_in_portal: "Workplace Location",
                                   description: nil,
                                   field_type: "custom_text",
                                   position: 6,
                                   required: false,
                                   visible_in_portal: true,
                                   editable_in_portal: true,
                                   required_in_portal: false,
                                   required_for_closure: false,
                                   field_options: nil,
                                   choices: [],
                                   default: false,
                                   workspace_id: workspace_display_id
                                 }]

          expect(ticket_field_class).to receive(:seed_many)
                                          .with(:account_id, :name, :workspace_id, expected_field_hash)

          described_class.new.send(:seed)
        end

        it 'creates TicketFieldWsMapping for the created field' do
          expect(ticket_field_class).to receive(:find_by)
                                          .with({
                                                  account_id: account.id,
                                                  workspace_id: workspace_display_id,
                                                  name: "workplace_location_#{account.id}"
                                                })
                                          .and_return(created_field)

          expect(ticket_field_ws_mapping_class).to receive(:create)
                                                     .with(position: 6, field_id: 123, workspace_id: workspace_display_id)

          described_class.new.send(:seed)
        end

        it 'sets the correct position based on last ticket field position' do
          expect(mock_ticket_fields_relation).to receive(:unscope).with(where: :state)
          expect(mock_unscoped_relation).to receive(:last).and_return(mock_ticket_field)
          expect(mock_ticket_field).to receive(:position).and_return(5)
          described_class.new.send(:seed)
        end
      end

      context 'when workspace template_type is not facilities' do
        before do
          allow(workspace).to receive(:template_type).and_return(::Workspace::TEMPLATE_TYPE[:it])
        end

        it 'returns early without creating workplace location field' do
          expect(ticket_field_class).not_to receive(:seed_many)
          expect(ticket_field_ws_mapping_class).not_to receive(:create)

          described_class.new.send(:seed)
        end

        it 'still calls FieldMappingHelper.map_all_fields_workspace' do
          expect(field_mapping_helper).to receive(:map_all_fields_workspace)
                                            .with(workspace_display_id, workspace)

          described_class.new.send(:seed)
        end
      end
    end

    context 'when workspace is cloned' do
      before do
        allow(workspace).to receive(:cloned_workspace?).and_return(true)
      end

      it 'does not call FieldMappingHelper.map_all_fields_workspace' do
        expect(field_mapping_helper).not_to receive(:map_all_fields_workspace)
        described_class.new.send(:seed)
      end

      it 'returns early without creating any fields' do
        expect(ticket_field_class).not_to receive(:seed_many)
        expect(ticket_field_ws_mapping_class).not_to receive(:create)

        described_class.new.send(:seed)
      end
    end

    context 'when workspace template_type is facilities but workspace is cloned' do
      before do
        allow(workspace).to receive(:cloned_workspace?).and_return(true)
        allow(workspace).to receive(:template_type).and_return(::Workspace::TEMPLATE_TYPE[:facilities])
      end

      it 'does not create workplace location field' do
        expect(ticket_field_class).not_to receive(:seed_many)
        expect(ticket_field_ws_mapping_class).not_to receive(:create)
        described_class.new.send(:seed)
      end
    end
  end
end
