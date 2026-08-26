class Change::CabAgendaBlueprint < ApplicationBlueprint
  view :private_api do
    fields :id, :position
    field(:comments) { |obj, _options| obj.comments.present? ? CGI.unescapeHTML(obj.comments) : '' }
    association :itil_change, blueprint: Change::ChangeBlueprint, view: :summary
  end
end
