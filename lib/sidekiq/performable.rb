module Sidekiq
  class Performable < Struct.new(:object, :method_name, :args, :portal)
    
    CLASS_STRING_FORMAT = /^CLASS\:([A-Z][\w\:]+)$/
    AR_STRING_FORMAT    = /^AR\:([A-Z][\w\:]+)\:(\d+)$/
    MAX_SIZE            = 10240 # 10 KB

    def initialize(object, method_name, args, portal = Portal.current)
      self.object = dump(object)
      self.args   = args.map { |a| dump(a) }
      self.method_name = method_name.to_sym
      self.portal = dump(Portal.current)
    end

    def self.enqueue(object, method_name, args)
      performable_obj = new(object, method_name, args)

      dump_value = Psych.dump(performable_obj)
      return dump_value unless dump_value.size > MAX_SIZE

      performable_obj[:args] = {custom_large_payload: push_data_to_s3(performable_obj[:args])}
      Psych.dump(performable_obj)
    end

    def perform
      load(portal).make_current if portal

      custom_args = args
      custom_args = fetch_data_from_s3(args) if args.is_a?(Hash) && args.key?(:custom_large_payload)

      object_klass = load(object)
      ret = object_klass.public_send(method_name, *custom_args.map { |a| load(a) })
      # is_a Class check to have inheritance comparisons only for classes
      if ret && object_klass.is_a?(Class) && object_klass <= ActionMailer::Base
        ret.deliver_custom
      end
    end

    private

    def load(arg)
      case arg
      when CLASS_STRING_FORMAT then Kernel.const_get($1)
      when AR_STRING_FORMAT    then ActiveRecord::Base.const_get($1).find($2)
      when Hash, Array         then enumerable_load(arg)
      else arg
      end
    end

    def dump(arg)
      case arg
      when Class, Module      then class_to_string(arg)
      when ActiveRecord::Base then ar_to_string(arg)
      when Hash, Array        then enumerable_dump(arg)
      else arg
      end
    end

    def ar_to_string(obj)
      "AR:#{obj.class}:#{obj.id}"
    end

    def class_to_string(obj)
      "CLASS:#{obj.name}"
    end

    def enumerable_dump(obj)
      if obj.is_a?(Hash)
        obj.each do |key, value|
          obj[key] = dump(value)
        end
      else # Array
        obj.each_with_index do |value, index|
          obj[index] = dump(value)
        end
      end
      obj
    end

    def enumerable_load(obj)
      if obj.is_a?(Hash)
        obj.each do |key, value|
          obj[key] = load(value)
        end
      else # Array
        obj.each_with_index do |value, index|
          obj[index] = load(value)
        end
      end
      obj
    end

    def self.push_data_to_s3(args)
      content_key = "S3Object:#{UUIDTools::UUID.timestamp_create.hexdigest}"
      CloudAdapter::Storage.store(content_key, Psych.dump(args), S3_CONFIG[:temp_bucket])
      content_key
    end

    def fetch_data_from_s3(obj)
      Psych.load(CloudAdapter::Storage.read(obj[:custom_large_payload], S3_CONFIG[:temp_bucket]))
    end
  end
end
