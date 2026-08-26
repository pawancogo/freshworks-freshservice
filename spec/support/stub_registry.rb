# frozen_string_literal: true
module GrpcMock
  class StubRegistry
    #  monkey patching for altering behaviour of reset method, not to do reset grpc mock for fresh id calls
    def reset!
    end
  end
end
