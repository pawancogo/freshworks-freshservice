Workflow.account_class = "Account"
Workflow.user_class = "User"

# Rails.application.config.to_prepare do
#   [Helpdesk::Ticket, Itil::Problem, Itil::Change, Itil::Release].each do |klass|
#   	puts "klass ..... #{klass.inspect}"
#     klass.send(:prepend, Workflow::Inherits::HasWorkflow)
# 	end
# end