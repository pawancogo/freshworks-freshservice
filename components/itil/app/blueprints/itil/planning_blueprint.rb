class Itil::PlanningBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :description_html
  end

  view :central_skeleton do
    field :description
  end

  view :private_planning_field do
    field :id
    field :description_html, name: :description
    field :description, name: :description_text
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    transform Itil::PlanningFieldTransformer
  end
end
