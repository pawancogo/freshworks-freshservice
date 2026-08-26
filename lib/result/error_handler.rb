# frozen_string_literal: true

class Result
  module ErrorHandler
    module_function

    def call(error, silent: false, context: '')
      caller_method = caller(1..1).first.split(' ').last[1..-2]
      message = "Error in [#{caller_method}]: #{error.class} - #{error.message} - code: :#{error.try(:code) || :internal_error}, " \
                "Context - #{context}, " \
                "Backtrace - #{error.backtrace&.join("\n")}"

      Rails.logger.error(message)
      raise error unless silent

      error = result_wrap(error) unless error.is_a?(Result::Error)
      Result.failure([error])
    end

    def result_wrap(error)
      Result::Error.new(code: :internal_error, message: "#{error.class}: #{error.message}", details: { exception_class: error.class })
    end
  end
end
