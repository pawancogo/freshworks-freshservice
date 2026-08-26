# frozen_string_literal: true
class SideLoadOption
  attr_reader :association, :blueprint, :view, :root, :options

  # @param association [Symbol] name of the association
  # @param blueprint [Blueprinter::Base] a subclass of Blueprinter::Base
  # @param view [Symbol] name of the view to be used in blueprint
  # @param root [Symbol] root option
  # @param options [Hash] Any additional key value pairs will be exposed during serialization.
  def initialize(association, blueprint, view, root, options = {})
    @association = association
    @blueprint = blueprint
    @view = view
    @root = root
    @options = options
  end
end
