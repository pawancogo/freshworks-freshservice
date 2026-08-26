# frozen_string_literal: true
class SideLoader
  attr_reader :blueprint, :object, :blueprint_options, :meta, :load_options

  # @param blueprint [Blueprinter::Base] a subclass of Blueprinter::Base
  # @param object [Object] the Object to serialize upon.
  # @param blueprint_options [Hash] the options hash which requires a :view. Any
  #     additional key value pairs will be exposed during serialization.
  # @param load_options [Array] array of SideLoadOption objects
  def initialize(blueprint:, object:, blueprint_options:, load_options: [])
    @blueprint = blueprint
    @object = (object.is_a?(ActiveRecord::Relation) ? object.to_a : object)
    @blueprint_options = blueprint_options
    @load_options = load_options
  end

  def render
    blueprint.render_as_hash(object, blueprint_options).merge!(sideload_objects)
  end

  private

  def sideload_objects
    objects = {}
    load_options.each do |opt|
      if object.is_a?(Array)
        sideload_object = array_sideload_object(opt)
      else
        sideload_object = object.safe_send(opt.association)
      end
      objects[opt.root] = opt.blueprint.render_as_hash(sideload_object, view: opt.view, options: opt.options)
    end
    objects
  end

  def array_sideload_object(option)
    object.each_with_object([]) { |obj, array_objects| array_objects.push(*obj.safe_send(option.association)) }.uniq.compact
  end
end
