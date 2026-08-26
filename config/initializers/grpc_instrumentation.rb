# frozen_string_literal: true

module Observability
  module GrpcInstrumentation
    # The `#intercept!` method is implemented in gRPC; this module
    # will be prepended to the original class, effectively injecting
    # our tracing middleware into the head of the call chain.
    def intercept!(type, args = {})
      if intercept_client_requests? && !otel_interceptor_prepended? && RequestStore[:otel_interceptor].blank?
        otel_interceptor = choose_otel_interceptor(args)
        RequestStore[:otel_interceptor] = true
        @interceptors.unshift(otel_interceptor.new) if otel_interceptor
      end

      super
    end

    private

    def otel_interceptor_prepended?
      @interceptors.any? do |interceptor|
        interceptor.class.ancestors.include?(OpenTelemetry::Instrumentation::Grpc::Patches::Interceptors::Base)
      end
    end

    def choose_otel_interceptor(args)
      OpenTelemetry::Instrumentation::Grpc::Patches::Interceptors::Client if args.key?(:metadata)
    end

    def intercept_client_requests?
      TRACING_CONFIG[:enabled] && Account.current.try(:approvals_writes_to_service?) && RequestStore[:grpc_client_tracing].present?
    end
  end
end

::GRPC::InterceptionContext.prepend(Observability::GrpcInstrumentation)
