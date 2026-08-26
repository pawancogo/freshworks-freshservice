# frozen_string_literal: true

module DynamicUi
  class MergeService
    def initialize(config:, saved_prefs:, user:, account:, module_type:)
      @config = config
      @saved_prefs = saved_prefs
      @user = user
      @account = account
      @module_type = module_type
      @lookups = WidgetConfig::LOOKUP_MAP[module_type]
      @children_inherit_pinned = WidgetConfig.children_inherit_pinned?(module_type)
    end

    def call
      widgets = merge_with_defaults(@config[:widgets], saved_widgets, @lookups[:lookup], @lookups[:ids])
      filter_by_access(widgets, @lookups[:lookup], @lookups[:child_lookups])
    end

    private

    def saved_widgets
      @saved_prefs&.dig('widgets')
    end

    def merge_with_defaults(default_widgets, saved, default_lookup, default_ids)
      return default_widgets_response(default_widgets) if saved.blank?

      saved_ids = saved.map { |w| w['identifier'] }
      default_ids_set = default_ids.to_set

      merged = merge_saved_widgets_matching_defaults(saved, default_lookup, default_ids_set)
      gap_ids = default_ids.reject { |id| saved_ids.include?(id) }
      forced_gap_ids, regular_gap_ids = gap_ids.partition { |id| force_position_gap?(default_lookup[id]) }

      regular_gap_ids.each do |gap_id|
        merged.push(build_gap_widget(gap_id, default_lookup[gap_id]))
      end

      forced_gap_ids.sort_by { |id| [default_lookup[id][:position].to_i, id] }.each do |gap_id|
        cfg = default_lookup[gap_id]
        widget = build_gap_widget(gap_id, cfg)
        pos = clamp_insert_index(cfg[:position], merged.length)
        merged.insert(pos, widget)
      end

      merged
    end

    def force_position_gap?(config)
      config[:force_position] == true
    end

    def clamp_insert_index(position, length)
      i = position.nil? ? length : position.to_i
      [[i, 0].max, length].min
    end

    def build_gap_widget(gap_id, config)
      new_widget = {
        'identifier' => gap_id,
        'pinned' => true,
        'locked' => config[:locked]
      }

      if config[:children]
        new_widget['children'] = default_children_response(config[:children], @children_inherit_pinned ? true : nil)
      end

      new_widget
    end

    def merge_saved_widgets_matching_defaults(saved, default_lookup, default_ids_set)
      saved.filter_map do |w|
        next unless default_ids_set.include?(w['identifier'])

        config = default_lookup[w['identifier']]
        parent_pinned = w['pinned']
        result = {
          'identifier' => w['identifier'],
          'pinned' => parent_pinned,
          'locked' => config[:locked]
        }

        if config[:children]
          if @children_inherit_pinned
            result['children'] = merge_children_inherit(config[:children], w['children'], parent_pinned)
          else
            child_lookup = config[:children].index_by { |c| c[:identifier] }
            child_ids = config[:children].map { |c| c[:identifier] }
            result['children'] = merge_children_independent(config[:children], w['children'], child_lookup, child_ids)
          end
        end
        result
      end
    end

    # LNB: children inherit pinned from parent.
    # Children only carry identifier and order from saved prefs.
    def merge_children_inherit(default_children, saved_children, parent_pinned)
      child_lookup = default_children.index_by { |c| c[:identifier] }
      default_child_ids = default_children.map { |c| c[:identifier] }

      return default_children_response(default_children, parent_pinned) if saved_children.blank?

      saved_child_ids = saved_children.map { |c| c['identifier'] }
      default_child_ids_set = default_child_ids.to_set

      merged = saved_children.filter_map do |c|
        next unless default_child_ids_set.include?(c['identifier'])

        config = child_lookup[c['identifier']]
        {
          'identifier' => c['identifier'],
          'pinned' => parent_pinned,
          'locked' => config[:locked] || false
        }
      end

      gap_ids = default_child_ids - saved_child_ids
      gap_ids.each do |gap_id|
        config = child_lookup[gap_id]
        new_child = {
          'identifier' => gap_id,
          'pinned' => parent_pinned,
          'locked' => config[:locked] || false
        }
        merged.push(new_child)
      end

      merged
    end

    # Phase 2: children have independent pinned state.
    # Each child carries its own identifier + pinned from saved prefs.
    def merge_children_independent(default_children, saved_children, child_lookup, child_ids)
      return default_children_response(default_children, nil) if saved_children.blank?

      saved_child_ids = saved_children.map { |c| c['identifier'] }
      child_ids_set = child_ids.to_set

      merged = saved_children.filter_map do |c|
        next unless child_ids_set.include?(c['identifier'])

        config = child_lookup[c['identifier']]
        {
          'identifier' => c['identifier'],
          'pinned' => c['pinned'],
          'locked' => config[:locked] || false
        }
      end

      gap_ids = child_ids - saved_child_ids
      gap_ids.each do |gap_id|
        config = child_lookup[gap_id]
        new_child = {
          'identifier' => gap_id,
          'pinned' => true,
          'locked' => config[:locked] || false
        }
        merged.push(new_child)
      end

      merged
    end

    def filter_by_access(widgets, config_lookup, child_lookups)
      widgets.filter_map do |w|
        config = config_lookup[w['identifier']]
        next nil unless config[:privilege_check].call(@user, @account) rescue false

        if w['children'] && config[:children]
          c_lookup = child_lookups[w['identifier']]
          w['children'] = w['children'].select do |child|
            child_config = c_lookup[child['identifier']]
            child_config[:privilege_check].call(@user, @account) rescue false
          end
        end

        w
      end
    end

    def default_widgets_response(widgets)
      widgets.map do |w|
        result = {
          'identifier' => w[:identifier],
          'pinned' => true,
          'locked' => w[:locked]
        }

        if w[:children]
          result['children'] = default_children_response(w[:children], @children_inherit_pinned ? true : nil)
        end
        result
      end
    end

    # parent_pinned: true/false = inherit from parent (LNB mode)
    #                nil = independent, default to true (Phase 2 mode)
    def default_children_response(children, parent_pinned)
      children.map do |c|
        {
          'identifier' => c[:identifier],
          'pinned' => parent_pinned.nil? ? true : parent_pinned,
          'locked' => c[:locked] || false
        }
      end
    end
  end
end
