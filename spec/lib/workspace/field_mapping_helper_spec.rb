# frozen_string_literal: true
require 'spec_helper'

describe Workspace::FieldMappingHelper do
  include WorkspaceHelper
  include Cmdb::CmdbTestHelper
  it 'should create mapping for all fields' do
    begin

      workspace = Account.current.global_workspace_from_cache
      global_ws_field_mapping = Helpdesk::TicketFieldWsMapping.find_by(workspace_id: workspace.display_id)
      workspace = Workspace.primary_workspace
      primiary_ws_field_mapping = Helpdesk::TicketFieldWsMapping.find_by(workspace_id: workspace.display_id)
      expect(global_ws_field_mapping).to be_present
      expect(primiary_ws_field_mapping).to be_present
    ensure

      Itil::CustomFormFieldWsMapping.delete_all
      Helpdesk::TicketFieldWsMapping.delete_all
    end
  end

  it 'should not run for ci field' do
    begin
      dependent_tkt_field = Account.current.ticket_fields.category_field
      dependent_tkt_field.run_thru_picklist_hash([], Account.current.category_picklist_values, dependent_tkt_field, true, 1)
      dependent_ci_field = create_ci_type_field
      dependent_ci_field.run_thru_picklist_hash([], Account.current.category_picklist_values, dependent_ci_field, true, 1)
    ensure

      Itil::CustomFormFieldWsMapping.delete_all
      Helpdesk::TicketFieldWsMapping.delete_all
      dependent_ci_field.destroy
    end
  end

  it 'should not return workspace id field' do
    fields = Itil::SoftwareDefaultFields.get_default_fields
    field = fields.select { |f| f[:name].eql?('workspace_id') }
    expect(field).to be_present
  end
end
