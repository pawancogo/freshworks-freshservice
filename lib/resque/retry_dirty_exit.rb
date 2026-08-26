module Resque::RetryDirtyExit

  def around_perform(args)
    begin
      yield
    rescue Resque::DirtyExit => ex
      if args["iteration_count"].to_i < 3
        args["iteration_count"] = args["iteration_count"].to_i + 1
        # Resque.enqueue(self, args)
      end
    end
  end

end