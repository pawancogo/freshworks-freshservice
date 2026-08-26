# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  manage_bulk_import do
    resource :'bulk_import/bulk_import_job', only: [:bulk, :bulk_job_status], visible_to: [:business_agent]
  end

end
