# frozen_string_literal: true
class DataExportBlueprint < ApplicationBlueprint
  view :basic do
    fields :user_id, :source, :status, :account_id, :workspace_id
  end
end
