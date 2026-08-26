class SandboxBluePrint < ApplicationBlueprint
  view :associated_skeleton do
    fields :job_type_hash, :status_hash
  end

  view :central_associations do
    association :workspace, blueprint: WorkspaceBlueprint, view: :workspace_association
  end

  view :history_view do
    fields :id
    field :updated_at do |job|
      job.updated_at.strftime(Account.current.date_type(:short_day))
    end
  end

end