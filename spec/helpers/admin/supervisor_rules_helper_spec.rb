# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Admin::SupervisorRulesHelper, type: :helper do
  include Admin::SupervisorRulesHelper
  include WorkspaceTestHelper

  describe '#process_field' do
    it "does not modify the field when domtype is 'nested_field' and name is not 'category'" do
      field = { name: 'test', value: 'test', operatortype: 'nestedlist' , domtype: 'nested_field', evaluate_on: 'ticket' }
      original_field = field.dup

      process_field(field)
      expect(field).to eq(original_field)
    end
  end

  describe '#fetch_workspace_init_selection' do
    it 'should fetch only active workspace data' do
      active_ws = create_workspace({state: Workspace::WORKSPACE_STATE[:active]})
      deleted_ws = create_workspace({state: Workspace::WORKSPACE_STATE[:archived]})

      ids = [active_ws.display_id, deleted_ws.display_id]
      ws_init_selection_ids = fetch_workspace_init_selection(ids).map { |h| h[:id] }
      expect(ws_init_selection_ids).to include(active_ws.display_id)
      expect(ws_init_selection_ids).not_to include(deleted_ws.display_id)
    end
  end

end
