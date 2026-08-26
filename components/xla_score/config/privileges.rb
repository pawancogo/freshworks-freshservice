# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  helpdesk_actions do
    resource :'xla_score/xla_score', only: %i[score_level update_score_level]
  end
end
