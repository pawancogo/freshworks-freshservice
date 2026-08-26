require_relative '../migration_utils'

patterns_to_replace = [
  # [
  #   'runway/BranchRspec.groovy',
  #   "values 'central_cases',",
  #   "values 'components_support-2-0', 'components_support-2-1', 'central_cases',"
  # ], # actual
  [
    'runway/BranchRspec.groovy',
    "values 'central_cases', 'freshid_cases', 'components_ams', 'components_asset-2-0', 'components_asset-2-1', 'components_billing','components_multi_lingual','components_change', 'components_cmdb', 'components_communication_contract_dashboard_devops_platform_document_generator', 'components_instance_management_itil', 'components_ocs_offboarding_pom', 'components_problem', 'components_release_sla','components_software', 'components_solution_status_page', 'components_task_workflow_service_workload', 'components_service_bot', 'components_ticket-4-0', 'components_ticket-4-1', 'components_ticket-4-2', 'components_ticket-4-3', 'spec_group1', 'spec_group2', 'spec_group3','spec_group4','spec_group5','spec_group6', 'spec_group7', 'spec_group8', 'spec_group9', 'spec_group10', 'spec_group11', 'spec_group12', 'spec_group13', 'spec_group14','spec_group16','spec_group17','spec_group17','spec_group18','spec_group19'",
    "values 'components_support-2-0', 'components_support-2-1'"
  ], # temp
  [
    'spec/controllers/admin/pages_controller_spec.rb',
    'File.read("#{Rails.root}/app/views/#{page.default_page}").gsub("h2", "h3")',
    'File.read("#{Support::Engine.root}/app/views/#{page.default_page}").gsub("h2", "h3")'
  ],
  [
    'components/support/spec/controllers/support/tickets_controller_spec.rb',
    "require_relative '../../../components/ticket/spec/helpers/ticket/archival_helper.rb'",
    "require_relative Ticket::Engine.root.join('spec/helpers/ticket/archival_helper.rb')"
  ]
]

patterns_to_replace.each { |pattern| replace_string_in_file(pattern[0], pattern[1], pattern[2]) }

if(ENV['COMMIT'])
  system('git commit -am "Fix Specs"')

  # Check if the commit was successful
  if $?.success?
    puts "Add Spec Categorization committed successfully."
  else
    puts "Error: Failed to commit changes."
  end
end
