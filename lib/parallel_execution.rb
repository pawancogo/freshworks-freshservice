# frozen_string_literal: true
class ParallelExecution
  class << self
    def execute(typhoeus_requests)
      hydra = Typhoeus::Hydra.new
      typhoeus_requests.each do |circuit, request|
        circuit.run do
          hydra.queue(request)
        end
      end
      hydra.run
    end
  end
end
