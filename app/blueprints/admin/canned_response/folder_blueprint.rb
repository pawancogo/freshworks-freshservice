# frozen_string_literal: true
class Admin::CannedResponse::FolderBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :name, :deleted
  end
end
