# frozen_string_literal: true

class Current
  module Karafka
    extend self

    %i[uuid payload_type start_time job_id partition offset wf_uuid traceparent].each do |key|
      define_method key do
        store[key]
      end

      define_method "#{key}=" do |value|
        store[key] = value
      end
    end

    private

    def store
      RequestStore[:karafka] ||= {}
    end
  end
end
