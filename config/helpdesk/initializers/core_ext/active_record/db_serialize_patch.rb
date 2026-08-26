# frozen_string_literal: true
# Convert all the object to hash to covert ActionController#Params to ActiveSupport#Hash
module ActiveRecord
  module Coders
    class YAMLColumn
      SYCK_DUMPED_REGEX = /^---/.freeze
      PSYCH_DUMPED_REGEX = /^%YAML/.freeze
      private_constant :SYCK_DUMPED_REGEX, :PSYCH_DUMPED_REGEX

      def dump(obj)
        return if obj.nil?

        begin
          obj = convert(obj, object_class)
        rescue => e
          Rails.logger.info("Unable to convert the object during serialization, exception is - #{e.message}, saving as it is")
        end

        assert_valid_value(obj, action: 'dump')
        Psych.dump(obj, header: true)
      end

      # Tests for handling both syck and psych is added in spec/models/cmdb/application_spec.rb
      # TODO: Cleanup those tests after fully migrating to Psych
      def load(yaml)
        return object_class.new if object_class != Object && yaml.nil?
        syck_dumped = yaml =~ SYCK_DUMPED_REGEX
        psych_dumped = yaml =~ PSYCH_DUMPED_REGEX

        return yaml unless yaml.is_a?(String) && (syck_dumped || psych_dumped)
        # YAML Safe load is disabled for this file since Syck doesn't support safe_load
        obj = begin
          Psych.load(yaml)
        rescue => e
          NewRelic::Agent.notice_error(e, { message: "YamlPsychParseError - Exception: #{e.message}" })
          Rails.logger.info("YamlPsychParseError - #{yaml.inspect} - Exception: #{e.message}")
          YAML.load(yaml)
        end
        begin
          obj = convert(obj, object_class)
        rescue => e
          Rails.logger.info("Unable to convert the object during load, exception is - #{e.message}, loading as it is")
        end

        assert_valid_value(obj, action: 'load')
        obj ||= object_class.new if object_class != Object

        obj
      end

      private
        def convert(obj, object_class)
          if obj.is_a?(Array)
            obj.map { |value| convert(value, object_class) }
          elsif obj.is_a?(Hash)
            new_hash = [ActionController::Parameters, ActiveSupport::HashWithIndifferentAccess].include?(obj.class) ? ActiveSupport::HashWithIndifferentAccess.new : {}
            obj.each_with_object(new_hash) do |(key, value), hash|
              if value.is_a?(Array)
                hash[key] = value.map { |v| convert(v, object_class) }
              elsif value.class == ActionController::Parameters
                hash[key] = convert(value.to_h.with_indifferent_access, object_class) if value.respond_to?(:to_h)
              elsif [Hash, ActiveSupport::HashWithIndifferentAccess].include?(value.class)
                hash[key] = convert(value, object_class)
              else
                hash[key] = value
              end
            end
          elsif obj.is_a?(ActionController::Parameters)
            if obj.respond_to?(:to_h)
              if object_class.eql?(Hash)
                return convert(obj.to_h, object_class)
              else
                return convert(obj.to_h.with_indifferent_access, object_class)
              end
            else
              obj
            end
          else
            obj
          end
        end

      def psych_reads_enabled?
        MemoizeUntil.hour(:yaml_psych_load) do
          BaseRedis.get_key(Itil::RedisKeys::YAML_PSYCH_LOAD)
        end
      end
    end
  end
end
