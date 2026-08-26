# frozen_string_literal: true

Rails.application.config.to_prepare do
  require 'action_view/helpers/prototype_helper'

  module DeprecatedElementPatch
    def insert_html(position, id, *options_for_render)
      content = javascript_object_for(render(*options_for_render))
      record "FS_Element.insert(\"#{id}\", { #{position.to_s.downcase}: #{content} });"
    end

    def replace_html(id, *options_for_render)
      call 'FS_Element.update', id, render(*options_for_render)
    end

    def replace(id, *options_for_render)
      call 'FS_Element.replace', id, render(*options_for_render)
    end

    def remove(*ids)
      loop_on_multiple_args 'FS_Element.remove', ids
    end

    def show(*ids)
      loop_on_multiple_args 'FS_Element.show', ids
    end

    def hide(*ids)
      loop_on_multiple_args 'FS_Element.hide', ids
    end

    def toggle(*ids)
      loop_on_multiple_args 'FS_Element.toggle', ids
    end
  end

  ActionView::Helpers::PrototypeHelper::JavaScriptGenerator::GeneratorMethods.prepend(DeprecatedElementPatch)
end
