class SupremeConsoleWorker < BaseWorker
  
  include SupremeConsoleWorkerMethods
  
  sidekiq_options queue: :code_console_execution
	
	# The method name is passed as a parameter to call that corresponding method.
  def perform(args)
      # To call the worker method which dynamically executes the rubyscript
      dynamic_rubyscript_evaluation(args)
  end
  
end