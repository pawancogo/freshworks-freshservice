# frozen_string_literal: true

module RequesterTimeline
  module Entities
    class Base
      def display_event_type
        raise NotImplementedError
      end

      def batch_fetch(_ids)
        raise NotImplementedError
      end

      def accessible?(_agent, _entity)
        raise NotImplementedError
      end

      def build_event_data(_raw_event, _entity, _agent)
        raise NotImplementedError
      end

      def build_deleted_event_data(_raw_event)
        raise NotImplementedError
      end
    end
  end
end
