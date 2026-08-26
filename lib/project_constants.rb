module ProjectConstants

	STATUS = [
		[ :open,    	"project.open" ,		 1 ],
		[ :progress, 	"project.progress",  2 ],
		[ :completed, "project.completed", 3 ]
	]

	PRIORITY = [
		[ :low,		  "project.low" ,		  1 ],
		[ :medium, 	"project.medium" ,	2 ],
		[ :high,   	"project.high" ,  	3 ],
		[ :critical,"project.critical",	4 ]
	]

	ANALYTICS_EVENTS = {
		"gantt_task_resize": "Gantt Task Resize",
		"gantt_task_movement": "Gantt Task Movement",
		"gantt_task_dependency": "Gantt Task Dependency"
	}.freeze
	
	class << self
		%w(PRIORITY STATUS).each do |elem|
			define_method("#{elem.downcase}_names") { |arg=nil| Hash[ProjectConstants.const_get(elem).map { |i| [I18n.t(i[1]), i[2] ] }] }
			ProjectConstants.const_set("#{elem}_BY_TOKEN", Hash[ProjectConstants.const_get(elem).map { |i| [i[0], i[2]] }])
			ProjectConstants.const_set("#{elem}_BY_KEY", Hash[ProjectConstants.const_get(elem).map { |i| [i[2], i[1]] }])
		end
	end

  def self.translate_status_name(status)
    I18n.t(STATUS_BY_KEY[status])
  end

  def self.translate_priority_name(priority)
    I18n.t(PRIORITY_BY_KEY[priority])
  end
end